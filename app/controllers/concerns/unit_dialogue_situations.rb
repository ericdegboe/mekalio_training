module UnitDialogueSituations
  private

  def load_dialogue_situations(notion)
    dialogues = notion.simulated_dialogues.with_situation
    @dialogues_by_situation = dialogues.select(:id, :exercise_id, :code, :initial_prompt, :turns, :outcome_summary)
      .group_by(&:exercise_id)
    @dialogue_categories = notion.exercises.where(id: @dialogues_by_situation.keys).reorder(:code)
    @dialogue_category = @dialogue_categories.find(params[:exercise_id]) if params[:exercise_id].present?
  end
end
