class CurriculumUnit < ApplicationRecord
  belongs_to :curriculum_tree
  belongs_to :grade_level
  has_many :lessons
  has_many :error_families
  has_many :exercises
  has_many :unit_relations, foreign_key: :source_unit_id
  validates :code, uniqueness: { scope: :curriculum_tree_id }
  validate do
    prefix = { "MATH" => "M", "READ" => "R", "CT" => "CT" }[subject]
    errors.add(:code, :invalid) unless subject == curriculum_tree&.subject && code.to_s.start_with?("#{prefix}-#{grade_level&.code}-")
  end

  def strict_hold?
    observation = channel_policy["human_observation"]
    observation.is_a?(Hash) && observation["if_unchecked"] == "hold"
  end
end
