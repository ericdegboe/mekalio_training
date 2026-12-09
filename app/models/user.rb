class User < ApplicationRecord
  ROLES = %w[admin teacher viewer].freeze

  has_secure_password

  belongs_to :invited_by, class_name: "User", optional: true
  has_many :api_tokens, dependent: :destroy
  has_many :mission_assignments, dependent: :destroy
  has_many :assigned_missions, through: :mission_assignments, source: :mission
  has_many :teacher_reviews, dependent: :destroy
  has_many :import_batches, dependent: :nullify

  validates :email, presence: true, uniqueness: { case_sensitive: false }, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :name, presence: true
  validates :code, presence: true, uniqueness: true
  validates :role, presence: true, inclusion: { in: ROLES }

  before_validation :normalize_fields

  scope :admins, -> { where(role: "admin") }
  scope :teachers, -> { where(role: "teacher") }
  scope :viewers, -> { where(role: "viewer") }
  scope :active, -> { where(active: true) }

  scope :available_for_login, -> { Rails.env.local? ? active : active.where(demo_account: false) }

  def review_origin
    return "demo" if demo_account?
    teacher? ? "teacher" : "staff"
  end

  def admin?
    role == "admin"
  end

  def teacher?
    role == "teacher"
  end

  def viewer?
    role == "viewer"
  end

  def can_access_admin_space?
    admin? || viewer?
  end

  def can_write_admin?
    admin?
  end

  def can_access_expert_space?
    teacher? || admin?
  end

  def invitation_pending?
    invitation_token.present? && invitation_accepted_at.nil?
  end

  def initials
    parts = name.to_s.strip.split(/\s+/)
    return code.to_s.first(2).upcase if parts.empty?
    parts.first(2).map { |p| p[0] }.join.upcase
  end

  def role_label
    case role
    when "admin" then "Admin · Propriétaire"
    when "teacher" then "Enseignant"
    when "viewer" then "Observateur (lecture seule)"
    else role
    end
  end

  def generate_invitation!
    self.invitation_token = SecureRandom.urlsafe_base64(24)
    self.invitation_sent_at = Time.current
    self.invitation_accepted_at = nil
    save!
  end

  private

  def normalize_fields
    self.email = email.to_s.strip.downcase
    if code.blank?
      prefix = case role
               when "admin" then "ADM"
               when "viewer" then "OBS"
               else "ENS"
               end
      self.code = "#{prefix}-#{format('%02d', (User.where(role: role).count + 1))}-#{SecureRandom.hex(2).upcase}"
    end
  end
end
