class SftConversation < ApplicationRecord
  belongs_to :run, class_name: "ResearchRun", inverse_of: :conversations
  belongs_to :exercise, optional: true
  has_many :items, class_name: "SftDatasetItem", foreign_key: :conversation_id, inverse_of: :conversation

  validates :code, :exercise_code, :grade, :subject, presence: true
  validates :content_sha256, :exercise_revision, format: { with: /\A[a-f0-9]{64}\z/ }
  validates :private_teacher_context_sha256, format: { with: /\A[a-f0-9]{64}\z/ }, allow_nil: true
  validates :status, inclusion: { in: %w[admitted rejected] }
  validates :mode, inclusion: { in: %w[chat app app_memory] }
  validate do
    errors.add(:run, "doit être une distillation") unless run&.kind == "distillation"
    errors.add(:messages, "sont manquants") if status == "admitted" && messages.blank?
    errors.add(:exercise, "ne correspond pas au code") if exercise && exercise.code != exercise_code
  end

  def current_revision? = exercise.present? && exercise.revision == exercise_revision
  def readonly? = persisted?
end
