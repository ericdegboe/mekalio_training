class AddSyncReportToImportBatches < ActiveRecord::Migration[8.0]
  def change
    add_column :import_batches, :sync_report, :jsonb, null: false, default: {}
  end
end
