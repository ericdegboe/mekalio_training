# Read-only catalogue replay for the local demonstration family. Assessment
# copies are treated as guided practice, never as evidence of mastery.
class Ci::Replay < Ci::Path
  CAMPAIGN = "ateliers-ci-v1"

  def self.enabled?(child)
    !Rails.env.production? && child.family.demonstration?
  end

  def initialize(child, subject)
    raise ActiveRecord::RecordNotFound unless self.class.enabled?(child)
    super
    raise Ci::Answer::Invalid unless first_open == units.length
    # Stable groups of adjacent forms to observe a change of representation
    # and the return to a related exercise on the same profile.
    ids = child.family.children.order(:id).limit(10).ids
    slot = ids.index(child.id)
    raise Ci::Answer::Invalid unless slot
    all = units.flat_map do |unit|
      unit[:skills].flat_map do |skill|
        skill[:items].map { |item| [unit, skill, item] }
      end
    end
    @queue = all.each_with_index.filter_map { |entry, i| entry if (i / 2) % ids.length == slot }
    @log = child.attempts.where(subject: subject, campaign: CAMPAIGN)
    @position = @log.where.not(outcome: "retry").distinct.count(:item_code)
    @previous = @log.order(id: :desc).first
  end

  def current
    unit, skill, item = @queue[@position]
    return unless item
    last = @previous if @previous&.item_code == item[:code] && @previous.outcome == "retry"
    n = last ? last.number + 1 : 1
    turn = Digest::SHA256.hexdigest([CAMPAIGN, child.id, subject, item[:code], n, @previous&.id].join("/"))
    { unit: unit, skill: skill, item: item, role: "FREE", turn: turn, number: n,
      campaign: CAMPAIGN, errors: last ? last.activity.fetch("errors", last.number) : 0 }
  end

  def advance!(t, correct)
    return "retry" if correct.nil? || (!correct && t[:errors] < 3)
    return "demonstrated" unless correct
    t[:number] > 1 ? "assisted" : "correct"
  end

  def payload
    return { finished: true } unless current
    super.merge(replay: true, index: @position + 1, total: @queue.length, label: "Relecture · #{@queue[@position][2][:code]}")
  end
end
