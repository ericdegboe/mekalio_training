module UnitDialogueSituations
  private

  def load_dialogue_situations(notion, generation: "active")
    @dialogue_generation = generation.presence_in(%w[active v1 all]) || "active"
    has_v2 = notion.simulated_dialogues.where("code LIKE ?", "CI-SYN-V2-%").exists?
    has_v1 = notion.simulated_dialogues.where.not("code LIKE ?", "CI-SYN-V2-%").exists?
    @has_v1_dialogues_archive = has_v2 && has_v1

    scope = notion.simulated_dialogues.with_situation
    if @has_v1_dialogues_archive
      scope = case @dialogue_generation
      when "v1" then scope.where.not("code LIKE ?", "CI-SYN-V2-%")
      when "all" then scope
      else scope.where("code LIKE ?", "CI-SYN-V2-%")
      end
    end

    @dialogues_by_situation = scope.select(:id, :exercise_id, :code, :initial_prompt, :turns, :outcome_summary)
      .group_by(&:exercise_id)
    @dialogue_categories = notion.exercises.where(id: @dialogues_by_situation.keys).reorder(:code)
    @dialogue_category = @dialogue_categories.find(params[:exercise_id]) if params[:exercise_id].present?
  end
end
