class CurriculumTree < ApplicationRecord
  has_many :curriculum_units
  has_many :unit_relations
  validates :subject, inclusion: { in: %w[MATH READ CT] }
  validates :tree_sha256, uniqueness: true
  validates :status, inclusion: { in: %w[draft active archived] }
end
