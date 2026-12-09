class AddSyncVersionToImportBatches < ActiveRecord::Migration[8.0]
  def change
    add_column :import_batches, :sync_version, :integer
  end
end
