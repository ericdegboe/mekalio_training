class ExerciseVersion < ApplicationRecord
  belongs_to :exercise
  belongs_to :created_by, class_name: "User", optional: true

  validates :version_number, presence: true, uniqueness: { scope: :exercise_id }
  validates :prompt_text, presence: true
end
