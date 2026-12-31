module Research
  module Coverage
    module_function

    # Count the actual messages sent to the model. A support decision is not a voice turn.
    def compute(items)
      totals, warnings = {}, []
      summary = { "totals" => totals, "warnings" => warnings, "partial_guidance" => {} }
      %w[train validation].each do |split|
        rows = items.select { |item| item.split == split }
        voices = rows.select { |item| item.item_kind == "voice" }
        totals[split] = { "items" => rows.size, "voices" => voices.size, "decisions" => rows.size - voices.size,
          "assistant_turns" => rows.sum(&:turn_count), "voice_turns" => voices.sum(&:turn_count),
          "tokens" => rows.sum(&:token_count), "assistant_tokens" => rows.sum(&:assistant_token_count) }
        summary[split] = voices.group_by do |item|
          c = item.conversation
          { "mode" => c.mode, "subject" => c.subject, "memory" => c.mode == "app_memory",
            "turn_count" => item.turn_count, "trajectory" => item.trajectory }
        end.map { |key, group| key.merge("count" => group.size) }.sort_by { |row| row.values.map(&:to_s) }

        label = split == "train" ? "Entraînement" : "Validation"
        app = voices.reject { |item| item.conversation.mode == "chat" }
        partials = { "with_memory" => 0, "without_memory" => 0, "consecutive" => 0 }
        summary["partial_guidance"][split] = partials
        app.each do |item|
          states = contexts(item.messages)
          flags = states.map { |ctx| ctx["verdict_deterministe"] == "PARTIEL" && ctx["mode_attendu"] == "GUIDER" }
          partials[item.conversation.mode == "app_memory" ? "with_memory" : "without_memory"] += flags.count(true)
          partials["consecutive"] += 1 if flags.each_cons(2).any? { |a, b| a && b }
        end
        if app.empty?
          warnings << "#{label} · Aucun dialogue App."
          next
        end
        paths = app.map { |item| item.trajectory.scan(/GUIDER|TRANSMETTRE|DEMONTRER/) }
        unless paths.any? { |path| path.count("GUIDER") >= 2 && path.last == "TRANSMETTRE" }
          warnings << "#{label} · Aucune réussite App après deux guidages ou plus."
        end
        warnings << "#{label} · Aucune démonstration App." unless paths.any? { |path| path.last == "DEMONTRER" }
        if paths.all? { |path| path == %w[GUIDER TRANSMETTRE] }
          warnings << "#{label} · Les #{app.size} dialogues App passent tous du premier guidage à la réussite."
        end
      end
      summary
    end

    def contexts(messages)
      messages.select { |m| m["role"] == "user" }.map do |message|
        text = message.fetch("content")
        first, last = text.index("{"), text.rindex("}")
        raise ArgumentError, "Contexte App manquant" unless first && last
        JSON.parse(text[first..last]).fetch("contexte_app")
      end
    end
  end
end
