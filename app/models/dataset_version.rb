class DatasetVersion < ApplicationRecord
  belongs_to :notion
  has_many :training_examples, dependent: :destroy
  has_many :training_runs, dependent: :nullify
  has_many :model_versions, dependent: :nullify
  has_many :exported_teacher_reviews, class_name: "TeacherReview", foreign_key: :exported_to_dataset_id, dependent: :nullify

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true

  def total_count
    train_count.to_i + val_count.to_i
  end

  def short_sha
    train_sha256.present? ? train_sha256[0, 12] : "—"
  end
end
