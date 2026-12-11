module Admin
  class DialoguesController < BaseController
    include UnitDialogueSituations

    def index
      units = Notion.where(id: SimulatedDialogue.with_situation.select(:notion_id))
      chapters = Chapter.where(id: units.select(:chapter_id))
      classes = GradeLevel.where(id: chapters.select(:grade_level_id)).ordered
      return @classes = classes if params[:grade_level_id].blank?

      @grade = classes.find(params[:grade_level_id])
      chapters = chapters.where(grade_level_id: @grade.id)
      subjects = Subject.where(id: chapters.select(:subject_id)).ordered
      return @subjects = subjects if params[:subject_id].blank?

      @subject = subjects.find(params[:subject_id])
      units = units.where(chapter_id: chapters.where(subject_id: @subject.id).select(:id))
      if params[:notion_id].blank?
        @units_by_chapter = units.joins(:chapter).includes(chapter: :subject)
          .order("chapters.position", "chapters.id", "notions.position", "notions.id").group_by(&:chapter)
        return
      end

      @unit = units.find(params[:notion_id])
      if params[:exercise_id] == "unassigned"
        return redirect_to admin_dialogues_path(grade_level_id: @grade.id, subject_id: @subject.id, notion_id: @unit.id)
      end
      load_dialogue_situations(@unit)
    end

    def show
      @dialogue = SimulatedDialogue.includes(:exercise, { notion: :chapter }, training_examples: :dataset_version).find(params[:id])
      frame_id = helpers.dom_id(@dialogue, :synthetic_dialogue_detail)
      if turbo_frame_request_id == frame_id
        render partial: "inline_detail", locals: { frame_id: frame_id }
      end
    end
  end
end
