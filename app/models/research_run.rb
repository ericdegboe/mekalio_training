class ResearchRun < ApplicationRecord
  belongs_to :hypothesis, class_name: "ResearchHypothesis", inverse_of: :runs
  belongs_to :dataset, class_name: "SftDataset", optional: true
  belongs_to :source_model_run, class_name: "ResearchRun", optional: true
  belongs_to :konibench_run, class_name: "Konibench::Run", optional: true
  has_many :conversations, class_name: "SftConversation", foreign_key: :run_id, inverse_of: :run

  validates :code, format: { with: /\A[A-Za-z0-9][A-Za-z0-9_.-]*\z/ }, uniqueness: true
  validates :title, :manifest_path, presence: true
  validates :kind, inclusion: { in: %w[distillation training diagnostic evaluation] }
  validates :status, inclusion: { in: %w[running completed failed interrupted] }
  validates :manifest_sha256, format: { with: /\A[a-f0-9]{64}\z/ }
  validates :adapter_sha256, format: { with: /\A[a-f0-9]{64}\z/ }, allow_nil: true
  validates :cost_micro_usd, :colab_units, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validate do
    if kind == "training"
      errors.add(:dataset, "doit être figé") unless dataset&.status == "frozen"
      errors.add(:adapter_sha256, "est requis") if status == "completed" && adapter_sha256.blank?
    end
    if source_model_run && (source_model_run.kind != "training" || source_model_run.status != "completed")
      errors.add(:source_model_run, "doit désigner un entraînement terminé")
    end
    if persisted? && (status_in_database != "running" || (changed & %w[hypothesis_id code kind dataset_id source_model_run_id]).any?)
      errors.add(:base, "Cette exécution est figée.")
    end
  end
  before_create :lock_protocol
  before_destroy { throw :abort }

  private

  def lock_protocol
    hypothesis.with_lock do
      if hypothesis.status == "completed"
        errors.add(:hypothesis, "est clôturée")
        throw :abort
      end
      hypothesis.update!(status: "running", locked_at: Time.current) unless hypothesis.protocol_locked?
    end
  end
end
