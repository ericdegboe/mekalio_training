# Keep the original five free trials. Only the local pilot can offer extra
# exercises for scenarios missing from those five completed runs.
class Ci::PilotReplay < Ci::DialogueReplay
  CAMPAIGN = "memoire-ci-v1"
  MODE = 4
  # The fifth item repeats an earlier scene to verify the corrections on the same material.
  ITEMS = {
    "maths" => %w[M15.1-PRAC-1 M15.1-PRAC-2 M15.2-PRAC-1 M16.1-PRAC-1 M15.1-PRAC-1],
    "lecture" => %w[L01.1-PRAC-1 L01.1-PRAC-2 L12.3-PRAC-1 L12.2-PRAC-1 L12.2-PRAC-1],
    "pensee" => %w[PC01.1-PRAC-1 PC01.1-PRAC-2 PC01.2-PRAC-1 PC03.2-PRAC-1 PC01.2-PRAC-1]
  }.freeze

  EXTRA = {
    "maths" => %w[M15.2-PRAC-2 M16.1-ASMT-1 M15.3-PRAC-2 M16.1-IND-1],
    "lecture" => %w[L12.3-PRAC-2 L01.1-IND-1 L12.2-PRAC-2 L12.3-IND-1],
    "pensee" => %w[PC01.1-IND-1 PC01.2-IND-1 PC03.2-IND-1 PC01.2-ASMT-1]
  }.freeze

  def profile_slot
    count = ITEMS.fetch(subject).size
    completed = child.attempts.where(subject: subject, campaign: CAMPAIGN).where.not(outcome: "retry")
      .order(:id).limit(count).pluck(Arel.sql("activity->>'errors'"))
    return [] unless completed.size == count
    (1..4).to_a - completed.map(&:to_i)
  end

  def self.plan(subject, missing)
    index = {}
    Ci::Catalog.units(subject).each do |unit|
      unit[:skills].each do |skill|
        skill[:items].each { |item| index[item[:code]] = { unit: unit, skill: skill, item: item } }
      end
    end
    base = ITEMS.fetch(subject).map { |code| index.fetch(code) }
    extra = Array(missing).each_with_index.map do |errors, position|
      index.fetch(EXTRA.fetch(subject).fetch(position)).merge(target_errors: errors)
    end
    base + extra
  end
end
