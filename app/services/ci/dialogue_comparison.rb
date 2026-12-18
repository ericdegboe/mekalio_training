# frozen_string_literal: true

# Compare a first spoken turn only to the same child's same submitted answer,
# exercise version and attempt number. Gesture calls and praise are excluded.
class Ci::DialogueComparison
  MODES = { "dialogue" => Ci::DialogueReplay::CAMPAIGN, "combined" => Ci::CombinedReplay::CAMPAIGN }.freeze
  attr_reader :pairs, :summary, :coverage

  def initialize(scope)
    attempts = scope.where(campaign: MODES.values, correct: false)
    @coverage = coverage_for(attempts)
    @pairs = []
    @summary = {}
    return unless attempts.where(campaign: MODES["combined"]).exists?
    all = attempts.where.not(observations: []).order(id: :desc)
    rows = all.pluck(:id, :campaign, :child_id, :item_code, :curriculum_unit_version_id, :number, :answer,
      Arel.sql("intervention->'selected'->>'title'"), Arel.sql("intervention->'offered'"),
      Arel.sql("intervention->>'origin'"))
    calls = Ci::Exchange.where(attempt_id: all.reorder(nil).select(:id)).where(position: [nil, 0])
      .pluck(:attempt_id, :stage, :status, :duration_ms, :delivered_text).group_by(&:first)
    groups = {}
    rows.each do |id, campaign, child, code, version, number, answer, title, offered, workshop_origin|
      mode = MODES.key(campaign)
      initial = calls[id] || []
      choice = initial.find { |c| c[1] == "choice" }
      speech = mode == "combined" ? choice : initial.find { |c| c[1] == "speech" }
      next if speech&.last.blank? || !choice || initial.any? { |c| c[3].nil? }
      key = [child, code, version, number, answer]
      group = groups[key] ||= { child: child, item: code, number: number, answer: answer }
      # Rails can choose the workshop even when MEKA supplies the first phrase.
      group[mode] ||= { id: id, title: title, offered: offered, workshop_origin: workshop_origin,
        text: speech.last, millis: initial.sum { |c| c[3] }, fallback: speech[2] != "accepted" }
    end
    @pairs = groups.values.select { |row| MODES.keys.all? { |mode| row[mode] } }
    return if @pairs.empty?
    MODES.each_key do |mode|
      entries = @pairs.map { |row| row[mode] }
      durations = entries.pluck(:millis).sort
      @summary[mode] = { median: (durations[(entries.length-1)/2] + durations[entries.length/2]) / 2.0,
        rails_workshops: entries.count { |entry| entry[:workshop_origin] == "rails" },
        fallbacks: entries.count { |entry| entry[:fallback] } }
    end
  end

  private

  def coverage_for(attempts)
    MODES.transform_values do |campaign|
      # Only closed sequences with exactly the scheduled number of mistakes.
      ends = attempts.unscope(where: :correct).where(campaign: campaign, outcome: %w[demonstrated assisted])
        .where("activity->>'errors' = activity->>'target_errors'").distinct.pluck(:item_code, Arel.sql("activity->>'errors'"))
      counts = ends.map(&:last).tally
      { counts: (1..4).map { |n| counts.fetch(n.to_s, 0) },
        full: ends.group_by(&:first).count { |_, entries| entries.size == 4 } }
    end
  end
end
