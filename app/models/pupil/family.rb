module Pupil
  class Family < ApplicationRecord
    has_secure_password
    has_many :profiles, inverse_of: :family, dependent: :destroy

    normalizes :email, with: ->(email) { email.strip.downcase }
    validates :email, presence: true, uniqueness: true, format: URI::MailTo::EMAIL_REGEXP, length: { maximum: 254 }
    validates :password, length: { minimum: 10 }, allow_nil: true
    validates :consented_at, presence: true
  end
end
