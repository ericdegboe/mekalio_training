# frozen_string_literal: true

module MekaV2
  module Pupil
    class IllustratedReadingPage < ReadingPage
      VIEWS = { base: "Revenir au schéma", compare: "Rapprocher les repères" }.freeze
      DESCRIPTIONS = { base: "Document de départ.", compare: "Repères et flèches du schéma." }.freeze
      PENCILS = { data: :grid, bowls: :picture, plan: :route, diagram: :route, model: :picture }.freeze

      def self.compatible?(task)
        task.reading? && task.clips.empty? && !task.audio_blocked? && new(task).valid_material?
      end

      def valid_material?
        title.present? && question.present? && valid_choices? && illustration_data.valid?
      end

      def layout = ReadingLayout::BY_UNIT.fetch(@task.exercise.curriculum_unit.code)
      def illustration_data = @illustration_data ||= ReadingIllustration.new(@task, layout)
      def passage = @passage ||= ReadingPassage.new(@task, text: prompt_text)
      def demonstration(support) = PassageDemonstration.new(support)
      def print_cards? = layout == :picture_print
      def ink? = print_cards?
      def cards(field) = illustration_data.ink(field)
      def alternate_views = layout == :diagram && targets.include?("compare") ? [:compare] : []

      def focus(example, stage)
        return if stage < 2
        return if stage == 3 && (print_cards? || !(pair? || multiple?))

        cue = if layout == :data
          ReadingTableFocus.new(illustration_data.table, example.steps.fetch(stage - 1))
        else
          ReadingPictureFocus.new(example, illustration_data, fields, stage)
        end
        cue if stage == 2 || cue.visible?
      end

      def workspace(view, moves)
        return PassageWorkspace.new(self, :links, moves, regions: illustration_data.positions) if layout == :comic

        mode = view == :compare ? :compare : pencil
        MaterialMarks.new(illustration_data.positions, moves, mode) if mode
      end

      def statement
        [heading, passage.transcript(context_line), illustration_data.description, question_line, (count_instruction if show_count?)].compact_blank.uniq.join("\n")
      end

      private

      def pencil
        return :cards if print_cards? && targets.include?("zoom")

        PENCILS[layout]
      end

      def prompt_text
        return "" if print_cards? || @task.support&.dig("type") == "tableau"

        @task.support.fetch("text")
      end
    end
  end
end
