# One bounded, verifiable link. Only titles, methods and exercises from the
# catalogue are eligible for speech. IDs stay in the parent's audit trail.
class Ci::Recollection
  LINKS = {
    "M06" => ["M03", "Comparer deux groupes aide à ranger les nombres."],
    "M08" => ["M07", "On cherche la partie qui manque pour faire dix."],
    "M09" => ["M07", "On réunit les deux parties pour trouver le tout."],
    "M10" => ["M07", "On connaît le tout et on cherche ce qui reste."],
    "M11" => ["M07", "Le nombre caché peut être une partie ou le tout."],
    "M14" => ["M09", "On peut additionner les unités et garder la dizaine."],
    "M15" => ["M08", "On complète dix avant de compter le reste."],
    "M16" => ["M15", "Dix sert encore de repère, cette fois en reculant."],
    "M17" => ["M13", "Chaque paquet de dix forme une dizaine."],
    "M18" => ["M17", "Pour ranger les nombres, on compare d’abord les dizaines."],
    "M19" => ["M17", "On aligne les unités avec les unités et les dizaines avec les dizaines."],
    "L04" => ["L03", "On suit encore l’ordre de l’histoire, avec un moment en plus."],
    "L06" => ["L05", "On relie chaque nouvelle lettre à son son."],
    "L07" => ["L05", "Une lettre peut avoir deux formes."],
    "L12.3" => ["L01.1", "On repère un prénom et on cherche qui fait l’action."],
    "L12.4" => ["L08", "On sépare les mots de la phrase."],
    "PC01.2" => ["PC01.1", "On suit le même détail quand il change de place."],
    "PC02" => ["PC01", "On retrouve un détail pour comparer deux dessins."],
    "PC03" => ["PC02", "Un détail commun aide à trier les cartes."],
    "PC04" => ["PC01", "On vérifie ce qui est vraiment visible."],
    "PC09" => ["PC08", "Pour vérifier son idée, on change une seule chose."]
  }.freeze

  def self.question(memory)
    support = memory["atelier"]
    title = memory.fetch("exercice").sub(/\s*\?\z/, "")
    phrase = "de #{title}".sub(/\Ade le /, "du ").sub(/\Ade les /, "des ")
    "Tu te souviens #{phrase}#{support ? " avec « #{support} »" : ''} ?"
  end

  def initialize(attempt, task)
    @a, @task = attempt, task
  end

  def find
    return unless @a.number == 1 || @a.correct
    rows = @a.child.attempts.where(subject: @a.subject, campaign: @a.campaign).where("id < ?", @a.id).order(id: :desc)
    # Leave at least one complete exercise between two reminders.
    recent = rows.limit(12).pluck(:number, Arel.sql("intervention ? 'recall'"))
    recent.each_with_index do |(number, recalled), i|
      return if recalled
      break if number == 1 && i >= @a.number - 1
    end
    # Skill-level links and sibling analogies are not prerequisites.
    previous, bridge = LINKS[@a.skill] || LINKS[@a.unit]
    edges = Ci::KnowledgeGraph.links(@a.unit)
    ids = edges.map { |id,| id.delete_prefix("CI-") }
    # Unit hints only verbalise existing edges. The sole sibling analogy
    # between addition and subtraction shares the CI-M08 prerequisite.
    previous = nil if previous && !previous.include?(".") && !ids.include?(previous) &&
      !(@a.unit == "M16" && (Ci::KnowledgeGraph.links(previous).map(&:first) & edges.map(&:first)).include?("CI-M08"))
    eligible = rows.where(correct: true).where.not(item_code: @a.item_code)
    linked = previous && eligible.where(previous.include?(".") ? { skill: previous } : { unit: previous }).first
    graph_source = @a.child.attempts.where(campaign: @a.campaign, unit: ids, correct: true)
      .where("id < ?", @a.id).order(id: :desc).first
    if graph_source && (linked.nil? || !previous.include?(".") && graph_source.id > linked.id)
      linked = graph_source
      edge = edges.find { |id,| id == "CI-#{linked.unit}" }
      bridge = edge[1] == "passerelles" ? edge[2] : @task[:skill][:principle]
    end
    same = eligible.where(skill: @a.skill).first
    same ||= eligible.where(skill: %w[M15.1 M15.2 M15.3]).first if %w[M15.1 M15.2 M15.3].include?(@a.skill)
    source = @a.correct ? linked || same : same || linked
    return unless source
    return if source == linked && @a.unit == "M16" && !@task[:item][:prompt].include?("−")
    # Never infer that a particular method was used from a correct answer alone.
    aid = @a.child.attempts.where(campaign: @a.campaign, item_code: source.item_code).where("id < ?", source.id).first if source.number > 1
    aid = nil unless aid&.outcome == "retry" && aid.observations.any? &&
      Ci::GestureContext.new(aid, aid.observations.size - 1).retained_events.any?
    return unless source == linked || aid || @a.correct
    label = source.activity["title"].to_s.sub(/\s*\?\z/, "")
    prompt = source.activity["prompt"].to_s
    label = prompt.delete_suffix(" = ?") if prompt.match?(/\A\d+ [−+] \d+ = \?\z/)
    label = "l’histoire du bonjour" if source.skill == "L01.1"
    label = "le jeu des détails" if source.skill == "PC01.1"
    # A support is credited only if it was actually manipulated.
    episode = aid&.observations&.drop(1)&.filter_map { |event| event.dig("learning", "verified") }&.last
    episode = nil unless episode&.dig("statut_etape") == "JUSTE"
    method = aid&.intervention&.dig("selected", "title")
    method_name = aid&.intervention&.dig("selected", "name")
    link = source == linked ? bridge : @task[:skill][:principle]
    # A spelling rule with an exception in the prior word can be misleading.
    if %w[L12.1 L12.2].include?(@a.skill)
      return unless source.expected == @a.expected
      link = "Deux lettres ensemble peuvent faire un seul son."
    end
    if source != linked && source.unit == "M15"
      link = method_name == "droite_numerique" ? "On avance à partir du premier nombre." : "On complète dix puis on ajoute le reste."
    end
    return if link.blank? || label.blank?
    return if !@a.correct && (label + " " + link).match?(/(?<![[:alnum:]])#{Regexp.escape(@a.expected)}(?![[:alnum:]])/i)
    { source_id: source.id, acquis: episode, support_id: aid&.id, exercice: label, atelier: method, outil: method_name, lien: link }.compact
  end
end
