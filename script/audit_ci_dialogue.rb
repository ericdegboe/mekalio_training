# bin/rails runner script/audit_ci_dialogue.rb FAMILY_ID [--strict]
# Read-only snapshot. Partial sequences, in-flight model calls and original
# off-target runs remain visible. Nothing here submits an answer or opens a turn.
abort "Relecture locale uniquement" if Rails.env.production?

class CiDialogueAudit
  CAMPAIGN = Ci::DialogueReplay::CAMPAIGN

  def initialize(family)
    @children = family.children.order(:id).limit(10).to_a
    raise "Dix profils requis" unless @children.size == 10
    @cases = []
    @calls = []
    @deviations = []
    @pending = []
    @next = {}
    @tools = Hash.new(0)
    @origins = Hash.new(0)
    @shared = 0
  end

  def report
    Ci::Catalog::SUBJECTS.each_key do |subject|
      @children.each_with_index { |child, slot| inspect_profile(subject, child, slot) }
      codes = Ci::Catalog.units(subject).flat_map { |unit| unit[:skills].flat_map { |s| s[:items].pluck(:code) } }
      by_code = @cases.select { |c| c[:subject] == subject }.group_by { |c| c[:code] }
      raise "Catalogue incomplet #{subject}" unless codes.sort == by_code.keys.sort
      by_code.each do |code, group|
        raise "Répartition #{code}" unless group.pluck(:child).uniq.size == 4 && group.pluck(:target).sort == [1, 2, 3, 4]
      end
    end
    total = summarize(@cases)
    { campagne: CAMPAIGN, termine: total[:restants].zero? && @pending.empty?,
      total: total, objectifs: split(:target), matieres: split(:subject), profils: split(:child),
      appels: @calls.group_by { |c| c[:stage] }.transform_values { |calls| call_stats(calls) },
      choix_partages: @shared, origine_ateliers: @origins, outils_affiches: @tools,
      ecarts: @deviations, en_attente: @pending, prochaines_etapes: @next }
  end

  private

  def inspect_profile(subject, child, slot)
    schedule = Ci::DialogueReplay.plan(subject, slot).map do |entry|
      { subject: subject, child: child.id, code: entry[:item][:code], target: entry[:target_errors],
        attempts: 0, wrong: 0, help: 0, success: 0, demonstrations: 0, deviations: 0, gestures: 0,
        choices: 0, speech: 0, fallback: 0 }
    end
    @cases.concat(schedule)
    queue = schedule.dup
    number = 1
    errors = 0
    rows = child.attempts.where(subject: subject, campaign: CAMPAIGN).order(:id).preload(:exchanges)
    rows.each do |a|
      record = queue.first
      raise "Ordre #{a.id}" unless record && a.item_code == record[:code] && a.number == number &&
        a.kind == "FREE" && a.activity["target_errors"] == record[:target]
      correct = a.answer.nil? ? nil : a.answer == a.expected
      errors += 1 if correct == false
      verdict = if correct then number == 1 ? "correct" : "assisted"
                elsif errors == 4 then "demonstrated"
                else "retry"
                end
      raise "Verdict #{a.id}" unless correct == a.correct && verdict == a.outcome && a.activity["errors"] == errors
      record[:attempts] += 1
      record[:wrong] += 1 if correct == false
      record[:help] += 1 if correct.nil?
      record[:success] += 1 if correct
      record[:demonstrations] += 1 if verdict == "demonstrated"
      inspect_exchanges(a, record)
      if verdict == "retry"
        number += 1
        next
      end
      queue.shift
      if errors == record[:target]
        record[:done] = true
      else
        @deviations << { profil: child.id, code: a.item_code, objectif: record[:target], erreurs: errors, fin: a.id }
        record[:deviations] += 1
        queue << record
      end
      number = 1
      errors = 0
    end
    return if queue.empty?
    @next[child.id] ||= {}
    @next[child.id][subject] = { code: queue.first[:code], objectif: queue.first[:target],
      essai: number, erreurs: errors, restants: queue.size }
  end

  def inspect_exchanges(attempt, record)
    choices, voices = attempt.exchanges.partition { |call| call.stage == "choice" }
    if attempt.guidance == "shared"
      source = Ci::Exchange.find(attempt.activity.fetch("exchange_id"))
      raise "Partage #{attempt.id}" unless choices.empty? && attempt.correct && source.status == "accepted" &&
        source.stage == "choice" && source.attempt.child.family_id == @children.first.family_id
      @shared += 1
    elsif choices.empty?
      @pending << { essai: attempt.id, manque: "choice" }
    elsif choices.length != 1 || choices.first.position
      raise "Choix multiples #{attempt.id}"
    end
    tool = attempt.intervention["selected"]
    @origins[attempt.intervention["origin"]] += 1 if attempt.intervention["origin"]
    events = attempt.observations
    if tool
      raise "Outil #{attempt.id}" unless attempt.intervention.fetch("offered").include?(tool["name"]) &&
        tool.key?("answer") == (attempt.outcome == "demonstrated")
      if events.empty?
        @pending << { essai: attempt.id, manque: "affichage" }
      else
        raise "Affichage #{attempt.id}" unless events.first["action"] == "affiche"
        @tools[tool["name"]] += 1
        record[:gestures] += events.size - 1
      end
    elsif events.any?
      raise "Geste sans atelier #{attempt.id}"
    end
    expected = events.each_index.reject { |i| events[i]["silent"] == true }
    actual = voices.pluck(:position)
    raise "Position #{attempt.id}" unless (actual - expected).empty? && actual.uniq == actual
    (expected - actual).each { |i| @pending << { essai: attempt.id, manque: "speech", position: i } }
    attempt.exchanges.each do |call|
      raise "Étape #{call.id}" unless %w[choice speech].include?(call.stage)
      request = JSON.parse(call.request_body)
      raise "Requête #{call.id}" unless call.model == Ci::Tutor::MODEL && call.model == request["model"] &&
        request["messages"].present? && !call.request_body.match?(/target_errors|objectif [1-4] erreur/)
      speech = call.stage == "speech"
      case call.status
      when "pending", "received"
        @pending << { appel: call.id, statut: call.status }
      when "accepted", "rejected"
        message = JSON.parse(call.response_body)["message"]
        raise "Réponse #{call.id}" unless call.http_status == 200 && message.is_a?(Hash)
        if speech && call.status == "accepted"
          raise "Texte #{call.id}" unless call.delivered_text == message["content"].to_s.strip
        end
      when "error"
        raise "Erreur sans détail #{call.id}" if call.error.blank?
      else raise "Statut #{call.id}"
      end
      if speech && %w[accepted rejected error].include?(call.status) && call.delivered_text.blank?
        raise "Parole absente #{call.id}"
      end
      fallback = %w[rejected error].include?(call.status)
      record[speech ? :speech : :choices] += 1
      record[:fallback] += 1 if fallback
      event = if speech then call.position.zero? ? "affichage" : "geste"
              elsif attempt.correct then "reussite"
              else attempt.answer.nil? ? "aide" : "erreur"
              end
      @calls << { stage: call.stage, event: event, status: call.status, fallback: fallback,
        rejection: call.rejection, ms: call.duration_ms }
    end
  end

  def call_stats(calls)
    ms = calls.pluck(:ms).compact.sort
    { nombre: calls.size, par_action: calls.pluck(:event).tally, statuts: calls.pluck(:status).tally,
      secours: calls.count { |c| c[:fallback] }, rejets: calls.pluck(:rejection).compact.tally,
      mediane_ms: ms[ms.size / 2], p95_ms: ms[(ms.size * 0.95).ceil - 1] }
  end

  def split(key)
    @cases.group_by { |c| c.fetch(key) }.sort.to_h.transform_values { |group| summarize(group) }
  end

  def summarize(group)
    done = group.count { |c| c[:done] }
    { exercices: group.pluck(:code).uniq.length, scenarios: group.size, valides: done, restants: group.size - done,
      ecarts: group.sum { |c| c[:deviations] }, essais: group.sum { |c| c[:attempts] },
      erreurs: group.sum { |c| c[:wrong] }, aides: group.sum { |c| c[:help] },
      reussites: group.sum { |c| c[:success] }, demonstrations: group.sum { |c| c[:demonstrations] },
      gestes: group.sum { |c| c[:gestures] }, choix: group.sum { |c| c[:choices] },
      paroles: group.sum { |c| c[:speech] }, secours: group.sum { |c| c[:fallback] } }
  end
end

Ci::Attempt.transaction(isolation: :repeatable_read) do
  Ci::Attempt.connection.execute("SET TRANSACTION READ ONLY")
  family = Ci::Family.where(demonstration: true).find(Integer(ARGV.fetch(0)))
  report = CiDialogueAudit.new(family).report
  puts JSON.pretty_generate(report)
  abort "Relecture incomplète" if ARGV.include?("--strict") && !report[:termine]
end
