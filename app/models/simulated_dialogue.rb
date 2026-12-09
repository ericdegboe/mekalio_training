class SimulatedDialogue < ApplicationRecord
  belongs_to :notion
  belongs_to :exercise, optional: true
  has_many :training_examples, dependent: :nullify

  validates :code, presence: true, uniqueness: true

  scope :accepted, -> { where(final_status: "ACCEPTE") }
  scope :ready_for_sft, -> { where(ready_for_sft: true) }

  def coach_turns_count
    Array(turns).count { |t| t["role"].to_s == "professeur" || t["role"].to_s == "coach" }
  end

  def child_turns_count
    Array(turns).count { |t| t["role"].to_s == "enfant" }
  end
end
