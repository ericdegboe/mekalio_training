class UnitRelation < ApplicationRecord
  belongs_to :curriculum_tree
  belongs_to :source_unit, class_name: "CurriculumUnit"
  belongs_to :target_unit, class_name: "CurriculumUnit"
  validates :reason, presence: true, if: -> { relation_type == "prerequisite" }
  validates :relation_type, inclusion: { in: %w[prerequisite recommended related] }
  validate do
    errors.add(:curriculum_tree, :invalid) unless [source_unit, target_unit].all? { |u| u&.curriculum_tree_id == curriculum_tree_id }
  end
end
