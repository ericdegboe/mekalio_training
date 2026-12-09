class TrainingExample < ApplicationRecord
  belongs_to :dataset_version
  belongs_to :simulated_dialogue, optional: true
  belongs_to :exercise, optional: true
  belongs_to :parent_example, class_name: "TrainingExample", optional: true
  has_many :derived_examples, class_name: "TrainingExample", foreign_key: :parent_example_id, dependent: :nullify
  has_many :teacher_reviews, dependent: :nullify

  validates :code, presence: true, uniqueness: { scope: :dataset_version_id }

  scope :train_split, -> { where(split: "train") }
  scope :val_split, -> { where(split: "val") }

  def provenance_label
    case provenance
    when "simulated_flash_pro" then "Simulation Flash + V4 Pro"
    when "targeted_v2" then "Ciblé V2 (V4 Pro)"
    when "targeted_v3" then "Ciblé V3 (V4 Pro)"
    when "targeted_v4" then "Ciblé V4 (anti-faux toucher)"
    when "targeted_v5_synthetic" then "Synthétique V5 (rejeté)"
    when "teacher_correction" then "Correction enseignant"
    else provenance
    end
  end
end
