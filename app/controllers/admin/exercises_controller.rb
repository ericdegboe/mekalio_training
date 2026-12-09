module Admin
  class ExercisesController < BaseController
    def index
      @group = params[:group].presence_in(%w[student ai]) || "student"
      @split = params[:split].presence
      @split_counts = Exercise.group(:split).count
      @student_count = Exercise.student_program.count
      @ai_count = Exercise.ai_benchmarks.count

      base = Exercise.includes(:notion, :exercise_versions, :teacher_reviews).order(:split, :code)
      if @split.present?
        @group = Exercise::STUDENT_SPLITS.include?(@split) ? "student" : "ai"
        @exercises = base.by_split(@split)
      else
        @exercises = @group == "ai" ? base.ai_benchmarks : base.student_program
      end
    end

    def show
      @exercise = Exercise.includes(:notion, :exercise_versions, :simulated_dialogues, :training_examples, model_predictions: :model_version, teacher_reviews: :user).find(params[:id])
      @submitted_reviews = @exercise.teacher_reviews.authentic.submitted.includes(:user)
      @group = @exercise.ai_benchmark? ? "ai" : "student"
    end
  end
end
