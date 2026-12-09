class Chapter < ApplicationRecord
  belongs_to :grade_level
  belongs_to :subject
  has_many :notions, -> { order(:position, :id) }, dependent: :destroy

  validates :code, presence: true, uniqueness: { scope: %i[grade_level_id subject_id] }
  validates :name, presence: true

  scope :ordered, -> { order(:position, :id) }
end
