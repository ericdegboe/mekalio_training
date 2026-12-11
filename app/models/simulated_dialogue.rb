class SimulatedDialogue < ApplicationRecord
  belongs_to :notion
  belongs_to :exercise, optional: true
  has_many :training_examples, dependent: :nullify

  validates :code, presence: true, uniqueness: true

  scope :with_situation, -> { where.not(exercise_id: nil) }
  scope :accepted, -> { where(final_status: "ACCEPTE") }
  scope :ready_for_sft, -> { where(ready_for_sft: true) }

  def display_outcome
    historical = outcome_summary["issue_pedagogique"]
    if historical.present?
      return {
        "reussite_apres_aide_confirmee_seul" => "Réussite après aide, confirmée en autonomie",
        "reussite_autonome_directe" => "Réussite autonome dès le premier essai",
        "reussite_apres_aide_mais_verif_neuve_echouee" => "Réussite après aide, puis échec sur la situation nouvelle",
        "demonstration_puis_reussite_verif_neuve" => "Réussite sur la situation nouvelle après démonstration",
        "blocage_persistant" => "Blocage persistant"
      }.fetch(historical, historical.humanize)
    end

    case outcome_summary["transfert_autonome"]
    when "juste" then "Réussite en autonomie sur la situation nouvelle"
    when "pause" then "Pause sur la situation nouvelle"
    when "a_reprendre" then "Réponse incorrecte sur la situation nouvelle"
    else
      { "pause" => "Pause sur la situation initiale", "a_reprendre" => "Situation initiale à reprendre",
        "juste" => "Situation initiale réussie" }.fetch(outcome_summary["initial"], "Non renseignée")
    end
  end

  def coach_turns_count
    Array(turns).count { |t| t["role"].to_s == "professeur" || t["role"].to_s == "coach" }
  end

  def child_turns_count
    Array(turns).count { |t| t["role"].to_s == "enfant" }
  end
end
