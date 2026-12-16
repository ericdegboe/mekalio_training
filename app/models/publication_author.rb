class PublicationAuthor < ApplicationRecord
  has_and_belongs_to_many :publications
  normalizes :name, with: ->(name) { name.squish }
  validates :name, presence: true, uniqueness: { case_sensitive: false }, length: { maximum: 100 }
end
