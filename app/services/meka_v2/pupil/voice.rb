require "open3"
require "tmpdir"

module MekaV2
  module Pupil
    module Voice
      SAY = "/usr/bin/say".freeze
      MAX_BYTES = 8000
      # Never fall back to ipa, a letter name or an articulation instruction.
      TEXT_PATHS = [%w[stimulus_spec studio_text], %w[studio_text], %w[transcript],
        %w[text], %w[stimulus_spec transcript], %w[stimulus_spec text]].freeze
      TEXT_VALUES = TEXT_PATHS.map { |path| "(binding #> '{#{path.join(',')}}')" }.join(", ").freeze
      # A database initialised with LC_CTYPE=C only recognises ASCII space.
      # Match Ruby's Unicode [[:space:]] for blank clips and bare IPA alike.
      SQL_SPACE = '[:space:]\u0085\u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000'.freeze

      module_function

      def local_text_tts_enabled?
        setting = ENV.fetch("MEKA_LOCAL_TEXT_TTS") { Rails.env.development? ? "1" : "0" }
        %w[1 true yes on].include?(setting.strip.downcase) && File.executable?(SAY)
      end

      # Filter before loading a programme or choosing a card. A single missing
      # clip (including an audio option) makes the entire exercise unavailable.
      def blocked_sql
        permission = local_text_tts_enabled? ? "TRUE" : <<~SQL.squish
          COALESCE(binding->'allow_direct_tts', binding #> '{stimulus_spec,allow_direct_tts}', 'null'::jsonb) = 'true'::jsonb
        SQL
        <<~SQL.squish
          (exercises.curriculum_unit_id IN (SELECT id FROM curriculum_units WHERE subject = 'READ')
          AND EXISTS (
            SELECT 1 FROM jsonb_array_elements(exercises.speech_specs) AS voice(binding)
            WHERE binding->>'stimulus_id' ~ '[^#{SQL_SPACE}]'
              AND NOT (#{permission} AND EXISTS (
                SELECT 1 FROM (VALUES #{TEXT_VALUES}) AS candidate(value)
                WHERE jsonb_typeof(value) = 'string'
                  AND (value #>> '{}') ~ '[^#{SQL_SPACE}]'
                  AND (value #>> '{}') !~ '^[#{SQL_SPACE}]*/[^/]+/[#{SQL_SPACE}]*$'
                  AND octet_length(value #>> '{}') <= #{MAX_BYTES}
              ))
          ))
        SQL
      end

      def bindings(exercise)
        return [] unless exercise.curriculum_unit.subject == "READ"
        exercise.speech_specs.select { |spec| spec.is_a?(Hash) && spec["stimulus_id"].to_s.present? }
      end

      def clips(exercise)
        sources = bindings(exercise)
        return [] if sources.empty?

        local = local_text_tts_enabled?
        sources.select { |spec| playable?(spec, local: local) }
      end

      def playable?(spec, local: local_text_tts_enabled?)
        permitted = spec.fetch("allow_direct_tts") { definition(spec)["allow_direct_tts"] }
        (local || permitted == true) && transcript(spec).present?
      end

      def definition(spec)
        spec["stimulus_spec"].is_a?(Hash) ? spec["stimulus_spec"] : {}
      end

      def transcript(spec)
        TEXT_PATHS.each do |path|
          text = path.one? ? spec[path.first] : definition(spec)[path.last]
          return text if text.is_a?(String) && text.present? && text.bytesize <= MAX_BYTES &&
            !text.match?(%r{\A[[:space:]]*/[^/]+/[[:space:]]*\z})
        end
        nil
      end

      def synthesize(text)
        return unless File.executable?(SAY) && text.present? && text.bytesize <= MAX_BYTES

        Dir.mktmpdir("meka-stimulus") do |directory|
          file = File.join(directory, "stimulus.wav")
          input = File.join(directory, "message.txt")
          File.write(input, text)
          _, _, status = Open3.capture3(SAY, "-v", "Thomas", "--data-format=LEI16@22050", "-o", file, "-f", input)
          next unless status.success? && File.size?(file)

          bytes = File.binread(file)
          bytes if wav_with_samples?(bytes)
        end
      rescue SystemCallError
        nil
      end

      # say can succeed with an empty WAV. Skip variable-length metadata chunks.
      def wav_with_samples?(bytes)
        return false unless bytes.start_with?("RIFF") && bytes.byteslice(8, 4) == "WAVE"

        offset = 12
        while offset + 8 <= bytes.bytesize
          chunk, length = bytes.unpack("a4V", offset: offset)
          offset += 8
          return length >= 2 && offset + length <= bytes.bytesize if chunk == "data"

          offset += length + length % 2
        end
        false
      end
    end
  end
end
