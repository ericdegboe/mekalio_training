class AddCiDialogue < ActiveRecord::Migration[8.0]
  def change
    add_column :ci_exchanges, :stage, :string, null: false, default: "choice"
    add_column :ci_exchanges, :position, :integer
    add_column :ci_exchanges, :delivered_text, :text
    add_index :ci_exchanges, [:attempt_id, :position], unique: true, where: "stage = 'speech'",
      name: "index_ci_speech_receipts"
    add_check_constraint :ci_exchanges, "(stage = 'choice' AND position IS NULL) OR " \
      "(stage = 'speech' AND position IS NOT NULL AND position BETWEEN 0 AND 64)", name: "ci_exchange_stage"
  end
end
