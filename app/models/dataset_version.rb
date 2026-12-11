class DatasetVersion < ApplicationRecord
  belongs_to :notion
  has_many :training_examples, dependent: :destroy
  has_many :training_runs, dependent: :nullify
  has_many :model_versions, dependent: :nullify
  has_many :exported_teacher_reviews, class_name: "TeacherReview", foreign_key: :exported_to_dataset_id, dependent: :nullify

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true

  # Global datasets can share frozen examples across units without copying their rows.
  def examples_for_display
    membership = metadata["member_example_keys"]
    return training_examples unless membership.is_a?(Hash)

    keys = membership.fetch("train") + membership.fetch("val")
    TrainingExample.joins(:dataset_version).where(<<~SQL, keys.to_json)
      (dataset_versions.code, training_examples.code) IN (
        SELECT entry->>0, entry->>1 FROM jsonb_array_elements(?::jsonb) AS entry
      )
    SQL
  end

  def total_count
    train_count.to_i + val_count.to_i
  end

  def short_sha
    train_sha256.present? ? train_sha256[0, 12] : "—"
  end
end
