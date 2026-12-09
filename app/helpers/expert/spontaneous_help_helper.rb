module Expert::SpontaneousHelpHelper
  def spontaneous_situation(content)
    exercise = content.fetch("exercise", {})
    prompt = content.dig("example", "user_prompt").to_s
    # Read only the situation given to the coach, never its proposed answer.
    fields = situation_fields(prompt)
    instruction = fields["CONSIGNE REÇUE PAR L’ENFANT"] || fields["CONSIGNE DE LA TÂCHE RÉUSSIE"] || fields["CONSIGNE INITIALE"]
    gesture = fields["DERNIER GESTE OBSERVÉ DE L’ENFANT"] || fields["DERNIER GESTE RÉUSSI DE L’ENFANT"]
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
    when "SYNTHESE" then "Synthèse après réussite"
    when "CLOTURE_BLOCAGE" then "Fin de séance après blocage"
    end
  end
end
