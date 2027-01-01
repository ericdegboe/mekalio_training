# frozen_string_literal: true

module MekaV2
  module Pupil
    # Project a single coherent edition on an unsaved exercise. Neither the
    # imported reference nor its signed revision is ever updated.
    class SealedVariant
      def initialize(exercise)
        @exercise = exercise
        @unit = exercise.curriculum_unit
        @grade = @unit.grade_level.code
        @directory = Sources.units(@unit.subject, @grade).join(@unit.code)
      end

      def resolve(seed)
        data = sealed_copy(seed)
        return unless data
        return data unless @unit.subject == "READ"

        variant = @exercise.dup
        variant.assign_attributes(data)
        return if Voice.bindings(variant).any? { |clip| !Voice.playable?(clip) }
        return if Voice.bindings(@exercise).any? != Voice.bindings(variant).any?
        return if @grade == "CI" && Task.new(variant).audio_blocked?

        data
      end

      # Inspect even a studio-only edition offline. Only resolve grants playback.
      def sealed_copy(seed)
        return unless @exercise.version_number == Sources.sealed_version(@exercise.provenance["lot"], @unit.code) &&
          @exercise.template_payload["reference_id"] == @exercise.code
        return unless @exercise.revision == Meka::Exercise.digest(@exercise.payload)

        bank = Sources.json(@directory.join("variants.json"))
        @reference = (bank["models"] || bank.fetch("variants")).find { |item| item["reference_id"] == @exercise.code }
        return unless @reference && @reference["reference_seed"] == @exercise.template_defaults["reference_seed"]
        return unless @reference["reference_revision"] == @exercise.provenance.fetch("revision")
        return if @unit.subject == "READ" && !matching_model?

        versions = @reference.fetch("versions")
        # Prefer the prescribed edition. When the seed was not delivered,
        # keep the stable order of the same model in the sealed file.
        prescribed = versions.find { |row| row["seed"] == seed }
        versions.each_with_index do |row, index|
          next if prescribed && row != prescribed
          next if row["seed"] == @reference["reference_seed"]

          variant = project(row, index + 1)
          return variant if variant
        end
        nil
      end

      private

      def matching_model?
        original = Sources.json(@directory.join("review.json")).fetch("references").find { |row| row["reference_id"] == @exercise.code }
        original && original["model_sha256"] == @reference.fetch("model_sha256") &&
          original["revision"] == @reference["reference_revision"] && (@grade == "CI" || original["blind_id"] == @exercise.provenance["blind_id"])
      end

      def project(row, edition)
        raw = row.fetch("exercise")
        # Check the unmodified source before canonicalising the two grade prefixes.
        return unless Meka::Exercise.digest(raw) == row.fetch("revision")
        return unless raw["role"] == @exercise.payload["role"] && raw["subject"] == @unit.subject &&
          raw["grade"] == @grade && Document.canonical(raw.fetch("unit")) == @unit.code
        return unless row["model_sha256"] == @reference["model_sha256"]
        return if raw.values_at("steps", "interaction") == @exercise.payload.values_at("steps", "interaction") &&
          raw.dig("source", "support")&.except("id") == @exercise.payload.dig("source", "support")&.except("id")

        payload = raw.merge("unit" => @unit.code, "prerequisites" => raw.fetch("prerequisites").map { |c| Document.canonical(c) })
        attrs = @unit.subject == "READ" ? reading(row, payload) : reader(row, payload, edition)
        return unless attrs

        link, inputs, scripts = attrs
        variant = @exercise.dup
        variant.assign_attributes(payload: payload, revision: Meka::Exercise.digest(payload),
          template_defaults: @exercise.template_defaults.merge("reference_seed" => row.fetch("seed"), "reference_inputs" => inputs),
          speech_specs: Importer.lock_speech(scripts), vision_sheet: nil,
          provenance: @exercise.provenance.merge(link).merge("revision" => row.fetch("revision")))
        if @unit.subject == "READ"
          if @grade == "CI"
            variant.vision_sheet = ReadingScenes.build(payload, row["scenes"], @exercise.template_defaults.fetch("variable_bank_codes"), scripts)
          else
            return unless reading_support?(variant)
          end
        end

        variant.attributes.slice(*Analogue::DATA)
      end

      def reader(row, payload, edition)
        return ci_reader(row, payload) if @grade == "CI"

        code = @unit.subject == "MATH" ? "#{@exercise.code}-V#{row.fetch('seed')}" : @exercise.code
        return unless payload["code"] == code

        link = VariantReader.binding_for(@exercise, row, edition)
        return unless link

        probe = row.fetch("probes").find { |entry| entry["expected"] == "juste" }
        return unless probe && Grading.grade(payload, probe.fetch("fields"))[:status] == "juste"

        [link, row.fetch("bindings", {}), row.fetch("speech_passages", [])]
      end

      def ci_reader(row, payload)
        probe = row.fetch("probes").find { |entry| entry["expected"] == "juste" }
        return unless probe && Grading.grade(payload, probe.fetch("fields"))[:status] == "juste"

        if @unit.subject == "MATH"
          return unless payload["code"].match?(/\A#{Regexp.escape(@exercise.code)}-V-[0-9a-f]{16}\z/)

          step = payload.fetch("steps").first
          texts = [step["scene"], step["prompt"], "#{step['scene']} #{step['prompt']}"]
          ids = texts.compact.map { |text| Digest::SHA256.hexdigest(text).first(20) }
          scripts = @exercise.lesson.autonomy_contract.fetch("speech_passages").select { |s| s.fetch("source_digests").intersect?(ids) }
          [{}, {}, scripts]
        else
          return unless payload["code"] == @exercise.code

          [{}, row.fetch("bindings"), row.fetch("speech_passages")]
        end
      end

      def reading(row, payload)
        return unless row["unit_id"] == @unit.code && row["reference_id"] == @exercise.code
        return unless row["family"] == @exercise.template_payload["family"] && row["id"] == payload["code"]
        return unless row["id"] == format("%s-V%04d", @exercise.code, row.fetch("seed"))
        return unless row["blind_id"] != @exercise.provenance["blind_id"] && matching_card?(row, payload)

        scripts = ReadingStimuli.resolve(row.fetch("stimuli"), @exercise.lesson.autonomy_contract).map do |cue|
          next cue if cue["stimulus_id"] && cue["field_id"]
          return unless cue["kind"] == "spoken_source" && cue["token"].present? && cue["slot"].present?

          cue.merge("stimulus_id" => cue["token"], "field_id" => cue["slot"])
        end
        return if Voice.bindings(@exercise).any? != scripts.any?

        link = { "blind_id" => row.fetch("blind_id") }
        # A different set of distractors can have different teaching aids.
        # Keep this mapping private, on the projected exercise only.
        if ReadingLayout.kind(@exercise) && row["route"].present?
          link["reading_route"] = row.fetch("route")
          link["error_family_ids"] = row.fetch("route").values.flat_map(&:values).uniq
        end
        [link, row.fetch("parameters"), scripts]
      end

      def matching_card?(row, payload)
        cards = Sources.json(@directory.join("public.json")).fetch("cards")
        card = cards.find { |candidate| candidate["blind_id"] == row["blind_id"] }
        return unless card && card.all? { |key, value| row.fetch(key) == value }
        return unless payload.fetch("steps").sole.values_at("scene", "prompt", "data") == row.values_at("situation", "instruction", "data")
        return unless payload.dig("source", "support", "text") == row["support"]

        expected = payload.dig("correction", "controls").to_h { |c| c.values_at("field", "reference") }
        return unless expected == row["expected"]
        return unless %w[answer steps explanation].all? { |key| payload.dig("correction", key) == row[key] }

        fields = row.fetch("fields")
        fields.all? do |field|
          !field.key?("expected_count") || field["expected_count"] == Array(expected.fetch(field["id"])).size
        end && fields.map { |field| field.except("expected_count") } == payload.dig("interaction", "fields")
      end

      def reading_support?(variant)
        code = @unit.code
        if ReadingDocument::CODES.include?(code)
          ReadingDocument.build(code, variant.payload.dig("steps", 0, "data")).present?
        elsif %w[R-CP2-T03 R-CE1-T04 R-CE2-T03 R-CM1-C10 R-CM1-T04 R-CM1-T05 R-CM1-T09 R-CM2-T03].include?(code)
          return false unless SealedReader.reading_svg(variant)

          ReaderBoard.new(variant, theme: "light").call.fetch("drawings").any?
        else
          !SealedReader.reading_svg(@exercise) || SealedReader.reading_svg(variant).present?
        end
      end
    end
  end
end
