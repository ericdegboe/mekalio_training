module Expert::SpontaneousHelpHelper
  def spontaneous_situation(content)
    exercise = content.fetch("exercise", {})
    prompt = content.dig("example", "user_prompt").to_s
    # Support V2 structured JSON context cleanly (CI V2 / EXP-12)
    if prompt.lstrip.start_with?("{")
      parsed = JSON.parse(prompt) rescue nil
      if parsed.is_a?(Hash) && (parsed["consigne"].present? || parsed["dernier_geste"].present?)
        return v2_spontaneous_situation(parsed, exercise)
      end
    end
    # Read only the situation given to the coach, never its proposed answer.
    fields = situation_fields(prompt)
    instruction = fields["CONSIGNE REÇUE PAR L’ENFANT"] || fields["CONSIGNE DE LA TÂCHE RÉUSSIE"] || fields["CONSIGNE INITIALE"]
    gesture = fields["DERNIER GESTE OBSERVÉ DE L’ENFANT"] || fields["DERNIER GESTE RÉUSSI DE L’ENFANT"] || fields["DERNIER GESTE ET ANALYSE FACTUELLE DE L’APPLICATION"]
    scene = fields["SCÈNE ET ÉTAT ACTUEL VÉRIFIÉ PAR L’APPLICATION"] || fields["DERNIÈRE SCÈNE OBSERVÉE (verification_neuve)"]
    # Older examples use free text instead of separate fields. Keep it visible.
    narrative = prompt.presence unless gesture || instruction || scene

    {
      intervention: intervention_label(fields["MODE_INTERVENTION"]),
      initial_instruction: fields["CONSIGNE INITIALE"].present?,
      instruction: instruction || exercise["prompt_text"].presence,
      gesture: gesture,
      scene: scene&.sub(/\AScène \([^)]*\)\s*:\s*/, "") || exercise.dig("scene", "scene_description").presence,
      narrative: narrative
    }
  end

  private

  def v2_spontaneous_situation(ctx, exercise)
    screen = ctx["ecran"].is_a?(Hash) ? ctx["ecran"] : {}
    dg = ctx["dernier_geste"].is_a?(Hash) ? ctx["dernier_geste"] : {}
    parts = []
    geste = dg["geste"].presence || dg["reponse_enfant"].presence
    parts << "Geste : « #{geste} »" if geste.present?
    parts << "Télémétrie : #{dg['telemetrie']}" if dg["telemetrie"].present?
    parts << "Résultat appli : #{dg['statut']}" if dg["statut"].present?
    hist = Array(ctx["historique"])
    prior_aids = hist.select { |h| h.is_a?(Hash) && h["role"] == "professeur" }
    if prior_aids.any?
      summary = prior_aids.map { |h| "#{h['outil_choisi']} : « #{h['message_enfant']} »" }.join(" → ")
      parts << "Aides déjà données : #{summary}"
    end

    mode_str = ctx["mode"].to_s
    essai_num = ctx["numero_essai"]
    badge = if mode_str == "DEMONSTRATION"
              "#{ctx['unite']} · Démonstration guidée"
            elsif essai_num.present?
              "#{ctx['unite']} · Essai n°#{essai_num} (#{mode_str.presence || 'INDICE'})"
            else
              [ctx["unite"], mode_str.presence].compact.join(" · ")
            end

    {
      intervention: badge.presence,
      initial_instruction: false,
      instruction: screen["consigne"].presence || ctx["consigne"].presence || exercise["prompt_text"].presence,
      gesture: parts.join(" — ").presence,
      scene: screen["scene"].presence || ctx["scene"].presence || exercise.dig("scene", "scene_description").presence,
      narrative: nil
    }
  end

  def situation_fields(prompt)
    sections = {}
    lines = nil
    prompt.each_line do |line|
      header = line.match(/\A([[:upper:]][[:upper:]\d _’'-]*(?:\([^)]+\))?)[ \t]*:[ \t]*(.*)/)
      if header
        lines = sections[header[1].strip.tr("'", "’")] = [ header[2].strip ]
      elsif lines
        lines << line.strip
      end
    end
    sections.transform_values { |section| section.join("\n").strip.presence }
  end

  def intervention_label(mode)
    case mode
    when /\AINDICE \(aide n°(\d+)\)\z/ then "Aide n°#{Regexp.last_match(1)}"
    when "DEMONSTRATION" then "Démonstration guidée"
    when "SYNTHESE" then "Synthèse après réussite"
    when "CLOTURE_BLOCAGE" then "Fin de séance après blocage"
    end
  end
end
