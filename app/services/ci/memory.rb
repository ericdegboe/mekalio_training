# A read model over immutable answers and acknowledged workshops. No sibling
# history, model-generated profile or global learning-style label.
class Ci::Memory
  WINDOW = 30.minutes
  attr_reader :stats, :recent

  def initialize(child, subject, campaign: nil, before: nil)
    rows = child.attempts.where(subject: subject, campaign: campaign)
    rows = rows.where("id < ?", before) if before
    @stats = {}
    @recent = []
    @last = {}
    @viewed = {}
    @waiting = {}
    @retention = {}
    cutoff = WINDOW.ago
    rows.order(:id).pluck(:skill, :item_code, :kind, :correct, :number, :created_at,
      Arel.sql("intervention->'selected'->>'name'"), Arel.sql("intervention->'selected'->>'title'"),
      Arel.sql("jsonb_array_length(observations)"), Arel.sql("intervention ? 'carry'"),
      :outcome).each do |skill, item, kind, correct, number, at, tool, title, events, carry, outcome|
      @recent << [at, correct] if at >= cutoff
      # One continuing workshop is one exposure. Score it at the end of
      # the sequence, even when a later hint needed no additional gesture.
      if carry && events.positive? && outcome == "retry"
        if events > 1 && (entry = @viewed.delete(skill))
          entry[:stat][:used] += 1
          @last[skill] = @waiting[skill] = @retention[skill] = entry
        end
        next
      end
      viewed = @viewed[skill]
      if viewed && viewed[:item] == item && number > 1 && !correct.nil?
        observe(viewed[:stat], :visual, correct) if correct || !Ci::Harness.adaptive?(campaign)
        @viewed.delete(skill)
      end
      prior = @last[skill]
      if prior && prior[:item] == item && number > 1 && !correct.nil?
        observe(prior[:stat], :immediate, correct)
        @last.delete(skill)
      end
      # Only the most recent handled aid can be associated with a later
      # independent check. A demonstration is never a child success.
      # In a deliberate-error campaign the first answer is prescribed by
      # the reviewer. It says nothing about transfer or delayed retention.
      if campaign.nil? && number == 1 && !correct.nil?
        candidate = @waiting[skill]
        if candidate && candidate[:item] != item && %w[IND ASMT FREE PRAC].include?(kind)
          observe(candidate[:stat], :transfer, correct)
          @waiting.delete(skill)
        end
        delayed = @retention[skill]
        if delayed && delayed[:item] != item && kind == "RET" && at.to_date > delayed[:at].to_date
          observe(delayed[:stat], :retention, correct)
          @retention.delete(skill)
        end
      end
      next if outcome == "demonstrated" && Ci::Harness.adaptive?(campaign)
      next unless tool && events > 0
      stat = (@stats[skill] ||= {})[tool] ||= { title: title, seen: 0, used: 0,
        visual: [0, 0], immediate: [0, 0], transfer: [0, 0], retention: [0, 0] }
      stat[:seen] += 1
      @last.delete(skill)
      @waiting.delete(skill)
      @retention.delete(skill)
      @viewed.delete(skill)
      entry = { stat: stat, item: item, at: at }
      if events == 1
        @viewed[skill] = entry
        next
      end
      stat[:used] += 1
      @last[skill] = @waiting[skill] = @retention[skill] = entry
    end
  end

  def session_summary
    { essais: recent.size, erreurs: recent.count { |_, correct| correct == false },
      aides: recent.count { |_, correct| correct.nil? } }
  end

  def summary(skill, names)
    names.to_h do |name|
      local = stats.dig(skill, name)
      other = stats.filter_map { |code, tools| tools[name] if code != skill }
      [name, { acquis: local&.except(:title), autres_acquis: aggregate(other) }.compact]
    end.reject { |_, observations| observations.empty? }
  end

  def rank(options, skill, attempted)
    # Shrink sparse observations towards 1/2. Evidence of transfer and
    # delayed recall outweighs merely getting it right on a retry.
    evidence = summary(skill, options.pluck(:name))
    ordered = options.each_with_index.sort_by do |tool, index|
      name = tool[:name]
      samples = evidence.fetch(name, {})
      score = estimate(samples[:acquis]) + 0.3 * estimate(samples[:autres_acquis])
      [attempted.include?(name) ? 1 : 0, -score, index]
    end.map(&:first)
    fresh = ordered.reject { |o| attempted.include?(o[:name]) }
    pool = fresh.presence || ordered.reject { |o| o[:name] == attempted.last }.presence || ordered
    # Occasionally lead with the least used approach, even if a familiar
    # approach has worked on other skills.
    if pool.size > 1 && stats.values.sum { |tools| tools.values.sum { |s| s[:seen] } } % 5 == 4
      rare = pool.min_by { |o| stats.values.sum { |tools| tools.dig(o[:name], :seen).to_i } }
      pool = [rare] + (pool - [rare])
    end
    pool.first(3)
  end

  private

  def observe(stat, key, correct)
    stat[key][0] += 1 if correct
    stat[key][1] += 1
  end

  def aggregate(list)
    return if list.empty?
    %i[visual immediate transfer retention].to_h do |key|
      [key, [list.sum { |s| s[key][0] }, list.sum { |s| s[key][1] }]]
    end
  end

  def estimate(samples)
    return 0.0 unless samples
    { visual: 0.25, immediate: 1, transfer: 2, retention: 3 }.sum do |key, weight|
      won, total = samples[key]
      weight * ((won + 1.0) / (total + 2) - 0.5)
    end
  end
end
