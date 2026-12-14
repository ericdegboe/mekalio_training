module UnitEvaluationCases
  private

  def load_evaluation_cases(notion, split: nil, generation: "active")
    @situation_generation = generation.presence_in(%w[active v1 all]) || "active"
    @has_v1_archive = notion.exercises.v1_archive.exists? && notion.exercises.where("exercises.code LIKE ?", "CI-SYN-V2-%").exists?
    unit_cases = notion.exercises.ai_benchmarks.for_generation(@situation_generation)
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
