class BetaSignup < ApplicationRecord
  MODELS = { "meka-1" => "MEKA Primary 1" }.freeze
  PROFILES = [ "Parent", "Éducateur", "Étudiant" ].freeze

  normalizes :first_name, :interests, with: ->(value) { value.strip }
  normalizes :email, with: ->(value) { value.strip.downcase }
  normalizes :phone, with: ->(value) { value.gsub(/[\s().-]/, "").sub(/\A00/, "+") }
  normalizes :profiles, with: ->(values) { values.compact_blank.uniq }

  validates :model_key, inclusion: { in: MODELS.keys }, on: :create
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, length: { maximum: 254 }
  validates :first_name, presence: true, length: { maximum: 60 }, on: :create
  validates :country, inclusion: { in: TeachingCatalog::COUNTRIES.keys }, on: :create
  validates :phone, format: { with: /\A\+[1-9]\d{7,14}\z/ }, on: :create
  validates :interests, length: { maximum: 500 }
  validate on: :create do
    errors.add(:profiles, :invalid) if profiles.empty? || (profiles - PROFILES).any?
  end

  def model_label
    MODELS.fetch(model_key, model_key)
  end
end
