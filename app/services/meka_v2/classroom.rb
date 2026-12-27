module MekaV2
  class Classroom
    TABS = {
      "units" => "Programme", "exercises" => "Exercices",
      "errors" => "Erreurs possibles", "scripts" => "Discours & Voix",
      "variables" => "Variables & Lexique", "dialogues" => "Dialogues"
    }.freeze
    SOURCES = { "lessons" => "Cours", "exercises" => "Exercices" }.freeze
    COURSE_FILTERS = { nil => "Toutes les unités", "with" => "Avec cours", "without" => "Sans cours" }.freeze
    PER_PAGE = 20
    # Sort within each unit before pagination. The original page is numeric in JSONB.
    EXERCISE_ORDER = Arel.sql("COALESCE((exercises.payload#>>'{source,origin,page}')::integer, 0), exercises.id")
    attr_reader :grade, :subject, :tab, :query, :source, :course, :page, :pages, :rows, :counts, :total, :curriculum, :domains, :domain

    def initialize(grade, params)
      @grade = grade
      @subject = params[:subject].to_s.upcase.presence
      @tab = params[:tab].presence || "units"
      @course = params[:course].presence if tab == "units"
      @source = params[:source].presence if tab == "scripts"
      raise ActiveRecord::RecordNotFound if (subject && !Curriculum::SUBJECTS.key?(subject)) ||
        !TABS.key?(tab) || (source && !SOURCES.key?(source))
      @query = params[:q].to_s.strip.first(150)
      @pattern = "%#{ApplicationRecord.sanitize_sql_like(query)}%"
      @scope = Curriculum.active.where(grade_level_id: grade.id)
      @scope = @scope.where(subject: subject) if subject
      @domains = @scope.distinct.order(:domain).pluck(:domain)
      @domain = params[:domain].presence
      @scope = @scope.where(domain: domain) if domain
      @program_units = Curriculum.search_units(@scope, query, classroom: true)
      @scope = Curriculum.filter_course(@scope, course)
      @curriculum = Curriculum.new(@scope)
      @counts = records.transform_values(&:count)
      @counts["banks"] = banks.count
      load_tab(params[:page].to_i)
    end

    def filters
      { subject: subject, tab: tab, source: source, course: course, domain: domain, q: query.presence }.compact
    end

    def self.exercise_scope(unit_ids, query)
      scope = Exercise.joins(curriculum_unit: :grade_level).where(curriculum_unit_id: unit_ids)
      return scope if query.blank?

      columns = %w[curriculum_units.code curriculum_units.title curriculum_units.domain
        exercises.code exercises.pair_code exercises.template_engine] +
        ["exercises.payload#>>'{steps,0,prompt}'", "exercises.payload#>>'{steps,0,scene}'", "array_to_string(exercises.tags, ' ')"]
      scope.where(columns.map { |column| "#{column} ILIKE :query" }.join(" OR "),
        query: "%#{ApplicationRecord.sanitize_sql_like(query)}%")
    end

    def course_counts
      @course_counts ||= begin
        total = @program_units.count
        with_course = Curriculum.filter_course(@program_units, "with").count
        { nil => total, "with" => with_course, "without" => total - with_course }
      end
    end

    # Only Maths and CT can draw on the editable shared French lexicon.
    def lexical_subjects
      @lexical_subjects ||= %w[MATH CT].select { |s| curriculum.bank_codes.include?("#{s}-LEXICON") }
    end

    private

    def search(scope, *columns)
      return scope if query.blank?
      scope.where(columns.map { |column| "#{column} ILIKE :query" }.join(" OR "), query: @pattern)
    end

    def records
      @records ||= begin
        unit_columns = %w[curriculum_units.code curriculum_units.title curriculum_units.domain]
        {
          "units" => Curriculum.filter_course(@program_units, course),
          "lessons" => search(children(Lesson), *unit_columns, "lessons.code", "lessons.classroom_method"),
          "exercises" => self.class.exercise_scope(curriculum.by_id.keys, query),
          "errors" => search(children(ErrorFamily), *unit_columns, "error_families.code", "error_families.pattern",
            "error_families.origin", "error_families.action", "error_families.strategy#>>'{hints,0}'")
        }
      end
    end

    def children(model)
      model.joins(curriculum_unit: :grade_level).where(curriculum_unit_id: curriculum.by_id.keys)
    end

    def banks
      @banks ||= search(VariableBank.where(code: curriculum.bank_codes), "code", "kind", "schema_version")
    end

    def variables
      scopes = lexical_subjects
      words = LexicalEntry.where(active: true, language: "fr").where("subject_scopes && ARRAY[?]::varchar[]", scopes)
      words = search(words, "singular", "plural", "category").order(:singular, :id)
      items = banks.select(:id, :subject, :code, :version_number, :kind, :schema_version).to_a + words.to_a
      order = Curriculum::SUBJECTS.keys
      items.sort_by do |record|
        if record.is_a?(VariableBank)
          [order.index(record.subject), 0, record.code]
        else
          [order.index((scopes & record.subject_scopes).first), 1, record.singular.downcase]
        end
      end
    end

    def paginate(count, requested)
      @total = count
      @pages = [1, (count.to_f / PER_PAGE).ceil].max
      @page = requested.clamp(1, @pages)
      (@page - 1) * PER_PAGE
    end

    def load_tab(requested)
      @rows = case tab
      when "dialogues"
        paginate(0, requested)
        []
      when "variables"
        items = variables
        items.slice(paginate(items.size, requested), PER_PAGE)
      when "scripts"
        scripts(requested)
      else
        offset = paginate(counts.fetch(tab), requested)
        scope = records.fetch(tab).order(Arel.sql(Curriculum::ORDER))
        scope = tab == "exercises" ? scope.order(EXERCISE_ORDER) : scope.order(:code, :id)
        scope = case tab
        when "units" then scope.select(:id, :code, :title, :subject, :optional, :domain, :channel_policy)
        when "exercises" then scope.select(:id, :code, :curriculum_unit_id, :pair_code, :status,
          "exercises.payload#>>'{steps,0,prompt}' AS prompt")
        else scope
        end
        scope.limit(PER_PAGE).offset(offset).to_a
      end
    end

    # Expand JSONB in PostgreSQL and materialize only the requested page in Rails.
    def scripts(requested)
      parts = (source ? [source] : SOURCES.keys).map do |kind|
        model, column = kind == "lessons" ? [Lesson, "speech_scripts"] : [Exercise, "speech_specs"]
        items = children(model).joins("CROSS JOIN LATERAL jsonb_array_elements(#{kind}.#{column}) WITH ORDINALITY AS voice(spec, ordinal)")
        search(items, "curriculum_units.code", "curriculum_units.title", "#{kind}.code",
          "voice.spec->>'text'", "voice.spec->>'kind'", "voice.spec->>'roles'", "voice.spec->>'phase'",
          "voice.spec->>'field_id'", "voice.spec->>'stimulus_id'",
          "voice.spec#>>'{stimulus_spec,studio_text}'", "voice.spec#>>'{stimulus_spec,ipa}'", "voice.spec#>>'{stimulus_spec,articulation_fr}'")
          .select("'#{kind}' AS source, #{kind}.id AS record_id, #{kind}.code AS record_code, #{kind}.curriculum_unit_id,
                   voice.spec, voice.ordinal").to_sql
      end
      db = ApplicationRecord.connection
      sql = "FROM (#{parts.join(" UNION ALL ")}) passages"
      offset = paginate(db.select_value("SELECT count(*) #{sql}"), requested)
      db.select_all(<<~SQL).to_a
        SELECT passages.source, passages.record_id, passages.record_code, passages.curriculum_unit_id, passages.spec::text
        #{sql}
        JOIN curriculum_units ON curriculum_units.id = passages.curriculum_unit_id
        JOIN grade_levels ON grade_levels.id = curriculum_units.grade_level_id
        ORDER BY #{Curriculum::ORDER}, passages.source DESC, passages.record_code, passages.ordinal
        LIMIT #{PER_PAGE} OFFSET #{offset}
      SQL
    end
  end
end
