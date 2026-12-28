module MekaV2
  module Pupil
    class Navigation
      GRADES = {
        "CI" => "CI (5–7 ans)", "CP2" => "CP2 (6–8 ans)", "CE1" => "CE1 (7–9 ans)",
        "CE2" => "CE2 (8–10 ans)", "CM1" => "CM1 (9–11 ans)", "CM2" => "CM2 (10–12 ans)"
      }.freeze
      GRADE_CHOICES = GRADES.merge("tout" => "Tout le primaire").freeze
      ARTWORK = {
        "numbers_and_numeration" => "categorie-nombres",
        "calculation_and_operations" => "categorie-calcul",
        "quantities_and_measurement" => "categorie-mesures",
        "space_geometry_and_data" => "categorie-geometrie",
        "problem_solving_and_proportionality" => "categorie-problemes",
        "phonological_awareness" => "categorie-sons",
        "alphabetic_code_and_word_reading" => "categorie-lettres",
        "vocabulary_and_syntax" => "categorie-vocabulaire",
        "phrasing_and_fluency" => "categorie-fluidite",
        "listening_and_reading_comprehension" => "categorie-comprehension",
        "functional_and_documentary_reading" => "categorie-documents",
        "observation_and_information" => "categorie-observer",
        "classification_and_criteria" => "categorie-classer",
        "patterns_and_logic" => "categorie-logique",
        "inquiry_and_testing" => "categorie-enquete",
        "evidence_and_judgment" => "categorie-preuves"
      }.freeze
      Count = Data.define(:mastered, :total)

      attr_reader :subject, :grade, :category

      def initialize(profile, params, active_grade: nil)
        @profile = profile
        @grade = active_grade.presence_in(GRADE_CHOICES.keys) || profile.grade
        @subject = params[:matiere] if Programme::SUBJECTS.key?(params[:matiere])
        return unless subject

        legacy = params[:vue] == "notion" || params[:notion].present?
        @grade = params[:classe].presence_in(GRADE_CHOICES.keys) || (legacy ? "tout" : @grade)
        domain = params[:categorie].presence || params[:notion]
        @category = domain if ARTWORK.key?(domain) && available.any? { |unit| unit.domain == domain }
      end

      def resume
        study = @profile.studies.where(phase: %w[exercise proof demonstration summary review],
          curriculum_unit_id: Programme.units.select("curriculum_units.id"))
          .order(updated_at: :desc, id: :desc).preload(curriculum_unit: :grade_level).first
        Progress.for_unit(study.curriculum_unit, study) if study
      end

      def subjects
        scope = Programme.units
        scope = scope.where(grade_levels: { code: grade }) unless grade == "tout"
        units = scope.pluck(:id, :subject)
        mastered = @profile.studies.where(phase: "mastered", curriculum_unit_id: units.map(&:first)).pluck(:curriculum_unit_id)
        by_subject = units.group_by(&:last)
        Programme::SUBJECTS.keys.index_with do |code|
          ids = by_subject.fetch(code, []).map(&:first)
          Count.new((ids & mastered).size, ids.size)
        end
      end

      def categories
        ARTWORK.keys.filter_map do |domain|
          [domain, count(domain)] if grouped.key?(domain)
        end.to_h
      end

      def count(domain)
        units = grouped.fetch(domain, [])
        Count.new(units.count { |unit| studies[unit.id]&.phase == "mastered" }, units.size)
      end

      def units
        Progress.for_units(grouped.fetch(category, []), studies)
      end

      def adjacent_grade(offset)
        index = GRADES.keys.index(grade)
        return unless index && (index + offset).between?(0, GRADES.size - 1)

        target = GRADES.keys[index + offset]
        target if available.any? { |unit| unit.domain == category && unit.grade_level.code == target }
      end

      private

      def available
        @available ||= Programme.ordered(Programme.units.where(subject: subject)).preload(:grade_level)
          .select(:id, :grade_level_id, :code, :subject, :domain, :title, :optional, :channel_policy).to_a
      end

      def grouped
        @grouped ||= available.select { |unit| grade == "tout" || unit.grade_level.code == grade }.group_by(&:domain)
      end

      def studies
        @studies ||= @profile.studies.where(curriculum_unit_id: grouped.values.flatten.map(&:id))
          .select(:curriculum_unit_id, :phase, :completed_ids, :exercise_id, :analogue, :analogue_for_ids)
          .index_by(&:curriculum_unit_id)
      end
    end
  end
end
