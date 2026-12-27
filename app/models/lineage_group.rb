class LineageGroup < ApplicationRecord
  has_many :exercises
  validates :code, presence: true, uniqueness: true
  validates :role, inclusion: { in: %w[LEARNING REGIONAL_EVAL INTERNATIONAL_EVAL HOMEWORK_PHOTO] }
end
