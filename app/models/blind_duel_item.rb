class BlindDuelItem < ApplicationRecord
  SAFE_CANDIDATE_KEYS = %w[outil parametres_outil est_demonstration capture_effet effet_reel_app executable_auto message_enfant action_attendue prochaine_etape].freeze

  belongs_to :blind_duel
  belongs_to :exercise, optional: true
  has_many :teacher_reviews, dependent: :nullify

  validates :case_code, presence: true, uniqueness: { scope: :blind_duel_id }

  validate do
    next unless candidate_payloads.is_a?(Hash)
    candidate_payloads.each_value do |candidate|
      next unless candidate.is_a?(Hash) && candidate.key?("capture_effet")
      errors.add(:candidate_payloads, "capture d’effet invalide (PNG ou JPEG en base64 attendu)") unless ReviewCapture.valid?(candidate["capture_effet"])
    end
  end

  # Strict blind guarantee for teachers: NEVER expose sealed_mapping, constat_geste, or obstacle.
  def public_candidates_for_teacher
    raw = candidate_payloads.is_a?(Hash) ? candidate_payloads : {}
    raw.sort_by { |letter, _| letter.to_s }.to_h do |letter, data|
      safe = data.is_a?(Hash) ? data.slice(*SAFE_CANDIDATE_KEYS) : {}
      [ letter.to_s, safe ]
    end
  end

  def teacher_pair?
    candidate_payloads.is_a?(Hash) && candidate_payloads.keys.sort == %w[A B] &&
      candidate_payloads.values.all? { |response| response.is_a?(Hash) && response.present? }
  end

  def revealed_model_for(letter)
    model_id = sealed_mapping.is_a?(Hash) ? sealed_mapping[letter.to_s] : nil
    return nil if model_id.blank?
    ModelVersion.find_by(id: model_id) || ModelVersion.find_by(code: model_id.to_s)
  end
end
