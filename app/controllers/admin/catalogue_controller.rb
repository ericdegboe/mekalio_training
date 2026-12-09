module Admin
  class CatalogueController < BaseController
    def index
      @grade_levels = GradeLevel.ordered
      @subjects = Subject.ordered
      @selected_grade = params[:grade_level_id].present? ? GradeLevel.find_by(id: params[:grade_level_id]) : nil
      @selected_subject = params[:subject_id].present? ? Subject.find_by(id: params[:subject_id]) : nil

      scope = Chapter.eager_load(:grade_level, :subject).preload(:notions)
      scope = scope.where(grade_level: @selected_grade) if @selected_grade
      scope = scope.where(subject: @selected_subject) if @selected_subject
      @chapters = scope.order("grade_levels.position ASC, subjects.position ASC, chapters.position ASC")

      notion_ids = @chapters.flat_map { |chapter| chapter.notions.map(&:id) }
      exercises = Exercise.where(notion_id: notion_ids)
      @student_counts = exercises.student_program.group(:notion_id).count
      @benchmark_counts = exercises.ai_benchmarks.group(:notion_id).count
      @dialogue_counts = SimulatedDialogue.where(notion_id: notion_ids).group(:notion_id).count
      @model_counts = ModelVersion.where(notion_id: notion_ids).group(:notion_id).count
    end
  end
end
