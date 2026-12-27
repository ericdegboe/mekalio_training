class Lesson < ApplicationRecord
  belongs_to :curriculum_unit
  has_many :exercises
  validates :code, :classroom_method, presence: true
  validates :version_number, uniqueness: { scope: :curriculum_unit_id }
end
