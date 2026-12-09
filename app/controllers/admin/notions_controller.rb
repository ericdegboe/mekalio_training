module Admin
  class NotionsController < BaseController
    def show
      @notion = Notion.includes(chapter: %i[grade_level subject]).find(params[:id])
      @tab = params[:tab].presence_in(%w[invariants exercises ai_tests dialogues datasets runs duels]) || "invariants"
      @exercises = @notion.exercises.includes(:exercise_versions, :teacher_reviews)
      @student_exercises = @exercises.select(&:student_program?)
      @ai_exercises = @exercises.select(&:ai_benchmark?)
      @dialogues = @notion.simulated_dialogues.includes(:exercise)
      @datasets = @notion.dataset_versions.includes(:model_versions)
      @runs = @notion.training_runs.includes(:dataset_version, :model_versions)
      @models = @notion.model_versions.leaderboard.includes(:training_run, :dataset_version)
      @duels = @notion.blind_duels.includes(:blind_duel_items)
    end
  end
end
