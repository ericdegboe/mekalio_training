# frozen_string_literal: true

module MekaV2
  module Pupil
    # The unit selects the kind of paper. The words and actions on that
    # paper always belong to the current exercise and its active version.
    module ReadingLayout
      LAYOUTS = YAML.safe_load_file(Rails.root.join("config/pupil_reading.yml"))
        .symbolize_keys.transform_values(&:flatten).freeze
      BY_UNIT = FamilyIndex.build(LAYOUTS)

      module_function

      def kind(exercise)
        unit = exercise.curriculum_unit
        return unless unit&.subject == "READ" && exercise.template_payload.is_a?(Hash)
        return if exercise.template_payload["family"].blank?
        return :listening if %w[listening letter_sound sound_awareness].include?(unit.channel_policy["mode"]) && Voice.bindings(exercise).any?

        case layout(exercise)
        when :letters, :print then :print_reading if unit.channel_policy["mode"] == "print_awareness"
        when :picture_print, :comic, :bowls, :data, :plan, :diagram, :model then :illustrated_reading
        when nil then :direct_reading if DirectReadingPage.matches?(exercise)
        else :text_reading if %w[independent_reading oral_reading print_awareness].include?(unit.channel_policy["mode"])
        end
      end

      def layout(exercise)
        unit = exercise.curriculum_unit
        return BY_UNIT[unit.code] if BY_UNIT.key?(unit.code)
        return unless exercise.template_engine == "read_material" && unit.channel_policy["mode"] == "independent_reading"
        return unless unit.channel_policy["target_audio"] == "instructions_only" &&
          %w[listening_and_reading_comprehension vocabulary_and_syntax].include?(unit.domain)

        source = exercise.payload.dig("source", "support")
        :text if source.is_a?(Hash) && source["type"] == "texte_partage" && source["text"].is_a?(String) && source["text"].present?
      end

      # A brief single-choice text can omit the pencil only if every edition
      # fits. A new or unlisted version keeps the pencil by default.
      def short_family?(exercise, text)
        return false unless short?(text)

        unit = exercise.curriculum_unit
        root = Sources.units("READ", unit.grade_level.code).join(unit.code)
        path = root.join("variants.json")
        return false unless path.file?

        family = Sources.json(path).fetch("variants").find { |r| r["reference_id"] == exercise.code }
        return false unless family && family["versions"].all? { |v| short?(v["support"]) }
        return true if exercise.payload["code"] == exercise.code

        original = unit.exercises.find_by(code: exercise.code)
        short?(original&.payload&.dig("source", "support", "text"))
      end

      def short?(text) = text.present? && text.strip.size <= 100 && !text.strip.include?("\n")
    end
  end
end
