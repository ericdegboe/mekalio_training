class ExpandKonibenchTurnReasonsAndRunScopes < ActiveRecord::Migration[8.0]
  def up
    replace_check :konibench_execution_turns, :finish_reason,
      "finish_reason IN ('stop', 'end_turn', 'length', 'content_filter', 'error')"
    replace_check :konibench_runs, :scope,
      "scope IN ('pilote_8', 'dev_22', 'dev_30', 'test_vu_180', 'test_reserve_60', 'test_240', 'custom')"
  end

  def down
    replace_check :konibench_execution_turns, :finish_reason,
      "finish_reason IN ('stop','end_turn')"
    replace_check :konibench_runs, :scope,
      "scope IN ('pilote_8','dev_22','dev_30','test_vu_180','test_240','custom')"
  end

  private

  def replace_check(table, column, expression)
    # Rails generates different names when loading schema.rb and replaying migrations.
    previous = connection.check_constraints(table).select { |check| check.expression.match?(/\A#{column}\b/) }.sole
    remove_check_constraint table, name: previous.name
    add_check_constraint table, expression
  end
end
