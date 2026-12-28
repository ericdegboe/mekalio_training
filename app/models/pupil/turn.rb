module Pupil
  class Turn < ApplicationRecord
    belongs_to :study, inverse_of: :turns
    belongs_to :exercise

    validates :mode_attendu, inclusion: { in: %w[GUIDER DEMONTRER TRANSMETTRE] }
    validates :verdict_deterministe, inclusion: { in: %w[JUSTE PARTIEL FAUX A_PRECISER] }, allow_nil: true
  end
end
