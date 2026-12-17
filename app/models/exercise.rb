class Exercise < ApplicationRecord
  STUDENT_SPLITS = %w[train bilan].freeze
  AI_BENCHMARK_SPLITS = %w[val test diag_24 holdout_res3 holdout_duel2].freeze

  EVALUATION_TYPES = {
    "error_diagnosis" => "Diagnostic de l’erreur",
    "new_situation" => "Situation nouvelle",
    "contrast_pair" => "Paire contrastée"
  }.freeze
  EVALUATION_SUFFIXES = { "error_diagnosis" => "DIAG", "new_situation" => "NEW", "contrast_pair" => "PAIR" }.freeze
  EVALUATION_USAGES = {
    "validation" => "Validation", "test" => "Test réservé", "diagnostic" => "Mise au point"
  }.freeze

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
  scope :v1_archive, -> { where("exercises.code LIKE ?", "CI-SYN-V1-%") }
  scope :active_situations, -> {
    v2_notion_ids = Exercise.where("exercises.code LIKE ?", "CI-SYN-V2-%").distinct.pluck(:notion_id)
    v2_notion_ids.any? ? where.not(notion_id: v2_notion_ids, id: Exercise.v1_archive.select(:id)) : all
  }
  scope :for_generation, ->(gen) {
    case gen.to_s
    when "v1" then v1_archive
    when "all" then all
    else active_situations
    end
  }

  def final_version
    exercise_versions.find_by(version_number: current_version_number) || exercise_versions.where(is_final: true).last || exercise_versions.last
  end

  def student_program?
    STUDENT_SPLITS.include?(split)
  end

  def ai_benchmark?
    AI_BENCHMARK_SPLITS.include?(split)
  end

  def training_card?
    split == "train"
  end

  def training_title
    title.sub(/\A(?:Exercice|Transfert autonome) · [^·]+ · /, "").delete_suffix(".")
  end

  def pedagogical_role
    case metadata["phase"]
    when "transfer" then ["IND", "Vérification autonome"]
    when "retention" then ["RET", "Rappel différé"]
    when "assessment" then ["ASMT", "Bilan"]
    else ["PRAC", "Exercice d’entraînement"]
    end
  end

  def bilan?
    split == "bilan"
  end

  def bilan_item_codes
    if metadata["source"] == PrimaryCurriculumImporter::SOURCE && bilan?
      return [code]
    end
    codes = Array(metadata["curriculum_source_codes"]).grep(/\ACI-(?:MATH|READ|CT)-\d{2}-ASMT-[AB]-\d+\z/)
    return codes if codes.any?

    # The original N01 cards were imported before the programme codes were added.
    match = /\AN01-BIL-([AB])-(\d{2})\z/.match(internal_ref.to_s)
    match ? ["CI-MATH-01-ASMT-#{match[1]}-#{match[2]}"] : []
  end

  def category_label
    student_program? ? "Programme élève" : "Situation d’évaluation"
  end

  def evaluation_usage
    case split
    when "val" then "validation"
    when "test", "holdout_res3", "holdout_duel2" then "test"
    when "diag_24" then "diagnostic"
    end
  end

  def evaluation_types
    return [] unless ai_benchmark?
    return EVALUATION_TYPES.keys & Array(metadata["evaluation_types"]) if metadata.key?("evaluation_types")

    case split
    when "diag_24"
      types = ["error_diagnosis"]
      # The archived diagnostic pairs A/B at fixed scene and wording (F0 or F2).
      if code.match?(/\A(?:DG-N0[123]|V3-P0[145])-[AB]-F[02]\z/)
        types << "contrast_pair"
        types << "new_situation" if code.start_with?("DG-")
      end
      types
    when "holdout_res3", "holdout_duel2"
      types = []
      types << "new_situation" if split == "holdout_res3"
      types << "contrast_pair" if metadata["paire_id"].present?
      types << "error_diagnosis" if metadata["categorie"] == "premier_indice_anti_oubli_v1"
      types
    else
      # CI V1 held out whole scene families. Only the initial test card was
      # used for the fixed first-error probe, once per unit.
      return [] unless code.start_with?("CI-SYN-V1-") && metadata["scene_sha256"].present?

      split == "test" && metadata["phase"] == "initial" ? %w[error_diagnosis new_situation] : ["new_situation"]
    end
  end

  def evaluation_code
    types = evaluation_types
    primary = metadata["primary_evaluation_type"].presence_in(types) || types.first
    [notion.display_code, "EVAL", EVALUATION_SUFFIXES[primary]].compact.join("-")
  end

  def evaluation_title
    if split == "diag_24" && (variant = /-([AB])-F([02])\z/.match(code))
      gesture = variant[1] == "A" ? "Objet immobile" : "Dépôt au mauvais endroit"
      wording = variant[2] == "0" ? "description initiale" : "description reformulée"
      return "#{gesture} · #{wording}"
    end

    training_title.delete_prefix("#{code} — ")
  end

  def evaluation_type_labels
    evaluation_types.map { |key| EVALUATION_TYPES.fetch(key) }
  end

  def split_label
    return EVALUATION_USAGES.fetch(evaluation_usage) if ai_benchmark?
    return pedagogical_role.last if bilan? && metadata["phase"].in?(%w[transfer retention])

    { "train" => "Entraînement", "bilan" => "Bilan fin niveau" }.fetch(split, split)
  end

  def tool_scene_spec
    tool_id = metadata["tool_id"].presence
    tool_state = metadata["tool_state"]
    return nil unless tool_id && tool_state.is_a?(Hash)

    spec = { "tool_id" => tool_id, "state" => tool_state }
    if tool_id == "support_primaire" && metadata["source"] == PrimaryCurriculumImporter::SOURCE
      card = metadata.fetch("fiche")
      if (second = card["etapes"]&.second)
        spec["next_state"] = { "discipline" => "CT", "texte" => second.fetch("scene"), "question" => second.fetch("consigne") }
      elsif card["masquer_apres_lecture"]
        spec["mask_after_reading"] = true
        if (parts = card["oral"]).is_a?(Array) && parts.size >= 3
          spec["state"] = tool_state.merge("question" => parts.take(2).join(" "))
          spec["recall_question"] = parts.drop(2).join(" ")
        end
      end
    end
    spec
  end

  def scene_display_title
    SceneLibrary::TITLES[scene_key] || metadata["scene_title"].presence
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
