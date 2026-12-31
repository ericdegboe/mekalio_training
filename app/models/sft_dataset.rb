class SftDataset < ApplicationRecord
  has_many :items, class_name: "SftDatasetItem", foreign_key: :dataset_id, inverse_of: :dataset
  has_many :runs, class_name: "ResearchRun", foreign_key: :dataset_id, inverse_of: :dataset
  validates :code, format: { with: /\A[A-Za-z0-9][A-Za-z0-9_.-]*\z/ }, uniqueness: true
  validates :name, :manifest_path, presence: true
  validates :manifest_sha256, format: { with: /\A[a-f0-9]{64}\z/ }
  validates :status, inclusion: { in: %w[draft frozen] }

  def readonly? = persisted? && status_in_database == "frozen"

  def authorized_for_training?
    return false unless status == "frozen" && items.exists?
    policy = MekaV2::TrainingPolicy
    release = policy.release!
    return false unless source_manifest.dig("sources", "meka_admin/config/meka/sft_release.json") == policy::MANIFEST_SHA256
    items.includes(conversation: [:run, { exercise: :curriculum_unit }]).all? do |item|
      source = item.conversation
      exercise = source.exercise
      source.current_revision? && exercise.training_allowed? && policy.authorized?(exercise) &&
        source.run.config["projection_sha256"] == release.dig("check", "projection_sha256")
    end
  rescue MekaV2::ReviewEvidence::Invalid, Errno::ENOENT
    false
  end

  def seal!(manifest_sha256: self.manifest_sha256)
    with_lock do
      raise ArgumentError, "Lot vide" if items.empty?
      summary = Research::Coverage.compute(items.includes(:conversation))
      update!(coverage_summary: summary, status: "frozen", frozen_at: Time.current, manifest_sha256: manifest_sha256)
    end
  end
end
