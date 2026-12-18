class Ci::Child < ApplicationRecord
  belongs_to :family, class_name: "Ci::Family", inverse_of: :children
  has_many :attempts, class_name: "Ci::Attempt", inverse_of: :child, dependent: :destroy
  normalizes :nickname, with: ->(s) { s.strip.squish }
  validates :nickname, presence: true, length: { maximum: 24 }, uniqueness: { scope: :family_id, case_sensitive: false }
  validates :avatar, inclusion: { in: 0..5 }
end
