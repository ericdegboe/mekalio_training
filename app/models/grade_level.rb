class GradeLevel < ApplicationRecord
  has_many :curriculum_units
  has_many :variable_banks
  validates :code, :position, presence: true, uniqueness: true
  validates :name, :cycle, :age_min, :age_max, presence: true
end
