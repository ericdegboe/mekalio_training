class BlindDuel < ApplicationRecord
  belongs_to :notion
  has_many :blind_duel_items, -> { order(:position, :id) }, dependent: :destroy
  has_many :missions, dependent: :nullify

  validates :code, presence: true, uniqueness: true
  validates :title, presence: true

  def ready_to_close?
    status == "open" && evaluator_type == "teacher_blind"
  end

  def results_releasable?
    status == "completed"
  end

  def model_versions
    ModelVersion.where(id: Array(model_version_ids))
  end
end
