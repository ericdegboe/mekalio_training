class User < ApplicationRecord
  has_secure_password
  has_many :import_batches, foreign_key: :imported_by_id
  normalizes :email, with: ->(value) { value.strip.downcase }
  validates :email, uniqueness: { case_sensitive: false }, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :name, presence: true
  validates :role, inclusion: { in: %w[admin reviewer] }
  scope :available_for_login, -> { where(active: true) }

  def admin? = role == "admin"
  def viewer? = role == "reviewer"
  def can_access_admin_space? = active? && (admin? || viewer?)
  def can_write_admin? = active? && admin?
  def initials = name.split.first(2).map(&:first).join.upcase
  def role_label = admin? ? "Administrateur" : "Relecteur"
end
