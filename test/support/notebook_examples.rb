# frozen_string_literal: true

require_relative "adaptive_support_examples"

module NotebookExamples
  include AdaptiveSupportExamples

  class UnitImport < MekaV2::Importer
    def initialize(subject, units)
      super(subject: subject)
      @requested = units.to_set
    end

    private

    def plan_for(subject)
      super.select { |folder, _| @requested.include?(folder.basename.to_s) }
    end
  end

  def notebook_cards(subject, units)
    pilot_admin
    UnitImport.new(subject, units).run!
    Exercise.joins(:curriculum_unit).where(curriculum_units: { code: units }).includes(curriculum_unit: :grade_level).index_by(&:code)
  end

  def edition(card, row)
    return if row["kind"] == "reference"

    projected = MekaV2::Pupil::SealedVariant.new(card).resolve(row.fetch("seed"))
    assert_equal row.fetch("source_code"), projected&.dig("payload", "code"), row["id"]
    projected
  end

  def support_for(study)
    task = MekaV2::Pupil::Task.new(study.presented_exercise, study: study)
    MekaV2::Pupil::AdaptiveSupport.for(task, study)
  end

  def answer_options(exercise)
    solutions = exercise.payload.dig("correction", "controls").to_h { |control| control.values_at("field", "reference") }
    fields = exercise.payload.dig("interaction", "fields")
    choices = fields.to_h do |field|
      id, options = field.values_at("id", "options")
      correct = solutions.fetch(id)
      alternatives = if correct.is_a?(Array)
        options.combination(correct.size).reject { |values| values.sort == correct.sort }
      else
        options - [correct]
      end
      [id, alternatives]
    end
    wrong = choices.flat_map do |name, alternatives|
      alternatives.map { |answer| solutions.merge(name => answer) }
    end
    [solutions, wrong]
  end

  def form_for(exercise, answer)
    exercise.payload.dig("interaction", "fields").to_h do |field|
      id = field.fetch("id")
      positions = Array(answer.fetch(id)).map { |value| field.fetch("options").index(value).to_s }
      [id, answer.fetch(id).is_a?(Array) ? positions : positions.first]
    end
  end

  def sign_in_pupil(grade)
    reset!
    child = pilot_family("notebook-#{grade}", [])
    child.update!(grade: grade)
    post eleve_connexion_path, params: { email: child.family.email, password: PASSWORD }
    post eleve_select_profile_path(child)
    child
  end

  def display(study)
    get practice_eleve_unit_path(study.curriculum_unit)
    assert_response :success
  end

end
