class BetaSignup < ApplicationRecord
  PROFILES = [ "Parent", "Éducateur", "Étudiant" ].freeze

  normalizes :first_name, with: ->(value) { value.strip }
  normalizes :email, with: ->(value) { value.strip.downcase }
  normalizes :phone, with: ->(value) { value.gsub(/[\s().-]/, "").sub(/\A00/, "+") }
  normalizes :profiles, with: ->(values) { values.compact_blank.uniq }

  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, length: { maximum: 254 }
  validates :first_name, presence: true, length: { maximum: 60 }, on: :create
  validates :country, inclusion: { in: TeachingCatalog::COUNTRIES.keys }, on: :create
  validates :phone, format: { with: /\A\+[1-9]\d{7,14}\z/ }, on: :create
  validate on: :create do
    errors.add(:profiles, :invalid) if profiles.empty? || (profiles - PROFILES).any?
  end

  validates :status, inclusion: { in: %w[waitlisted invited active unsubscribed] }
end
