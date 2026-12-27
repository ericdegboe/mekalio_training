class JobPosition < ApplicationRecord
  has_many :job_applications
  validates :slug, presence: true, uniqueness: true
  validates :title, :summary, :region, :language, :work_schedule, presence: true
  validates :status, inclusion: { in: %w[draft open closed] }
  scope :advertised, -> { where(status: "open").where("published_at IS NULL OR published_at <= ?", Time.current) }
  def open? = status == "open" && (!published_at || published_at <= Time.current)
end
