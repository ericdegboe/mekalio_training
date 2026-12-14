module Admin
  class ExercisesController < BaseController
    include UnitEvaluationCases

    def index
      @group = params[:group].presence_in(%w[student ai]) || "student"
      return redirect_legacy_bilan if params[:split] == "bilan"

      @split = params[:split].presence_in(["train", *Exercise::AI_BENCHMARK_SPLITS])
      @group = @split == "train" ? "student" : "ai" if @split

      return student_index if @group == "student"

      benchmark_index
    end

    def show
      @exercise = Exercise.includes({ notion: { chapter: :subject } }, :exercise_versions, :simulated_dialogues, :training_examples, model_predictions: :model_version, teacher_reviews: :user).find(params[:id])
      @submitted_reviews = @exercise.teacher_reviews.authentic.submitted.includes(:user)
      @group = @exercise.ai_benchmark? ? "ai" : "student"
      detail_frame = helpers.dom_id(@exercise, :exercise_detail)
      if turbo_frame_request_id == detail_frame && (@exercise.training_card? || @exercise.ai_benchmark?)
        return render partial: "inline_detail", locals: { frame_id: detail_frame }
      end
      return unless @exercise.bilan?

      @has_catalogue_assessment = @exercise.notion.curriculum_unit_versions.exists?
    end

    private

    def benchmark_index
      cases = Exercise.ai_benchmarks
      chapters = Chapter.where(id: Notion.where(id: cases.select(:notion_id)).select(:chapter_id))
      classes = GradeLevel.where(id: chapters.select(:grade_level_id)).ordered
      if params[:grade_level_id].blank?
        @classes = classes
        return
      end

      @grade = classes.find(params[:grade_level_id])
      chapters = chapters.where(grade_level_id: @grade.id)
      subjects = Subject.where(id: chapters.select(:subject_id)).ordered
      if params[:subject_id].blank?
        @subjects = subjects
        return
      end

      @subject = subjects.find(params[:subject_id])
      units = Notion.where(chapter_id: chapters.where(subject_id: @subject.id).select(:id), id: cases.select(:notion_id))
      if params[:notion_id].blank?
        @units_by_chapter = units.joins(:chapter).includes(chapter: :subject)
          .order("chapters.position", "chapters.id", "notions.position", "notions.id").group_by(&:chapter)
        return
      end

      @unit = units.find(params[:notion_id])
      load_evaluation_cases(@unit, split: @split, generation: params[:sit_gen].presence || "active")
    end

    def redirect_legacy_bilan
      filters = params.permit(:grade_level_id, :subject_id).to_h.symbolize_keys
      if filters[:grade_level_id].present? && filters[:subject_id].present?
        notions = Notion.joins(:chapter, :curriculum_unit_versions, :exercises).where(chapters: filters)
          .where(exercises: { split: "bilan" }).distinct.limit(2).pluck(:id)
        if notions.one?
          return redirect_to admin_notion_path(notions.first, from: "catalogue", tab: "unit", section: "evaluation")
        end
      end

      redirect_to admin_catalogue_path(filters)
    end

    def student_index
      if params[:grade_level_id].blank?
        @classes = GradeLevel.ordered
      else
        @grade = GradeLevel.find(params[:grade_level_id])
        @subjects = Subject.where(id: @grade.chapters.reorder(nil).select(:subject_id)).ordered
        if params[:subject_id].present?
          @subject = @subjects.find(params[:subject_id])
          @split ||= "train"
          @exercises = Exercise.by_split("train").for_generation(params[:sit_gen].presence || "active").joins(notion: :chapter)
            .where(chapters: { grade_level_id: @grade.id, subject_id: @subject.id })
            .includes(notion: { chapter: :subject })
            .order("chapters.position", "chapters.id", "notions.position", "exercises.code")
          @units_with_courses = CurriculumUnitVersion.where(notion_id: @exercises.map(&:notion_id).uniq)
            .distinct.pluck(:notion_id).to_set
        end
      end

      render :student_index
    end
  end
end
