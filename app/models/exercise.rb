class Exercise < ApplicationRecord
  STUDENT_SPLITS = %w[train bilan].freeze
  AI_BENCHMARK_SPLITS = %w[diag_24 holdout_res3 holdout_duel2].freeze

  belongs_to :notion
  has_many :exercise_versions, -> { order(:version_number) }, dependent: :destroy
  has_many :simulated_dialogues, dependent: :nullify
  has_many :training_examples, dependent: :nullify
  has_many :model_predictions, dependent: :nullify
  has_many :blind_duel_items, dependent: :nullify
  has_many :teacher_reviews, dependent: :nullify

  validates :code, presence: true, uniqueness: { scope: :notion_id }
  validates :title, presence: true
  validates :prompt_text, presence: true

  validate :valid_review_captures

  scope :by_split, ->(split) { split.present? ? where(split: split) : all }
  scope :validated, -> { where(validation_status: "validated") }
  scope :student_program, -> { where(split: STUDENT_SPLITS) }
  scope :ai_benchmarks, -> { where(split: AI_BENCHMARK_SPLITS) }

  def final_version
    exercise_versions.find_by(version_number: current_version_number) || exercise_versions.where(is_final: true).last || exercise_versions.last
  end

  def student_program?
    STUDENT_SPLITS.include?(split)
  end

  def ai_benchmark?
    AI_BENCHMARK_SPLITS.include?(split)
  end

  def category_label
    student_program? ? "Programme élève" : "Examen IA réservé"
  end

  def split_label
    case split
    when "train" then "Entraînement"
    when "val" then "Validation"
    when "bilan" then "Bilan fin niveau"
    when "holdout_res3" then "Examen IA · Scènes neuves (RES3)"
    when "holdout_duel2" then "Examen IA · Paires contrastées (DUEL2)"
    when "diag_24" then "Diagnostic IA (24 cas)"
    else split
    end
  end

  private

  def valid_review_captures
    return errors.add(:metadata, "doit être un objet") unless metadata.is_a?(Hash)
    gestures = metadata.fetch("captures_gestes", {})
    return errors.add(:metadata, "captures_gestes doit associer un code de cas à chaque capture") unless gestures.is_a?(Hash)
    captures = gestures.values
    captures << metadata["capture_scene"] if metadata.key?("capture_scene")
    errors.add(:metadata, "capture de scène ou de geste invalide (PNG ou JPEG en base64 attendu)") unless captures.all? { |uri| ReviewCapture.valid?(uri) }
  end
end
