class ContactMessage < ApplicationRecord
  validates :status, inclusion: { in: %w[new read replied archived] }
  normalizes :name, :subject, :body, with: ->(value) { value.strip }
  normalizes :email, with: ->(value) { value.strip.downcase }

  validates :name, presence: true, length: { maximum: 120 }
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, length: { maximum: 254 }
  validates :subject, presence: true, length: { maximum: 160 }
  validates :body, presence: true, length: { maximum: 5000 }
end
