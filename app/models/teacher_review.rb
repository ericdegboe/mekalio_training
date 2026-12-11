class TeacherReview < ApplicationRecord
  UNIT_ALIGNMENT_LABELS = { "aligned" => "Les trois documents sont cohérents",
    "needs_revision" => "Une correction est nécessaire" }.freeze
  REVIEW_TYPES = %w[unit_review exercise_review spontaneous_help blind_duel].freeze

  belongs_to :mission
  belongs_to :mission_assignment
  belongs_to :user
  belongs_to :exercise, optional: true
  belongs_to :training_example, optional: true
  belongs_to :blind_duel_item, optional: true
  belongs_to :exported_to_dataset, class_name: "DatasetVersion", optional: true

  validates :review_type, inclusion: { in: REVIEW_TYPES }
  validates :item_key, presence: true, uniqueness: { scope: :mission_assignment_id }

  validates :origin, inclusion: { in: %w[teacher demo staff unverified] }
  before_validation(on: :create) { self.origin = user.review_origin if user && origin == "teacher" }

  scope :authentic, -> { where(origin: "teacher") }

  scope :entered_by_reviewer, -> { where.not(origin: "demo", reviewed_content: nil) }
  scope :submitted, -> { where(status: "submitted") }

  def submitted?
    status == "submitted"
  end

  def spontaneous_locked?
    payload.is_a?(Hash) && payload["spontaneous_locked_at"].present?
  end
end
