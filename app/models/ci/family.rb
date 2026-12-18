class Ci::Family < ApplicationRecord
  has_secure_password
  has_many :children, class_name: "Ci::Child", inverse_of: :family, dependent: :destroy
  has_many :attempts, through: :children
  normalizes :email, with: ->(s) { s.strip.downcase }
  validates :email, presence: true, length: { maximum: 254 }, uniqueness: { case_sensitive: false },
    format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 10 }, allow_nil: true
  validates :consented_at, presence: true
end
