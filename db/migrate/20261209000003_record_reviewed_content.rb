class RecordReviewedContent < ActiveRecord::Migration[8.0]
  def up
    add_column :teacher_reviews, :reviewed_content, :jsonb
    # Remove generated samples from cached progress while preserving actual reviews and assignments.
    execute <<~SQL
      WITH totals AS (
        SELECT mission_assignment_id,
          COUNT(*) FILTER (WHERE status = 'submitted' AND origin <> 'demo') AS done
        FROM teacher_reviews GROUP BY mission_assignment_id HAVING BOOL_OR(origin = 'demo')
      )
      UPDATE mission_assignments a
      SET completed_items_count = totals.done,
          status = CASE WHEN totals.done = 0 THEN 'pending'
                        WHEN totals.done >= a.total_items_count THEN 'completed' ELSE 'in_progress' END,
          completed_at = CASE WHEN totals.done >= a.total_items_count THEN a.completed_at END
      FROM totals WHERE a.id = totals.mission_assignment_id
    SQL
  end

  def down
    remove_column :teacher_reviews, :reviewed_content
  end
end
