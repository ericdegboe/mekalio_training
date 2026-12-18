# Keep the original lead-in for each child, so that memory is formed
# by actual interactions. Stop after the last affected card and its transfer.
class Ci::TargetedReplay < Ci::PilotV2
  MODE = 6
  CAMPAIGN = "memoire-ci-v2-cible34"
  LENGTHS = { "maths" => [5, 5, 2, 5, 3], "lecture" => [3, 5, 5, 1, 5],
    "pensee" => [5, 3, 5, 0, 5] }.freeze

  def self.plan(subject, slot)
    super.take(LENGTHS.fetch(subject).fetch(slot))
  end

  def self.subjects_for(child)
    return [] unless enabled?(child)
    slot = child.family.children.order(:id).limit(5).ids.index(child.id)
    slot ? LENGTHS.select { |_, lengths| lengths[slot].positive? }.keys : []
  end
end
