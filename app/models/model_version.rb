class ModelVersion < ApplicationRecord
  STATUSES = %w[champion in_review rejected archived baseline].freeze

  belongs_to :notion
  belongs_to :training_run, optional: true
  belongs_to :dataset_version, optional: true
  belongs_to :decision_by, class_name: "User", optional: true
  has_many :model_predictions, dependent: :destroy

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true
  validates :status, inclusion: { in: STATUSES }

  scope :leaderboard, -> { order(Arel.sql("COALESCE(strict_pass_rate, -1) DESC, COALESCE(elo_like_score, 0) DESC, id ASC")) }

  def status_label
    case status
    when "champion" then "Champion V1"
    when "in_review" then "Plan B · En revue"
    when "rejected" then "Rejeté"
    when "baseline" then "Base (sans LoRA)"
    else "Archivé"
    end
  end

  def promote_to_champion!(by_user:, rationale:)
    notion.with_lock do
      now = Time.current
      ModelVersion.where(notion_id: notion_id, status: "champion").where.not(id: id).update_all(
        status: "archived", decision_by_id: by_user.id, decision_made_at: now, updated_at: now,
        decision_rationale: "Remplacé par #{code} comme champion."
      )
      update!(
        status: "champion",
        decision_by: by_user,
        decision_rationale: rationale.presence || decision_rationale,
        decision_made_at: now
      )
    end
  end
end
