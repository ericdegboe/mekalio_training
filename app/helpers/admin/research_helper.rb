module Admin::ResearchHelper
  MODES = { "chat" => "Chat", "app" => "App", "app_memory" => "App avec mémoire" }.freeze
  SUBJECTS = { "maths" => "Maths", "lecture" => "Lecture", "critique" => "Pensée critique" }.freeze
  VERDICTS = { "supported" => "Soutenue", "contradicted" => "Contredite", "inconclusive" => "Indécise" }.freeze
  SPLITS = { "train" => "Entraînement", "validation" => "Validation" }.freeze
  FORMATS = { "single_turn" => "Un tour sans historique", "A" => "A · Historique intégré",
    "B" => "B · Échanges successifs", "C" => "C · Historique dédoublonné", "decision_support" => "Choix du support" }.freeze
  KINDS = { "distillation" => "Distillation", "training" => "Entraînement", "evaluation" => "Évaluation",
            "diagnostic" => "Diagnostic", "decision" => "Décision", "voice" => "Voix" }.freeze
  STATES = { "draft" => "Brouillon", "running" => "En cours", "completed" => "Terminée", "failed" => "Échec",
             "interrupted" => "Interrompue", "admitted" => "Admise", "rejected" => "Rejetée", "frozen" => "Figé" }.freeze
  LABELS = [MODES, SUBJECTS, VERDICTS, SPLITS, KINDS, STATES, FORMATS].reduce(:merge).freeze
  MEASURES = {
    "planned" => "Prévues", "processed" => "Traitées", "admitted" => "Admises", "rejected" => "Rejetées",
    "chat_selected" => "Chat retenu", "legacy_app_excluded" => "Anciennes App écartées", "support_decisions" => "Décisions de support",
    "checkpoint" => "Point de contrôle", "initial_loss" => "Perte initiale", "validation_loss" => "Perte de validation",
    "duration_seconds" => "Durée (s)", "approval" => "Relecture", "base_pct" => "Gemma (%)", "meka_pct" => "MEKA (%)",
    "gain_points" => "Écart (points)", "paths" => "Parcours", "generations" => "Générations", "calls" => "Appels",
    "alerts_A" => "Alertes A", "alerts_B" => "Alertes B", "alerts_C" => "Alertes C", "alerts_D" => "Alertes D",
    "copies_A" => "Copies en A", "copies_B" => "Copies en B", "finals_A" => "Réussites en A", "finals_B" => "Réussites en B"
  }.freeze

  def lab_label(code)
    LABELS.fetch(code, code.presence || "—")
  end

  def lab_badge(code)
    key = { "supported" => "approved", "contradicted" => "rejected", "inconclusive" => "pending",
            "running" => "in_progress", "admitted" => "approved", "interrupted" => "pending" }.fetch(code, code)
    status_badge(key, lab_label(code))
  end

  REJECTION_GUARDS = {
    "G1_pass" => "Autonomie et guidage", "G2_pass" => "Exactitude du contenu",
    "G3_pass" => "Ton ou consignes inadaptés", "G4_negatif_pass" => "Souvenir inapproprié",
    "G4_positif_pass" => "Mémoire utile ignorée"
  }.freeze

  def lab_rejection_summary(reason)
    return "Motif non renseigné" if reason.blank?
    return "Mistral · Échec après plusieurs essais" if reason == "mistral_failed_after_regens"
    return "Séance sans clôture" if reason == "session_not_closed"
    return "Autre motif de rejet" unless reason.start_with?("voice_rejected_by_astra(")

    guards = reason.scan(/\bG\d+(?:_\w+)?_pass\b/).uniq.filter_map { |key| REJECTION_GUARDS[key] }
    guards.any? ? "Astra · #{guards.join(' · ')}" : "Réponse refusée par Astra"
  end

  def lab_select(key, prompt, values)
    selected = @filters[key.to_s]
    options = values.is_a?(Hash) ? values.invert : values
    select_tag key, options_for_select(options, selected), include_blank: prompt, aria: { label: prompt }
  end

  def lab_number(value)
    number_with_precision(value, precision: 6, separator: ",", strip_insignificant_zeros: true) if value
  end

  def lab_cost(micros)
    micros.nil? ? "—" : "#{lab_number(micros / 1_000_000.0)} $"
  end

  def lab_prompt(text)
    if text.include?("Dernière réponse de l'élève")
      statement, answer = text.split("Dernière réponse de l'élève", 2)
      question = statement.split("Historique des échanges").first.to_s.split("Énoncé : ", 2).last.to_s.strip
      return [question, answer.sub(/\A\s*:\s*/, "").split("\n\nRéponds").first]
    end

    data = JSON.parse(text[/\{.*\}/m].to_s)
    state = data.fetch("tour", data)
    context = state.fetch("contexte_app", {})
    phase = context.values_at("verdict_deterministe", "mode_attendu").compact.join(" · ")
    [state["enonce"], state["reponse_eleve"], phase, data["options"]]
  rescue JSON::ParserError
    [nil, text, nil]
  end
end
