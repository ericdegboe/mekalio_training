# frozen_string_literal: true

module MekaV2
  module Pupil
    # Each lesson card has its own scene, ordered choices, paths and voice
    # bindings. The worked example supplies the explanation, not the stimulus.
    class ReadingExample
      BANKS = {
        "READ-CI-6-RENDERING" => %w[R-CI-L01 R-CI-L02 R-CI-L03 R-CI-L04 R-CI-T03],
        "READ-CI-7-RENDERING" => %w[R-CI-C01 R-CI-C02 R-CI-C03 R-CI-T05]
      }.freeze
      attr_reader :parameters, :fields, :clips, :listening, :code, :card

      def initialize(lesson, index)
        @lesson = lesson
        @code = lesson.curriculum_unit.code
        @index = index
        @card = lesson.autonomy_contract.fetch("lesson_cards", []).find do |entry|
          entry["slot"] == "example" && entry["index"] == index + 1
        end
        @clips = []
        return unless @card

        @fields = @card.fetch("fields")
        @parameters = @card.fetch("data").fetch("parameters").to_h { |entry| entry.values_at("id", "value") }
        @worked = lesson.worked_examples[index]
        return unless @worked && @worked["problem"].present? && @worked["answer"].present? && @worked["steps"].is_a?(Array)

        @complete = true
        @scenes = @card.fetch("scenes", {})
        return if @card["stimuli"].blank?

        @clips = resolve_clips
        @listening = Listening.new(clips: @clips, fields: @fields, support: @card["support"], scenes: @scenes) if @clips.any?
      end

      def project(theme:)
        return unless @complete && (@listening || card["stimuli"].blank?)

        board = ReaderBoard.reading_example(@lesson, @index, theme: theme)
        return if ReadingDocument::CODES.include?(code) && !board["document"]
        return if code == "R-CP2-T03" && !board["comic"]

        worked = @worked.slice("steps", "answer")
        if code == "R-CM1-T07" && board["document"]
          worked["steps"] = ReadingDocument.book_steps(worked.fetch("steps"), card.fetch("data"))
        end
        if listening
          # Some explanations quote the hidden option word for word.
          # A partial sentence with the missing word would be misleading.
          worked["steps"] = worked["steps"].reject { |line| quotes_clip?(line) }
          worked.delete("answer") if quotes_clip?(worked["answer"])
        end
        worked.merge("reading" => self, "board" => board)
      end

      def text
        return if listening || %w[R-CP2-T03 R-CI-D02 R-CI-T02 R-CE2-T02].include?(code)

        card.fetch("support")
      end

      def instruction
        # Upper-grade problems often contain both the complete source and
        # each subquestion. Render each once, preserving authored line breaks.
        lines = @worked.fetch("problem").delete_prefix("#{card['support']}\n").lines.map(&:strip).compact_blank
        lines.reject! { |line| fields.any? { |field| line == question(field) } }
        lines.reject! { |line| quotes_clip?(line) } if listening
        lines.join("\n")
      end

      def question(field)
        script = card.dig("field_scripts", field.fetch("id"))
        label = script.presence || field["label"]
        return if label == "Ton choix" || (listening && quotes_clip?(label))

        label
      end

      def model
        VisualMaterial.reading_paths(parameters) if parameters["ink_sample"]
      end

      def material(field, position)
        if @scenes.key?(field["id"])
          tiles = @scenes.fetch(field["id"])
          return if tiles.all? { |tile| tile["kind"] == "audio" }

          bank = BANKS.find { |_, codes| codes.include?(code) }&.first
          return { "subject" => "READ", "bank" => bank, "tiles" => tiles } if bank && tiles.size == field["options"].size
        elsif %w[R-CI-D02 R-CI-T02].include?(code)
          VisualMaterial.reading_paths(parameters, field: field, row: position + 1)
        end
      end

      def table
        ReadingFigure.workshop_table(parameters) if code == "R-CE2-T02"
      end

      def figure
        ReadingFigure.build(code, parameters)
      end

      private

      def resolve_clips
        specs = ReadingStimuli.resolve(card.fetch("stimuli"), @lesson.autonomy_contract).map do |cue|
          next cue if cue["field_id"] && cue["stimulus_id"]
          return [] unless cue["kind"] == "spoken_source" && cue["token"].present? && cue["slot"].present?
          return [] unless card.dig("stimulus_ids", cue["slot"]) == cue["token"]

          cue.merge("field_id" => cue["slot"], "stimulus_id" => cue["token"])
        end
        return [] unless specs.all? { |spec| Voice.playable?(spec) } && specs.pluck("field_id").uniq.size == specs.size

        specs
      rescue KeyError, ArgumentError
        []
      end

      def quotes_clip?(sentence)
        clips.any? do |clip|
          phrase = Voice.transcript(clip).strip.sub(/[.?!…]+\z/, "").strip
          phrase.present? && sentence.to_s.match?(/(?<!\p{L})#{Regexp.escape(phrase)}(?!\p{L})/i)
        end
      end
    end
  end
end
