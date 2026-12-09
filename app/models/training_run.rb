class TrainingRun < ApplicationRecord
  belongs_to :notion
  belongs_to :dataset_version, optional: true
  has_many :model_versions, dependent: :nullify

  validates :code, presence: true, uniqueness: true
  validates :title, presence: true
  validates :base_model, presence: true

  scope :chronological, -> { order(started_at: :desc, id: :desc) }

  def duration_human
    return "—" if duration_seconds.blank? || duration_seconds <= 0
    mins = duration_seconds / 60
    secs = duration_seconds % 60
    mins > 0 ? "#{mins}m #{format('%02d', secs)}s" : "#{secs}s"
  end

  def short_sha
    adapter_sha256.present? ? adapter_sha256[0, 12] : "—"
  end
end
