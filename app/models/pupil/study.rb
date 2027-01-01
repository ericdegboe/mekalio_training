module Pupil
  class Study < ApplicationRecord
    belongs_to :profile, inverse_of: :studies
    belongs_to :curriculum_unit
    belongs_to :exercise
    has_many :turns, inverse_of: :study, dependent: :delete_all

    def last_submission
      return if resolved_variant && phase == "exercise" && errors_count.zero?

      turn = turns.order(turn_index: :desc).first
      turn if turn&.submitted_answer && turn.exercise_id == exercise_id
    end

    before_validation :rotate_turn, on: :create
    validates :phase, inclusion: { in: %w[exercise proof demonstration summary mastered review] }

    # A binary question is still open while the pupil looks for evidence.
    def answering? = phase == "exercise" || phase == "proof"

    def rotate_turn
      self.turn_token = SecureRandom.urlsafe_base64(24)
    end

    def presented_exercise
      return exercise unless resolved_variant

      exercise.dup.tap { |copy| copy.assign_attributes(resolved_variant) }
    end

    def consume!(token)
      raise MekaV2::Pupil::StudyFlow::Stale unless token.is_a?(String) && ActiveSupport::SecurityUtils.secure_compare(turn_token, token)
      rotate_turn
    end
  end
end
