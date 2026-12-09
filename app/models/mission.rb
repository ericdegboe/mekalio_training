class Mission < ApplicationRecord
  TYPES = %w[review_exercises spontaneous_help blind_duel].freeze
  STATUSES = %w[draft active completed archived].freeze

  belongs_to :notion
  belongs_to :blind_duel, optional: true
  belongs_to :created_by, class_name: "User", optional: true
  has_many :mission_assignments, dependent: :destroy
  has_many :assigned_users, through: :mission_assignments, source: :user
  has_many :teacher_reviews, dependent: :destroy

  validates :code, presence: true, uniqueness: true
  validates :title, presence: true
  validates :mission_type, presence: true, inclusion: { in: TYPES }
  validates :status, presence: true, inclusion: { in: STATUSES }

  scope :active, -> { where(status: "active") }

  def type_label
    case mission_type
    when "review_exercises" then "Relire exercices"
    when "spontaneous_help" then "Aider un enfant"
    when "blind_duel" then "Comparer · Aveugle"
    else mission_type
    end
  end

  def type_badge_class
    case mission_type
    when "review_exercises" then "badge-amber"
    when "spontaneous_help" then "badge-green"
    when "blind_duel" then "badge-iris"
    else "badge-muted"
    end
  end

  def ordered_target_items
    ids = Array(target_item_ids).map(&:to_i)
    return [] if ids.empty?
    records = case mission_type
              when "review_exercises" then notion.exercises.where(id: ids).index_by(&:id)
              when "spontaneous_help" then TrainingExample.includes(:exercise, :simulated_dialogue).joins(:dataset_version).where(id: ids, dataset_versions: { notion_id: notion_id }).index_by(&:id)
              when "blind_duel" then BlindDuelItem.includes(:exercise).where(id: ids, blind_duel_id: blind_duel_id).index_by(&:id)
              else {}
              end
    ids.filter_map { |id| records[id] }
  end

  def supports_teacher_review?(items = ordered_target_items)
    return true unless mission_type == "blind_duel"

    blind_duel&.status == "open" && blind_duel.notion_id == notion_id && items.present? && items.size == item_count && items.all? do |item|
      item.blind_duel_id == blind_duel_id && item.teacher_pair?
    end
  end

  def item_count
    Array(target_item_ids).size
  end
end
