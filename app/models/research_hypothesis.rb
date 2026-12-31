class ResearchHypothesis < ApplicationRecord
  PROTOCOL = %w[code title hypothesis rationale baseline success_criteria budget_micro_usd colab_budget retrospective].freeze
  belongs_to :created_by, class_name: "User", optional: true
  has_many :runs, class_name: "ResearchRun", foreign_key: :hypothesis_id, inverse_of: :hypothesis

  validates :code, format: { with: /\AH\d{3,}\z/ }, uniqueness: true
  validates :title, :hypothesis, :baseline, :success_criteria, presence: true
  validates :status, inclusion: { in: %w[draft running completed] }
  validates :colab_budget, :budget_micro_usd, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :verdict, inclusion: { in: %w[supported contradicted inconclusive] }, if: -> { status == "completed" }
  validates :verdict, absence: true, unless: -> { status == "completed" }
  validates :findings, :decision, presence: true, if: -> { status == "completed" }
  validate :protect_protocol
  before_destroy { throw :abort }

  def protocol_locked? = locked_at.present?

  private

  def protect_protocol
    errors.add(:code, "ne peut plus changer") if persisted? && will_save_change_to_code?
    errors.add(:base, "Cette hypothèse est clôturée.") if status_in_database == "completed" && changed?
    if locked_at_in_database && ((PROTOCOL + %w[locked_at]) & changed_attribute_names_to_save).any?
      errors.add(:base, "Le protocole est figé depuis le premier lancement.")
    end
    errors.add(:base, "Un premier essai est nécessaire.") if !protocol_locked? && status != "draft"
    errors.add(:base, "Le protocole est déjà figé.") if protocol_locked? && status == "draft"
    if status == "completed" && (!runs.exists? || runs.exists?(status: "running"))
      errors.add(:base, "Il faut terminer les essais avant de conclure.")
    end
  end
end
