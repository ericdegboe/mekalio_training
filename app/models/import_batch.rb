class ImportBatch < ApplicationRecord
  belongs_to :user, optional: true

  validates :bundle_name, presence: true
  validates :source, presence: true

  def first_record_path
    record = sync_report["first_record"]
    routes = Rails.application.routes.url_helpers
    case record&.fetch("kind")
    when "curriculum_unit" then routes.admin_notion_path(record.fetch("id"))
    when "exercise" then routes.admin_exercise_path(record.fetch("id"))
    when "duel_item" then routes.admin_duel_path(record.fetch("duel_id"), anchor: "blind_duel_item_#{record.fetch('id')}")
    end
  end

  def receipt_json
    { import_batch_id: id, bundle_name: bundle_name, payload_sha256: payload_sha256, counts: counts,
      sections: sync_report["sections"], first_record_path: first_record_path }
  end

  scope :recent, -> { order(imported_at: :desc, created_at: :desc) }
end
