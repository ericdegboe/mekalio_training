module MekaV2
  module Pupil
    module Analogue
      DATA = %w[payload speech_specs template_defaults vision_sheet revision provenance].freeze

      module_function

      def resolve(exercise)
        seed = exercise.template_defaults["analogue_seed"]
        return unless seed.present?

        unless exercise.curriculum_unit.grade_level.code == "CI"
          return reading_variant(exercise, seed) if exercise.curriculum_unit.subject == "READ"
          return
        end

        variant = exercise.dup
        Resolver.call([variant], exercise.code => { "reference_seed" => seed })
        return if variant.payload == exercise.payload || missing_audio?(exercise, variant)

        variant.attributes.slice(*DATA)
      rescue ArgumentError, KeyError, Sources::Unavailable => error
        Rails.logger.info("Analogue scellé indisponible · #{exercise.code} · #{error.class}")
        nil
      end

      def reading_variant(exercise, seed)
        unit = exercise.curriculum_unit
        directory = Sources.units("READ", unit.grade_level.code).join(unit.code)
        references = Sources.json(directory.join("variants.json")).fetch("variants")
        reference = references.find { |row| row["reference_id"] == exercise.code }
        return unless reference && reference["reference_seed"] == exercise.template_defaults["reference_seed"]

        row = reference.fetch("versions").find { |version| version["seed"] == seed }
        return unless row && row["unit_id"] == unit.code && row["reference_id"] == exercise.code &&
          row["model_sha256"] == reference["model_sha256"]
        payload = row.fetch("exercise")
        return unless payload["role"] == exercise.payload["role"] && payload["subject"] == "READ" &&
          payload["grade"] == unit.grade_level.code && Document.canonical(payload.fetch("unit")) == unit.code

        payload = payload.merge("unit" => unit.code, "prerequisites" => payload.fetch("prerequisites").map { |code| Document.canonical(code) })
        variant = exercise.dup
        stimuli = ReadingStimuli.resolve(row.fetch("stimuli"), exercise.lesson.autonomy_contract)
        # Upper-grade listening variants carry their own token/slot instead
        # of the stimulus_id/field_id pair used by the imported references.
        stimuli = stimuli.map do |cue|
          next cue unless cue["kind"] == "spoken_source" && cue["token"].present? && cue["slot"].present?

          { "stimulus_id" => cue["token"], "field_id" => cue["slot"] }.merge(cue)
        end
        variant.assign_attributes(payload: payload, revision: Meka::Exercise.digest(payload),
          template_defaults: exercise.template_defaults.merge("reference_seed" => seed, "reference_inputs" => row.fetch("parameters")),
          speech_specs: Importer.lock_speech(stimuli),
          provenance: exercise.provenance.merge("blind_id" => row.fetch("blind_id")),
          vision_sheet: nil)
        return if missing_audio?(exercise, variant)
        return if SealedReader.reading_svg(exercise) && !SealedReader.reading_svg(variant)

        variant.attributes.slice(*DATA)
      end

      def missing_audio?(exercise, variant)
        return false unless exercise.curriculum_unit.subject == "READ"

        task = Task.new(variant)
        task.audio_blocked? || (Voice.bindings(exercise).any? && task.clips.empty?)
      end
    end
  end
end
