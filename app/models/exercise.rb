class Exercise < ApplicationRecord
  belongs_to :curriculum_unit, optional: true
  belongs_to :lesson, optional: true
  belongs_to :lineage_group, optional: true
  validates :code, presence: true, uniqueness: true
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
end
