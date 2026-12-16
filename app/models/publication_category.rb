class PublicationCategory < ApplicationRecord
  has_many :publications, foreign_key: :category_id, dependent: :restrict_with_error
  validate :distinct_filter

  normalizes :name, with: ->(name) { name.squish }
  validates :name, presence: true, uniqueness: { case_sensitive: false }, length: { maximum: 50 }
  private

  def distinct_filter
    return if name.blank? || !will_save_change_to_name?

    if name.parameterize.blank? || self.class.where.not(id: id).pluck(:name).any? { |other| other.parameterize == name.parameterize }
      errors.add(:name, :invalid)
    end
  end
end
