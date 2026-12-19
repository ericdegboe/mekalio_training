# frozen_string_literal: true

module Meka
  # Only the local original collection is eligible for interactive testing.
  # The grade lock is independent of the course catalogue and certification.
  class Examples
    UNIT = "CM2-V2"
    GRADE = "CM2"

    def self.available?(child)
      (Rails.env.test? || Rails.env.development?) && Ci::PrimaryProgramme.new(child).highest == GRADE
    end

    def self.bank
      raise ActiveRecord::RecordNotFound unless Rails.env.test? || Rails.env.development?
      raw = Rails.root.join("config/meka/examples.json").read
      data = JSON.parse(raw)
      raise Catalogue::Unavailable unless data.fetch("grade") == GRADE
      entries = data.fetch("exercises").each_with_index.map do |item,index|
        # Native activities have a logical page, with no PDF coordinates.
        entry = item.merge("origin"=>{"document"=>data.fetch("document"),"section"=>"entrainement","page"=>index+1},
          "target"=>{"subject"=>item.fetch("subject"), "skill"=>item.fetch("skill"), "source_grade"=>GRADE,
                     "alignment"=>{"unit"=>UNIT, "prerequisites"=>[]}},
          "depends_on"=>[], "revision"=>{"status"=>"valide","conflict"=>nil}, "localization"=>nil)
        entry["private"].merge!("source_guidance"=>[], "source_errors"=>[], "documented_tools"=>[],
          "individual_diagnosis"=>nil, "justification"=>entry["private"].fetch("explanation"))
        entry
      end
      batch = data.merge("schema"=>"meka.ingestion/2", "exercises"=>entries, "sha256"=>Digest::SHA256.hexdigest(raw),
        "lineage_group_id"=>data.fetch("document"), "projection_allowed"=>false, "training_allowed"=>false)
      Document.compile(batch).flat_map { |page| page.questions.values.map { |q| q.fetch(:exercise) } }.freeze
    end

    attr_reader :exercise

    def initialize(exercise)
      @exercise = exercise
      raise Catalogue::Unavailable unless exercise.unit == UNIT && exercise.practice? &&
        exercise.document? && exercise.grade == GRADE && exercise.source.dig(:review,:status) == "valide"
    end

    def grade(answer)
      raise ArgumentError unless answer.is_a?(Hash) && answer.keys == ["fields"] && answer["fields"].is_a?(Hash)
      inputs = answer["fields"]
      exercise.interaction.fetch(:fields).each do |field|
        value = inputs[field[:id]]
        raise ArgumentError if value.is_a?(String) && value.size > 1200
        next if !field[:required] && Grading.blank_input?(value)
        case field[:type]
        when "case_grille", "ordre", "selection_multiple", "passage"
          raise ArgumentError unless value.is_a?(Array)
        else
          raise ArgumentError unless value.is_a?(String) && value.size <= 1200 &&
            value.match?(/[^[:space:]\p{Cf}]/) && !value.match?(/[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]/)
        end
      end
      status = Grading.grade(exercise,inputs).fetch(:status)
      { "juste"=>"correct", "incorrect"=>"incorrect", "revue"=>"review" }.fetch(status) { raise ArgumentError }
    end
  end
end
