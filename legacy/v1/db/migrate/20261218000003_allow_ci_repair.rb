class AllowCiRepair < ActiveRecord::Migration[8.0]
  def up
    remove_check_constraint :ci_exchanges, name: "ci_exchange_stage"
    add_check_constraint :ci_exchanges, "(stage = 'choice' AND position IS NULL) OR " \
      "(stage IN ('speech','repair') AND position IS NOT NULL AND position BETWEEN 0 AND 64)", name: "ci_exchange_stage"
    add_index :ci_exchanges, [:attempt_id, :position], unique: true, where: "stage = 'repair'", name: "unique_ci_repair"
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Keep the audit records" if select_value("SELECT 1 FROM ci_exchanges WHERE stage='repair' LIMIT 1")
    remove_index :ci_exchanges, name: "unique_ci_repair"
    remove_check_constraint :ci_exchanges, name: "ci_exchange_stage"
    add_check_constraint :ci_exchanges, "(stage = 'choice' AND position IS NULL) OR " \
      "(stage = 'speech' AND position IS NOT NULL AND position BETWEEN 0 AND 64)", name: "ci_exchange_stage"
  end
end
