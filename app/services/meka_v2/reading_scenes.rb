module MekaV2
  # The manuscript and the resolver must describe the same public drawing.
  # Never infer a tile or its position from the private answer.
  module ReadingScenes
    module_function

    def identifier(payload)
      payload.fetch("steps").flat_map { |step| step.dig("data", "parameters") || [] }
        .find { |p| p["id"] == "scene_set" }&.fetch("value")
    end

    def build(payload, scenes, bank_codes, speech)
      key = identifier(payload)
      return nil if key.nil? && scenes.nil?
      unless scenes.is_a?(Hash) && scenes.any? && key == "scene_#{Meka::Exercise.digest(scenes).first(24)}"
        raise ArgumentError, "Scènes incompatibles avec le support · #{payload['code']}"
      end
      bank = bank_codes.grep(/\AREAD-CI-[67]-RENDERING\z/).sole
      fields = payload.dig("interaction", "fields").index_by { |field| field.fetch("id") }
      slots = speech.select { |spec| spec["stimulus_id"] }.pluck("field_id")
      raise ArgumentError, "Champs visuels incompatibles" unless fields.keys.sort == scenes.keys.sort
      scenes.each do |id, tiles|
        raise ArgumentError, "Nombre de vignettes incompatible" unless tiles.size == fields.fetch(id).fetch("options").size
        tiles.each do |tile|
          raise ArgumentError, "Piste visuelle absente" if tile["slot"] && !slots.include?(tile["slot"])
        end
      end
      { "scene_set" => key, "rendering_bank" => bank, "scenes" => scenes, "media_available" => false }
    end

    # A completed import may predate vision_sheet. Fill that gap only. A
    # previously edited exercise must retain its saved inputs and card order.
    def backfill!(unit, folder)
      missing = unit.exercises.where(vision_sheet: nil).select { |e| identifier(e.payload) }
      return if missing.empty?
      refs = Sources.json(folder.join("review.json")).fetch("references").index_by { |r| r.fetch("reference_id") }
      changed, originals = missing.partition { |e| e.template_defaults.fetch("reference_inputs") != refs.fetch(e.code).fetch("parameters") }
      originals.each do |e|
        scenes = refs.fetch(e.code).fetch("scenes")
        e.update!(vision_sheet: build(e.payload, scenes, e.template_defaults.fetch("variable_bank_codes"), e.speech_specs))
      end
      Resolver.call(changed)
      changed.each do |e|
        raise ArgumentError, "Révision différente · #{e.code}" unless e.changes.keys == ["vision_sheet"]
        e.save!
      end
    end
  end
end
