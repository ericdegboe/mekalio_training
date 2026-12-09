require "digest"

class ApiToken < ApplicationRecord
  belongs_to :user

  validates :name, presence: true
  validates :token_digest, presence: true, uniqueness: true
  validates :token_prefix, presence: true

  scope :active, -> { where(active: true) }

  def self.issue_for!(user:, name: "Sync CLI local")
    raw = "meka_#{SecureRandom.hex(24)}"
    digest = Digest::SHA256.hexdigest(raw)
    record = create!(
      user: user,
      name: name,
      token_digest: digest,
      token_prefix: raw[0, 12],
      active: true
    )
    [ record, raw ]
  end

  def self.authenticate(raw_token)
    return nil if raw_token.blank?
    digest = Digest::SHA256.hexdigest(raw_token.to_s.strip)
    token = active.joins(:user).merge(User.available_for_login.admins).find_by(token_digest: digest)
    return nil unless token
    token.update_column(:last_used_at, Time.current)
    token
  end
end
