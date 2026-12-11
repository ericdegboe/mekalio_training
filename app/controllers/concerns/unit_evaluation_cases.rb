module UnitEvaluationCases
  private

  def load_evaluation_cases(notion, split: nil)
    unit_cases = notion.exercises.ai_benchmarks
    @evaluation_type = params[:evaluation_type].presence_in([*Exercise::EVALUATION_TYPES.keys, "unclassified"])
    rows = unit_cases.by_split(split).includes(notion: { chapter: :subject }).order(:split, :code).to_a
    @type_counts = rows.flat_map(&:evaluation_types).tally
    unclassified = rows.select { |row| row.evaluation_types.empty? }
    @evaluation_case_count = rows.size
    @unclassified_count = unclassified.size
    @exercises = case @evaluation_type
    when nil then rows
    when "unclassified" then unclassified
    else rows.select { |row| row.evaluation_types.include?(@evaluation_type) }
    end
  end
end
