class GradeLevel < ApplicationRecord
  has_many :chapters, -> { order(:position, :id) }, dependent: :destroy
  has_many :notions, through: :chapters

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true

  scope :ordered, -> { order(:position, :id) }
end
