# Vérification après passage dans le navigateur. Aucune requête d'exercice,
# génération de réponse ou modification de progression.
abort "Relecture locale uniquement" if Rails.env.production?
Ci::Attempt.transaction do
  Ci::Attempt.connection.execute("SET TRANSACTION READ ONLY")
  family = Ci::Family.where(demonstration: true).find(Integer(ARGV.fetch(0)))
  children = family.children.order(:id).limit(10).to_a
  raise "Dix profils requis" unless children.size == 10
  entries = family.attempts.where(campaign: Ci::Replay::CAMPAIGN).order(:id).preload(:exchanges).to_a
  catalogue = Ci::Catalog::SUBJECTS.keys.flat_map do |subject|
    Ci::Catalog.units(subject).flat_map { |unit| unit[:skills].flat_map { |skill| skill[:items].pluck(:code) } }
  end
  groups = entries.group_by(&:item_code)
  missing = catalogue - groups.keys
  extra = groups.keys - catalogue
  raise "Absents #{missing.inspect}, inconnus #{extra.inspect}" unless missing.empty? && extra.empty?
  groups.each do |code, trials|
    mistakes = trials.count { |a| a.correct == false }
    expected_end = mistakes == 4 ? "demonstrated" : "assisted"
    valid = trials.pluck(:child_id).uniq.one? && trials.pluck(:number) == (1..trials.size).to_a &&
      mistakes.between?(1, 4) && trials.last.outcome == expected_end &&
      trials[0...-1].all? { |a| a.outcome == "retry" && a.correct == false } &&
      trials.all? { |a| !a.answer.nil? && a.correct == (a.answer == a.expected) && a.kind == "FREE" }
    raise "Suite incomplète #{code}" unless valid
  end

  mistakes = entries.select { |a| a.correct == false }
  calls = entries.flat_map(&:exchanges)
  raise "Nombre d’appels incohérent" unless calls.size == mistakes.size
  mistakes.each do |a|
    call = a.exchanges.sole
    req, res = [call.request_body, call.response_body].map { |body| JSON.parse(body) }
    tools = req.fetch("tools").map { |t| t.dig("function", "name") }
    raise "Contrat #{a.id}" unless call.model == Ci::Tutor::MODEL && req["model"] == call.model &&
      call.http_status == 200 && %w[accepted rejected].include?(call.status) &&
      req.fetch("messages").any? && res["message"].is_a?(Hash) && a.guidance != "pending" &&
      tools == a.intervention.fetch("offered")
    selected = a.intervention["selected"]
    if selected
      raise "Affichage #{a.id}" unless tools.include?(selected["name"]) && a.observations.first&.fetch("action") == "affiche" &&
        selected.key?("answer") == (a.outcome == "demonstrated")
      if a.intervention["origin"] == "meka"
        fn = res.fetch("message").fetch("tool_calls").sole.fetch("function")
        raise "Choix #{a.id}" unless call.status == "accepted" && fn["name"] == selected["name"] && fn["arguments"] == {}
      end
    else
      raise "Abstention #{a.id}" unless a.intervention["origin"] == "text" && a.observations.empty?
    end
  end
  children.each do |child|
    Ci::Catalog::SUBJECTS.each_key do |subject|
      raise "Parcours restant" unless Ci::Replay.new(child, subject).current.nil?
      raise "Acquis perdus" unless Ci::Path.new(child, subject).summary.values_at(:completed, :total).uniq.one?
      memory = Ci::Memory.new(child, subject, campaign: Ci::Replay::CAMPAIGN)
      memory.stats.each_value do |by_tool|
        by_tool.each_value do |stat|
          raise "Erreur volontaire comptée en autonomie" unless stat[:transfer] == [0, 0] && stat[:retention] == [0, 0]
        end
      end
    end
  end
  split = lambda do |attempts|
    counts = attempts.select { |a| a.correct == false }.group_by(&:item_code).values.map(&:size)
    { exercices: counts.size, erreurs: counts.sum, distribution: counts.tally.sort.to_h, interactions: attempts.size }
  end
  used = mistakes.filter_map { |a| a.intervention.dig("selected", "name") }.uniq
  codes = Ci::WorkshopEvents::MATHS.keys + ["petit_defi"] + Ci::WorkshopEvents::LECTURE.keys + Ci::WorkshopEvents::PENSEE.keys
  durations = calls.pluck(:duration_ms).sort
  snapshots = mistakes.map { |a| a.intervention.fetch("memory") }.select(&:present?)
  old_transfer = snapshots.count do |profile|
    profile.values.any? { |tool| tool.values.any? { |s| s.fetch("transfer").last.positive? } }
  end
  puts JSON.pretty_generate(total: split.call(entries), matieres: entries.group_by(&:subject).transform_values(&split),
    profils: entries.group_by(&:child_id).sort.to_h.transform_values(&split), acquis: entries.pluck(:skill).uniq.size,
    versions: entries.pluck(:curriculum_unit_version_id).compact.uniq.size, appels: calls.size, statuts: calls.pluck(:status).tally,
    latence_ms: { mediane: durations[durations.size / 2], p95: durations[(durations.size * 0.95).ceil - 1] },
    rejets: calls.pluck(:rejection).compact.tally, choix: mistakes.map { |a| a.intervention["origin"] }.tally,
    textes: mistakes.pluck(:guidance).tally, decisions_avec_historique: snapshots.size,
    historiques_avec_transfert_avant_correctif: old_transfer,
    noms_affiches: used.length, non_affiches: codes - used,
    noms_manipules: mistakes.select { |a| a.observations.size > 1 }.map { |a| a.intervention.dig("selected", "name") }.uniq.size,
    ateliers_manipules: mistakes.count { |a| a.observations.size > 1 }, gestes: mistakes.sum { |a| a.observations.drop(1).size },
    rappels_outil: calls.count { |e| JSON.parse(e.request_body)["messages"].any? { |m| m["role"] == "tool" } })
end
