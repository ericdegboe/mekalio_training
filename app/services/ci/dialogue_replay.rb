# Independent of the child's curriculum state. The queue is reconstructed from
# the immutable attempts, including any completed runs that missed their target.
class Ci::DialogueReplay < Ci::Path
  CAMPAIGN = "dialogue-ci-v2"
  MODE = 2
  PROFILES = 10
  TEAM = PROFILES / 2

  def self.enabled?(child)
    Ci::Replay.enabled?(child)
  end

  # Alternate adjacent pairs between the two teams of five. Within each team
  # the first four take targets 1..4, then the starting player moves one seat.
  def self.plan(subject, slot)
    raise Ci::Answer::Invalid unless (0...PROFILES).cover?(slot)
    team, seat = slot.divmod(TEAM)
    entries = []
    index = 0
    Ci::Catalog.units(subject).each do |unit|
      unit.fetch(:skills).each do |skill|
        skill.fetch(:items).each do |item|
          round, side = (index / 2).divmod(2)
          index += 1
          next unless team == side
          target = (seat - round) % TEAM + 1
          next if target > 4
          entries << { unit: unit, skill: skill, item: item, target_errors: target }
        end
      end
    end
    entries
  end

  def initialize(child, subject)
    raise ActiveRecord::RecordNotFound unless self.class.enabled?(child)
    super
    raise Ci::Answer::Invalid unless first_open == units.size
    @queue = self.class.plan(subject, profile_slot)
    @position = @errors = 0
    @number = 1
    log = child.attempts.where(subject: subject, campaign: self.class::CAMPAIGN).order(:id)
    log.pluck(:id, :item_code, :number, :correct, :outcome).each do |id, code, number, correct, outcome|
      entry = @queue[@position]
      raise Ci::Answer::Invalid unless entry && entry[:item][:code] == code && @number == number
      @previous_id = id
      @errors += 1 if correct == false
      if outcome == "retry"
        @number += 1
      else
        @queue << entry if entry[:target_errors] && @errors != entry[:target_errors]
        if is_a?(Ci::PilotV2) && outcome == "demonstrated" && !@queue[@position + 1]&.dig(:transfer)
          variant = entry[:skill][:items].find { |i| i[:code] != code }
          @queue.insert(@position + 1, entry.merge(item: variant, target_errors: nil, transfer: true)) if variant
        end
        @position += 1
        @number = 1
        @errors = 0
      end
    end
  end

  def profile_slot
    ids = child.family.children.order(:id).limit(PROFILES).ids
    raise Ci::Answer::Invalid unless ids.size == PROFILES
    ids.index(child.id)
  end

  def current
    entry = @queue[@position]
    return unless entry
    key = [self.class::CAMPAIGN, child.id, subject, entry[:item][:code], @number, @previous_id]
    entry.merge(role: "FREE", turn: Digest::SHA256.hexdigest(key.join("/")),
      number: @number, errors: @errors, campaign: self.class::CAMPAIGN)
  end

  # The objective never influences a verdict or forces a particular answer.
  def advance!(task, correct)
    return "retry" if correct.nil? || (!correct && task[:errors] < 3)
    return "demonstrated" unless correct
    task[:number] > 1 ? "assisted" : "correct"
  end

  def payload
    entry = @queue[@position]
    return { finished: true, replay: self.class::MODE } unless entry
    target = entry[:target_errors]
    label = if target
      "#{entry[:item][:code]} · objectif #{target} erreur#{'s' if target > 1}"
    else
      "Mémoire · #{entry[:item][:code]}"
    end
    super.merge(replay: self.class::MODE, target_errors: target, answer_number: @errors + 1, label: label, index: @position + 1, total: @queue.length)
  end

  def review!(_code)
    raise Ci::Answer::Invalid
  end
end
