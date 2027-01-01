# frozen_string_literal: true

module MekaV2
  module Pupil
    # Public material only. Keep the same printed cues for the child, the
    # tutor and the worked example, including the position of repeated words.
    class ReadingPassage
      attr_reader :text, :lines, :parameters

      def initialize(task, text: task.support.fetch("text"))
        @task = task
        @text = text
        @lines = @text.lines.map(&:strip)
        @parameters = task.reading_parameters
      end

      def object_profiles?
        lines.any? { |line| line.start_with?("Note sur les objets ·") }
      end

      def positions
        @positions ||= lines.last.scan(/l[’']|\p{L}+/i)
      end

      def choice_label(value)
        index = @task.fields.first.fetch("options").index(value)
        index ? "#{value} · #{positions.fetch(index)}" : value
      end

      def split? = parameters.key?("split_after_1")
      def framed? = parameters.key?("framed_word") || parameters.key?("framed_token")
      def frame_index = (parameters["framed_word"] || parameters["framed_token"]).to_i - 1
      def gap? = text.include?("□")
      def clue? = @task.fields.one? && (spoken_prompt? || split? || gap?)
      def compact? = lines.size <= 2 && lines.all? { |line| line.size <= 42 }
      def dialogue? = lines.size >= 4 && lines.first == "Dialogue" && lines[-2] == "Note"

      def parallel_sentences
        return unless lines.size == 4 && lines.values_at(0, 2) == ["Texte de départ", "Copie"]

        left, right = lines.values_at(1, 3).map { |line| line.split(/(?<=[.!?])\s+/) }
        left.zip(right) if left.size == right.size
      end

      def introduction
        return clue(parameters["instruction_script"]) if clue?
        return if spoken_prompt?

        scene = @task.steps.first["scene"]
        scene unless scene.to_s.match?(/\AÀ toi\.?\z/)
      end

      def row_clue(index)
        return unless spoken_prompt? && lines.size == 2 && @task.fields.size == 2 && index < 2

        clue(field_script(@task.fields.fetch(index)))
      end

      def label(field)
        label = field.fetch("label")
        return label if @task.fields.one? || spoken_prompt? || label.end_with?("?")

        field_script(field).presence || label
      end

      def transcript(context = introduction)
        printed = ReadingTranscript.new(@task).support(text)
        body = printed.lines.map.with_index { |line, i| [row_clue(i), line.chomp].compact_blank.join(" ") }
        [context, *body].compact_blank.join("\n")
      end

      def complete?
        return false if clue? && introduction.blank?
        return false if spoken_prompt? && @task.fields.many? && !lines.each_index.all? { |i| row_clue(i).present? }
        return false if framed? && !frame_index.between?(0, lines.first.scan(/l[’']|\p{L}+/i).size - 1)
        return true unless split?

        lines.last.split(/\s*·\s*/).each_with_index.all? do |word, i|
          split = parameters["split_after_#{i + 1}"]
          split.is_a?(Integer) && split.between?(1, word.length - 1)
        end
      end

      private

      def field_script(field) = PrintedDirections.choice(parameters["instruction_script_#{field.fetch('id')}"])
      def spoken_prompt? = @task.steps.first["scene"].to_s.start_with?("Écoute")
      def clue(script) = script.to_s[/\A.+?[.!?](?=\s|\z)/]
    end
  end
end
