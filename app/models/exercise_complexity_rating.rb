class ExerciseComplexityRating < ApplicationRecord
  belongs_to :exercise

  # Keep past assessments for audit, including editions with unchanged payloads.
  scope :current, -> {
    joins(:exercise).where(<<~SQL.squish)
      exercise_complexity_ratings.exercise_revision = exercises.revision
      AND exercise_complexity_ratings.exercise_version = exercises.version_number
      AND exercise_complexity_ratings.catalogue_revision = exercises.provenance->>'revision'
    SQL
  }

  def readonly?
    persisted? || super
  end
end
