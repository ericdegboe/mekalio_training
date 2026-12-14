class TeacherReviewContent
  # Replays are bound to the exact prompt, scene description and recorded gesture.
  N01_REPLAYS = {
    "16b4629f0909df1fff82d43985f0c04aadc71222a2b0cacd83056f32ea71829a" => "RES3-01-A",
    "14059801437151bc7b9d2f988b8696372d20b2aff2b082971debeb90063b8cc4" => "RES3-01-B",
    "690d473eb19a0b3659763a6b61f3d6944693b447ff09446bdf8900db44bbbd53" => "RES3-02-A",
    "7ddd0e5709ec24e10215bbe5739fee66f5fdf643de1da0ebf27d5e87bb70ecb8" => "RES3-02-B",
    "cbf2695ab66db316dc44fc95ef1f4a4f7c04cbbfe09220dd392b3828bbbd2d8b" => "RES3-03-A",
    "fa470a9a727d589d9d81020b713065574e1a379cf6b836234e8f2f3e983eea0d" => "RES3-03-B",
    "a5e28e729cd96d51c8c3d7bec1fb72345db4ee3979d20999fc50ee3ef7a0a4b5" => "RES3-04-A",
    "75008858029c23e28478032432c3cfa94e1cdd55848f36c412828af3bcdbb060" => "RES3-04-B",
    "ee1df838697e598a52e3f9565463a29f2c16fd711fdb902122b054c2d46ddd52" => "RES3-05-A",
    "dc699b295a22052a58a9d3a47fe217fc03a640525a12fde22e76f6ef6a84a354" => "RES3-05-B"
  }.freeze

  def self.for(item)
    if item.is_a?(CurriculumUnitVersion)
      item = CurriculumUnitVersion.includes(notion: { chapter: :subject }).find(item.id) unless item.has_attribute?(:course)
      unit = item.attributes.slice("id", "title", "version_number", "course", "exercises", "assessment")
      return { "notion_id" => item.notion_id, "unit" => unit.merge("code" => item.notion.code, "subject" => item.notion.subject.name) }
    end

    exercise = item.is_a?(Exercise) ? item : item.exercise
    notion_id = case item
                when Exercise then item.notion_id
                when TrainingExample then item.dataset_version.notion_id
                when BlindDuelItem then item.blind_duel.notion_id
                end
    content = { "notion_id" => notion_id }
    if exercise
      version = exercise.exercise_versions.find_by(version_number: exercise.current_version_number)
      content["exercise"] = exercise.attributes.slice("code", "title", "current_version_number", "scene_key", "prompt_text",
        "expected_answer", "pedagogical_intent", "sub_notion", "available_tools").merge(
        "exercise_version_id" => version&.id,
        "capture_scene" => exercise.metadata["capture_scene"],
        "tool_scene_spec" => exercise.tool_scene_spec,
        "scene_display_title" => exercise.scene_display_title,
        "scene" => exercise.metadata.slice("scene_description", "ordre_objets", "etat_visuel_courant", "statut_app",
          "dernier_geste_enfant", "historique_avant_duel"))
    end
    case item
    when TrainingExample
      content["example"] = item.attributes.slice("code", "sub_notion", "user_prompt", "target_outil", "target_message_enfant",
        "target_action_attendue").merge("dataset_code" => item.dataset_version.code, "available_tools" => tools_for(item))
    when BlindDuelItem
      content["duel_item"] = item.attributes.slice("case_code", "sub_notion", "scene_key", "prompt_text", "child_gesture_summary", "available_tools")
        .merge("duel_code" => item.blind_duel.code, "candidates" => item.public_candidates_for_teacher)
      content["duel_item"]["capture_geste"] = exercise&.metadata&.dig("captures_gestes", item.case_code)
      # Retain the original assignment of letters for authorized export, even after another import.
      content["sealed_mapping"] = item.sealed_mapping
      content["sealed_model_codes"] = item.sealed_mapping.keys.index_with { |letter| item.revealed_model_for(letter)&.code }
      description = exercise&.metadata&.fetch("scene_description", nil).presence || exercise&.expected_answer
      fingerprint = Digest::SHA256.hexdigest([ item.prompt_text, description, item.child_gesture_summary ].join("\n"))
      content["replay"] = N01_REPLAYS[fingerprint] if N01_REPLAYS.key?(fingerprint)
    end
    content
  end

  def self.tools_for(item)
    if item.user_prompt.to_s.lstrip.start_with?("{")
      parsed = JSON.parse(item.user_prompt) rescue nil
      if parsed.is_a?(Hash) && parsed["outils_disponibles"].is_a?(Array)
        list = parsed["outils_disponibles"].filter_map { |t| t.is_a?(Hash) ? t["nom"].presence : t.to_s.presence }.uniq
        return list if list.any?
      end
    end
    raw = item.simulated_dialogue&.available_tools.presence || item.exercise&.available_tools.presence ||
      item.dataset_version.notion.available_tools
    Array(raw).filter_map { |tool| tool.is_a?(Hash) ? tool["code"].presence : tool.to_s.presence }.uniq
  end

  def self.form_token(assignment, key, content)
    # jsonb does not preserve object key order. Canonicalizing allows a locked draft to be resumed.
    encoded = JSON.generate(canonical(content))
    Rails.application.message_verifier(:teacher_review).generate([ assignment.id, key, Digest::SHA256.hexdigest(encoded) ])
  end

  def self.canonical(value)
    case value
    when Hash then value.keys.sort.to_h { |k| [ k, canonical(value.fetch(k)) ] }
    when Array then value.map { |v| canonical(v) }
    else value
    end
  end
  private_class_method :canonical
end
