class Exercise < ApplicationRecord
  belongs_to :curriculum_unit, optional: true
  belongs_to :lesson, optional: true
  belongs_to :lineage_group, optional: true
  validates :code, presence: true, uniqueness: true
  validates :status, inclusion: { in: MekaV2::CatalogueReview::LABELS.keys }, if: :catalogue_record?
  before_validation :invalidate_catalogue_review, if: :catalogue_record?
  validate :protect_catalogue_review, if: :catalogue_record?
  validates :lineage_group, presence: true, unless: -> { role == "HOMEWORK_PHOTO" }
  validate do
    errors.add(:role, :invalid) if lineage_group && lineage_group.role != role
    errors.add(:payload, :invalid) unless payload.is_a?(Hash) && payload["schema"] == schema_version &&
      payload["code"] == code && !payload.to_json.include?("{{") && Meka::Exercise.digest(payload) == revision
    errors.add(:lesson, :invalid) if lesson && lesson.curriculum_unit_id != curriculum_unit_id
  end

  def possible_errors
    codes = Array(provenance&.dig("error_family_ids")).uniq
    return [] unless curriculum_unit && codes.any?

    curriculum_unit.error_families.in_order_of(:code, codes).to_a
  end

  def paired_exercise
    return unless curriculum_unit && pair_code.present? && !template_defaults&.key?("analogue_seed")

    curriculum_unit.exercises.where(pair_code: pair_code).where.not(id: id).select(:id, :code).first
  end

  def save_catalogue_review!(entry)
    raise ArgumentError, "Révision non enregistrée" unless persisted? && !content_changed?
    MekaV2::CatalogueReview.verify!(self, entry)
    @recording_review = true
    save!
  ensure
    @recording_review = false
  end

  private

  def catalogue_record?
    role == "LEARNING" || role_in_database == "LEARNING"
  end

  def content_changed?
    (MekaV2::CatalogueReview::CONTENT + %w[version_number]).intersect?(changed_attribute_names_to_save)
  end

  def invalidate_catalogue_review
    return unless persisted? && content_changed?
    return if restoring_draft_media?
    self.status = "draft"
    self.training_allowed = self.publication_allowed = false
    self.review_levels = self.class.column_defaults.fetch("review_levels").deep_dup
    self.version_number = version_number_in_database + 1
  end

  # Legacy drafts predate resolved studio cues and scene sheets. Restoring these
  # projections must preserve the original version, even on a previous edit.
  def restoring_draft_media?
    return false unless status_in_database == "draft" && !review_levels_in_database["receipt"]

    case changed_attribute_names_to_save
    when ["speech_specs"]
      speech_specs_in_database.map { |s| s.except("stimulus_spec") } ==
        speech_specs.map { |s| s.except("stimulus_spec") }
    when ["vision_sheet"]
      vision_sheet_in_database.nil? && vision_sheet&.fetch("scene_set", nil).present? &&
        vision_sheet["scene_set"] == MekaV2::ReadingScenes.identifier(payload)
    else false
    end
  end

  def protect_catalogue_review
    errors.add(:status, "archivé, modification interdite") if status_in_database == "archived" && has_changes_to_save?
    errors.add(:publication_allowed, "verrouillée") if publication_allowed?
    if training_allowed? && !MekaV2::TrainingPolicy.authorized?(self)
      errors.add(:training_allowed, "sans autorisation SFT pour cette révision")
    end
    return if @recording_review || (persisted? && content_changed? && status == "draft")

    if will_save_change_to_status? || will_save_change_to_review_levels? || will_save_change_to_training_allowed?
      errors.add(:status, "utilisez la procédure de validation du catalogue")
    end
  end
end
