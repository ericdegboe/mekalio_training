module Admin
  class CatalogueController < BaseController
    SECTIONS = {
      "trees" => [CurriculumTree, "Arbres", :subject, :version_label],
      "units" => [CurriculumUnit, "Toutes les unités", :code, :title],
      "lessons" => [Lesson, "Cours", :code, :classroom_method],
      "errors" => [ErrorFamily, "Familles d’erreurs", :code, :pattern],
      "exercises" => [Exercise, "Exercices", :code, :template_engine],
      "words" => [LexicalEntry, "Lexique", :singular, :category],
      "banks" => [VariableBank, "Banques de variables", :code, :schema_version],
      "imports" => [ImportBatch, "Journal des imports", :bundle_name, :status]
    }.freeze
    before_action :require_admin_write!, only: %i[create update]
    before_action :section, only: %i[index show update create]

    def overview
      inventory = MekaV2::Curriculum.new
      @matrix = inventory.overview
      @statuses = Exercise.group(:status).count
      @published = Exercise.where(publication_allowed: true).count
      @trainable = Exercise.where(training_allowed: true).count
      @totals = { "Arbres" => CurriculumTree.where(status: "active").count, "Unités" => inventory.units.size,
        "Cours" => Lesson.count, "Exercices" => Exercise.count, "Familles d’erreurs" => ErrorFamily.count,
        "Banques" => VariableBank.count, "Entrées lexicales" => LexicalEntry.count }
    end

    def validations
      response.headers["Cache-Control"] = "private, no-store"
      @summary = MekaV2::ReviewSummary.new
    rescue MekaV2::ReviewEvidence::Invalid, MekaV2::Sources::Unavailable, Errno::ENOENT
      render :validations, status: :service_unavailable
    end

    def classroom
      @grade = GradeLevel.find_by!(code: params[:grade])
      if params[:tab] == "lessons"
        filters = params.permit(:subject, :domain, :q, :page).to_h.merge(tab: "units", course: "with")
        return redirect_to admin_class_path(@grade.code, filters)
      end
      @hub = MekaV2::Classroom.new(@grade, params)
    end

    def knowledge
      @graph = MekaV2::KnowledgeGraph.new
      @view_mode = params[:vue] == "3d" ? "3d" : "2d"
      @selected = params[:unite].presence
      raise ActiveRecord::RecordNotFound if @selected && !@graph.nodes.key?(@selected)
    end

    def index
      @grades = admin_grades
      if params.slice(:kind, :grade, :subject, :domain, :q, :page).empty?
        @kind = "grades"
        @grade_totals = MekaV2::Curriculum.new.grade_totals
        return render :grades
      end

      subject = params[:subject].presence
      grade = GradeLevel.find_by!(code: params[:grade]) if params[:grade].present?
      units = CurriculumUnit.all
      units = units.where(subject: subject) if subject
      units = units.where(grade_level: grade) if grade
      @domains = units.distinct.order(:domain).pluck(:domain) if @kind == "units"
      units = units.where(domain: params[:domain]) if params[:domain].present?
      scope = @model.all
      case @kind
      when "units"
        @unit_filters = params.permit(:grade, :subject, :domain, :q).to_h.compact_blank
        scope = MekaV2::Curriculum.search_units(units.joins(:grade_level), @unit_filters["q"]).preload(:lessons)
      when "words"
        scope = scope.where("? = ANY(subject_scopes)", subject) if subject
      when "imports", "banks", "trees"
        scope = scope.where(subject: subject) if subject
        scope = scope.where(grade_level_id: [nil, grade.id]) if grade && @kind == "banks"
      else scope = scope.joins(curriculum_unit: :grade_level).preload(:curriculum_unit).where(curriculum_unit: units)
      end
      if @kind == "exercises" && params[:status].present?
        raise ActiveRecord::RecordNotFound unless MekaV2::CatalogueReview::LABELS.key?(params[:status])
        scope = scope.where(exercises: { status: params[:status] })
      end
      if @kind != "units" && params[:q].present?
        pattern = "%#{ApplicationRecord.sanitize_sql_like(params[:q].to_s)}%"
        condition = "#{@model.table_name}.#{@key} ILIKE :q OR #{@model.table_name}.#{@detail} ILIKE :q"
        condition += " OR curriculum_units.code ILIKE :q OR exercises.payload#>>'{steps,0,prompt}' ILIKE :q" if @kind == "exercises"
        scope = scope.where(condition, q: pattern)
      end
      @count = scope.count
      @page = params[:page].to_i.clamp(1, 100_000)
      scope = scope.in_order_of(:subject, MekaV2::Curriculum::SUBJECTS.keys) if %w[trees banks].include?(@kind)
      scope = scope.order(Arel.sql(MekaV2::Curriculum::ORDER)) if %w[units lessons exercises errors].include?(@kind)
      scope = @kind == "exercises" ? scope.order(MekaV2::Classroom::EXERCISE_ORDER) : scope.order(@key, :id)
      @rows = scope.limit(40).offset(40 * (@page - 1))
    end

    def show
      @row = @model.find(params[:id])
      @unit = @row.is_a?(CurriculumUnit) ? @row : @row.try(:curriculum_unit)
      @grade = @unit&.grade_level
      if @kind == "units"
        load_unit_neighbors
        @graph = MekaV2::KnowledgeGraph.new
        @connections = @graph.connections(@unit.code)
        @lessons = @unit.lessons.order(:code).to_a
        @exercises = @unit.exercises.preload(:lesson, :curriculum_unit).order(MekaV2::Classroom::EXERCISE_ORDER).to_a
        @errors = @unit.error_families.order(:code).to_a
      elsif @kind == "exercises" && @unit
        load_exercise_neighbors
        load_review_evidence
      end
      if @unit && %w[units exercises].include?(@kind)
        response.headers["Cache-Control"] = "private, no-store"
        @source_pages = MekaV2::ReviewSources.index.pages(@unit,
          lessons: @lessons || [@row.lesson].compact, exercise: (@row if @kind == "exercises"))
      end
      if @unit&.subject == "READ" && %w[units exercises].include?(@kind)
        codes = (@exercises || [@row]).filter_map { |ex| ex.vision_sheet&.fetch("rendering_bank") }.uniq
        @reading_atlases = reading_atlases(VariableBank.where(code: codes))
      end
      if @kind == "banks"
        @linked = Exercise.joins(curriculum_unit: :grade_level)
          .where("exercises.template_defaults @> ?::jsonb", { variable_bank_codes: [@row.code] }.to_json)
          .order(Arel.sql(MekaV2::Curriculum::ORDER), MekaV2::Classroom::EXERCISE_ORDER)
      end
    end

    def update
      row = @model.find(params[:id])
      edit = @kind == "words" ? word_fields : JSON.parse(params.require(:edit))
      raise ArgumentError unless edit.is_a?(Hash)
      MekaV2::Editor.apply!(row, edit, stamp: params.require(:stamp))
      redirect_to admin_record_path(@kind, row, exercise_filters), notice: "Modification validée et enregistrée."
    rescue JSON::ParserError, ArgumentError, KeyError, ActiveRecord::RecordInvalid => error
      redirect_to admin_record_path(@kind, row, exercise_filters), alert: "Modification refusée. #{error.message.truncate(250)}"
    end

    def create
      word = LexicalEntry.new
      MekaV2::Editor.apply!(word, word_fields)
      redirect_to admin_record_path("words", word), notice: "Entrée ajoutée et modèles vérifiés."
    rescue ArgumentError, KeyError, ActiveRecord::RecordInvalid => error
      redirect_to admin_catalogue_path(kind: "words"), alert: error.message.truncate(250)
    end

    private

    def load_review_evidence
      selection = MekaV2::TrainingPolicy.proposal
      @training_exclusion = MekaV2::TrainingPolicy.exclusion_reason(@unit.code, @row.code, selection)
      @pilot_revision = selection.fetch("exercises")[@row.code]
      entry = MekaV2::ReviewEvidence.new.entries[@row.code]
      MekaV2::CatalogueReview.verify!(@row, entry) if @row.role == "LEARNING"
      @evidence = entry if entry&.matches?(@unit.code, @row.provenance["revision"], @row.revision, @row.version_number)
    rescue MekaV2::ReviewEvidence::Invalid, MekaV2::Sources::Unavailable, Errno::ENOENT
      @evidence_unavailable = true
    end

    def reading_atlases(scope)
      scope.where(subject: "READ", kind: "visual_atlas", active: true).where("entries->'atlas'->'glyphs' IS NOT NULL").order(:code)
        .pluck(:code, :entries).to_h.transform_values { |data| data.slice("drawing", "atlas") }
    end

    def exercise_filters
      return {} unless @kind == "exercises" && params[:from] == "class"

      params.permit(:from, :subject, :domain, :q).to_h.compact_blank
    end

    def load_exercise_neighbors
      @exercise_filters = exercise_filters
      scope = @unit.exercises
      if @exercise_filters["from"] == "class"
        units = MekaV2::Curriculum.active.where(grade_level: @grade)
        units = units.where(subject: @exercise_filters["subject"]) if @exercise_filters["subject"]
        units = units.where(domain: @exercise_filters["domain"]) if @exercise_filters["domain"]
        scope = MekaV2::Classroom.exercise_scope(units.select(:id), @exercise_filters["q"])
          .order(Arel.sql(MekaV2::Curriculum::ORDER))
      end
      exercises = scope.order(MekaV2::Classroom::EXERCISE_ORDER).select(:id, :code,
        "COALESCE(NULLIF(exercises.payload#>>'{source,support,title}', ''), exercises.payload#>>'{steps,0,prompt}') AS title")
      assign_neighbors(exercises.to_a)
    end

    def load_unit_neighbors
      @unit_filters = params.permit(:grade, :subject, :domain, :q).to_h.compact_blank
      classroom = params[:from] == "class"
      @unit_filters.merge!(params.permit(:from, :course).to_h.compact_blank) if classroom
      scope = classroom ? MekaV2::Curriculum.active : CurriculumUnit.joins(:grade_level)
      scope = MekaV2::Curriculum.filter_course(scope, @unit_filters["course"])
      scope = scope.where(grade_levels: { code: @unit_filters["grade"] }) if @unit_filters["grade"]
      scope = scope.where(subject: @unit_filters["subject"]) if @unit_filters["subject"]
      scope = scope.where(domain: @unit_filters["domain"]) if @unit_filters["domain"]
      units = MekaV2::Curriculum.search_units(scope, @unit_filters["q"], classroom: classroom)
        .order(Arel.sql(MekaV2::Curriculum::ORDER), :id).select(:id, :code, :title).to_a
      assign_neighbors(units)
    end

    def assign_neighbors(records)
      index = records.index { |record| record.id == @row.id }
      return unless index

      @previous_record = records[index - 1] if index.positive?
      @next_record = records[index + 1]
    end

    def word_fields
      params.permit(:subject, :category, :singular, :plural, :gender, :onset).to_h.stringify_keys
    end

    def section
      @kind = params[:kind].presence || "units"
      @model, @title, @key, @detail = SECTIONS.fetch(@kind) { raise ActiveRecord::RecordNotFound }
    end
  end
end
