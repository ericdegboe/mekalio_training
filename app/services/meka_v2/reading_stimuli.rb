module MekaV2
  # CI stores early isolated sounds once in the root ledger. Later bindings
  # and edited variants can already contain their own complete definition.
  module ReadingStimuli
    module_function

    def resolve(rows, autonomy)
      if rows.is_a?(Hash)
        registry = autonomy.fetch("stimuli").index_by { |spec| spec.fetch("token") }
        return rows.map do |field, token|
          spec = registry.fetch(token)
          unless %w[approved training_allowed publication_allowed microphone_required media_available].all? { |key| spec[key] == false }
            raise ArgumentError, "Définition sonore non conforme"
          end
          spec.merge("field_id" => field, "stimulus_id" => token)
        end
      end

      missing = rows.select { |s| s["stimulus_id"] && !s["stimulus_spec"] && !s["token"] }
      return rows if missing.empty?
      registry = autonomy.fetch("stimuli").index_by { |s| s.fetch("stimulus_id") }
      rows.map do |cue|
        next cue unless missing.include?(cue)
        entry = registry.fetch(cue.fetch("stimulus_id"))
        definition = entry.fetch("stimulus_spec")
        unless definition.is_a?(Hash) && definition.present? &&
            %w[approved training_allowed publication_allowed].all? { |k| definition[k] != true }
          raise ArgumentError, "Définition sonore non conforme"
        end
        entry.slice("approved", "training_allowed", "publication_allowed", "microphone_required").merge(cue)
          .merge("stimulus_spec" => definition)
      end
    end

    def backfill!(unit, folder)
      rows = unit.exercises.lock.order(:id).select do |ex|
        ex.speech_specs.any? { |s| s["stimulus_id"] && !s["stimulus_spec"] && !s["token"] }
      end
      return if rows.empty?
      autonomy = Sources.json(folder.join("autonomy.json"))
      rows.each do |ex|
        specs = resolve(ex.speech_specs, autonomy)
        ex.update!(speech_specs: Importer.lock_speech(specs))
      end
    end
  end
end
