class ErrorFamily < ApplicationRecord
  belongs_to :curriculum_unit
  validates :code, uniqueness: { scope: :curriculum_unit_id }
  validates :strategy, presence: true, if: -> { action == "coach" }
  validates :strategy, absence: true, if: -> { action == "quarantine_source" }
  validates :evidence_sha256, presence: true, if: -> { %w[documented source_error].include?(origin) }
end
