module Admin
  class CatalogueController < BaseController
    def index
      if params[:grade_level_id].blank?
        @classes = GradeLevel.ordered
        @subjects_by_grade = Subject.ordered.joins(:chapters)
          .select("subjects.*", "chapters.grade_level_id AS catalogue_grade_id")
          .distinct.group_by(&:catalogue_grade_id)
        return
      end

      @grade = GradeLevel.find(params[:grade_level_id])
      if params[:subject_id].blank?
        return redirect_to admin_catalogue_path(anchor: helpers.dom_id(@grade))
      end

      @subject = Subject.where(id: @grade.chapters.reorder(nil).select(:subject_id)).find(params[:subject_id])
      # Load only the latest title per unit, keeping the three documents for the detail page.
      units = CurriculumUnitVersion.joins(notion: :chapter)
        .where(chapters: { grade_level_id: @grade.id, subject_id: @subject.id })
        .select("DISTINCT ON (notion_id) notion_id, version_number, title")
        .order(:notion_id, version_number: :desc).preload(notion: :chapter)
      @units_by_chapter = units.sort_by do |unit|
        notion = unit.notion
        [ notion.chapter.position, notion.chapter_id, notion.position, notion.id ]
      end.group_by { |unit| unit.notion.chapter }
    end
  end
end
