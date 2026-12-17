module Admin
  class CatalogueController < BaseController
    def knowledge
      @nodes = ImportBatch.where(source: PrimaryCurriculumImporter::SOURCE, status: "completed")
        .order(id: :desc).pick(Arel.sql("sync_report -> 'graphe'"))
      raise ActiveRecord::RecordNotFound unless @nodes
      grades = PrimaryCurriculumImporter::CLASSES
      @subjects = { "MATH" => "Mathématiques", "READ" => "Lecture", "CT" => "Pensée critique" }
      @choice = @nodes[params[:unite]]
      raise ActiveRecord::RecordNotFound if params[:unite].present? && !@choice

      @grade_filter = params[:classe].presence_in(grades)
      @grade_filter = nil if @choice && @choice["classe"] != @grade_filter
      @choice ||= @nodes["CE2-M24"] unless @grade_filter
      @choice ||= @nodes.values.select { |n| !@grade_filter || n["classe"] == @grade_filter }
        .min_by { |n| [grades.index(n["classe"]), @subjects.keys.index(n["matiere"]), n["id"]] }
    end

    def index
      if params[:grade_level_id].blank?
        @has_graph = ImportBatch.exists?(source: PrimaryCurriculumImporter::SOURCE, status: "completed")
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
