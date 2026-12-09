class MissionAssignment < ApplicationRecord
  STATUSES = %w[pending in_progress completed].freeze

  belongs_to :mission
  belongs_to :user
  belongs_to :assigned_by, class_name: "User", optional: true
  has_many :teacher_reviews, dependent: :destroy

  validates :user_id, uniqueness: { scope: :mission_id }
  validates :status, inclusion: { in: STATUSES }

  before_create :sync_total_count

  def progress_percent
    return 0 if total_items_count.to_i <= 0
    ((completed_items_count.to_f / total_items_count) * 100).round
  end

  def recalculate_progress!
    total = mission.item_count
    done = teacher_reviews.submitted.entered_by_reviewer.count
    new_status = if done == 0
                   started_at.present? ? "in_progress" : "pending"
                 elsif done >= total && total > 0
                   "completed"
                 else
                   "in_progress"
                 end
    update!(
      total_items_count: total,
      completed_items_count: done,
      status: new_status,
      started_at: started_at || (done > 0 ? Time.current : nil),
      completed_at: new_status == "completed" ? (completed_at || Time.current) : nil
    )
  end

  private

  def sync_total_count
    self.total_items_count = mission.item_count if total_items_count.to_i <= 0
  end
end
