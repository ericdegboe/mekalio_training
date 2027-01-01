# frozen_string_literal: true

module MekaV2
  module Pupil
    # Resolve the active edition by family and available material. Access to
    # signed replays is checked separately and never grants access to this desk.
    module NotebookRegistry
      READING_PAGES = { direct_reading: DirectReadingPage, print_reading: PrintReadingPage,
        text_reading: TextReadingPage, illustrated_reading: IllustratedReadingPage, listening: ListeningPage }.freeze
      WORKSHEETS = { reasoning_sheet: ReasoningPage, math_sheet: MathPage }.freeze
      PAGES = { opinion: OpinionPage, bundles: BundlePage, decoding: DecodingPage, graphemes: GraphemePage,
        **READING_PAGES, **WORKSHEETS }.freeze
      TEMPLATES = FamilyIndex.build(PAGES.transform_values { |page| page::TEMPLATE })
      UNIT_ARTWORK = PAGES.values.flat_map { |page| page::UNIT_ARTWORK.to_a }.to_h.freeze

      module_function

      def resolve(task)
        exercise = task.exercise
        return unless exercise.template_payload&.dig("reference_id") == exercise.code

        kind = family(exercise)
        kind if kind && PAGES.fetch(kind).compatible?(task)
      end

      def current?(exercise)
        exercise.version_number == Sources.sealed_version(exercise.provenance["lot"], exercise.curriculum_unit.code) &&
          exercise.revision == Meka::Exercise.digest(exercise.payload)
      end

      # CI is the editable grade in Resolver. A saved edit increments the
      # catalogue version but keeps the same template. This projection grants
      # neither a signed analogue nor access to the training adapter.
      def renderable?(exercise)
        return true if current?(exercise)

        unit = exercise.curriculum_unit
        return false unless edited?(exercise)
        return false unless exercise.template_engine == Importer::ENGINES.fetch(unit.subject)

        exercise.payload.values_at("code", "unit", "grade", "subject") == [exercise.code, unit.code, "CI", unit.subject] &&
          exercise.revision == Meka::Exercise.digest(exercise.payload)
      end

      def edited?(exercise)
        unit = exercise.curriculum_unit
        unit.grade_level.code == "CI" &&
          exercise.version_number > Sources.sealed_version(exercise.provenance["lot"], unit.code)
      end

      def family(exercise)
        kind = TEMPLATES[exercise.template_payload["family"]]
        # The same name can mean a spelling pair in CI or a list in another grade.
        return kind if kind && (kind != :graphemes || exercise.curriculum_unit.grade_level.code == "CI")

        case exercise.curriculum_unit.subject
        when "READ" then ReadingLayout.kind(exercise)
        when "CT" then :reasoning_sheet if exercise.template_engine == "ct_context"
        when "MATH" then :math_sheet if exercise.template_engine == "math_declarative"
        end
      end
    end
  end
end
