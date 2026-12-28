require "open3"
require "tmpdir"

module MekaV2
  module Pupil
    module Voice
      # A unit can be filtered in SQL without instantiating the full catalogue.
      # Keep the availability test aligned with clips and transcript below.
      BLOCKED_SQL = <<~SQL.squish.freeze
        EXISTS (
          SELECT 1 FROM jsonb_array_elements(exercises.speech_specs) AS voice(binding)
          WHERE NULLIF(BTRIM(binding->>'stimulus_id'), '') IS NOT NULL
            AND NOT (
              COALESCE(binding->'allow_direct_tts', binding->'stimulus_spec'->'allow_direct_tts', 'null'::jsonb) = 'true'::jsonb
              AND (
                NULLIF(BTRIM(binding #>> '{stimulus_spec,studio_text}'), '') IS NOT NULL
                OR (
                  NULLIF(BTRIM(binding #>> '{stimulus_spec,ipa}'), '') IS NULL
                  AND COALESCE(
                    NULLIF(BTRIM(binding->>'transcript'), ''), NULLIF(BTRIM(binding->>'text'), ''),
                    NULLIF(BTRIM(binding #>> '{stimulus_spec,text}'), '')
                  ) IS NOT NULL
                )
              )
            )
        )
      SQL

      module_function

      def bindings(exercise)
        return [] unless exercise.curriculum_unit.subject == "READ"
        exercise.speech_specs.select { |spec| spec["stimulus_id"].present? }
      end

      def clips(exercise)
        bindings(exercise).select do |spec|
          definition = spec.fetch("stimulus_spec", {})
          spec.fetch("allow_direct_tts", definition["allow_direct_tts"]) == true && transcript(spec).present?
        end
      end

      def transcript(spec)
        definition = spec["stimulus_spec"] || {}
        if definition["ipa"].present? && !definition["studio_text"].present?
          # Isolated phonemes require a verified recording. Do not pronounce the letter name.
          return
        end
        definition["studio_text"].presence || spec["transcript"].presence || spec["text"].presence || definition["text"].presence
      end

      def synthesize(text)
        return unless File.executable?("/usr/bin/say") && text.present? && text.bytesize <= 8000

        Dir.mktmpdir("meka-stimulus") do |directory|
          file = File.join(directory, "stimulus.wav")
          input = File.join(directory, "message.txt")
          File.write(input, text)
          _, _, status = Open3.capture3("/usr/bin/say", "-v", "Thomas", "--data-format=LEI16@22050", "-o", file, "-f", input)
          File.binread(file) if status.success? && File.size?(file)
        end
      end
    end
  end
end
