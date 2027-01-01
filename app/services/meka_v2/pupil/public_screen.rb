# frozen_string_literal: true

module MekaV2
  module Pupil
    # Only the public material of the current exercise is projected. The
    # teacher sees the same statement and options as the pupil, with no
    # reader coordinates, private ids or answer controls.
    class PublicScreen
      PROOF = { "instruction" => "Dans ce que la consigne demande", "support" => "Dans ce que je vois ou j’entends" }.freeze
      SUBJECTS = { "MATH" => "math", "READ" => "reading", "CT" => "critical_thinking" }.freeze

      MODES = { "GUIDER" => "guide", "DEMONTRER" => "demonstrate", "TRANSMETTRE" => "consolidate" }.freeze
      VERDICTS = { "JUSTE" => "correct", "FAUX" => "incorrect", "PARTIEL" => "partial" }.freeze
      FIELD_TYPES = {
        "entier" => "integer", "decimal" => "decimal", "fraction" => "fraction", "date_calendaire" => "calendar_date",
        "duree" => "duration", "choix" => "choice", "expression" => "expression", "texte_libre" => "free_text",
        "trace" => "trace", "case_grille" => "grid_cell", "pliage_cube" => "cube_fold", "passage" => "passage",
        "ordre" => "order", "selection_multiple" => "multiple_selection"
      }.freeze

      def initialize(support)
        @support = support
        @task = support.task
        @decoding = support.notebook_page if support.printed_reading?
      end

      def pupil(submission)
        linked = @support.notebook_page
        fields = @support.fields.map.with_index do |field, i|
          pupil_field(field, i, submission, linked)
        end
        content = [statement, @support.description]
        content.concat(@support.draft.observations) if @support.draft && @support.action_map.key?(:write)
        content << NotebookPage::RETRY if linked && submission && @support.study.phase == "exercise"
        { "content" => content.join("\n"),
          "fields" => fields, "actions" => @support.actions, "available_tools" => @support.tools,
          "evidence_sources" => proof? ? PROOF.map { |key, label| { "ref" => key, "label" => label } } : [],
          "structured_table" => table }.compact
      end

      # Convert only references offered by this screen to the indices used
      # by the ordinary Rails form. The same decoder handles both paths.
      def decode(values)
        fields = @support.fields
        raise StudyFlow::Stale unless values.is_a?(Hash) && (values.keys - fields.each_index.map { |i| ref(i) }).empty?

        raw = fields.each_with_index.to_h do |field, i|
          [field.fetch("id"), translate(field, i, values[ref(i)])]
        end
        @task.decode(raw)
      end

      def form_event(values, evidence_source)
        fields = @support.fields.each_with_index.to_h do |field, i|
          [ref(i), translate(field, i, values[field.fetch("id")], from_form: true)]
        end
        { "type" => "submission", "fields" => fields.compact, "evidence_source" => (evidence_source == "consigne" ? "instruction" : evidence_source.presence) }.compact
      end

      def tutor_turn(facts, request, history, previous: nil)
        fields = @support.fields
        choices = options(fields.first, 0).pluck("label") if fields.one?
        request.slice("grade", "target_age", "student_memory").merge(
          "subject" => SUBJECTS.fetch(@task.exercise.curriculum_unit.subject),
          "problem_statement" => problem_statement, "structured_table" => table, "available_choices" => choices.presence,
          "student_answer" => public_answer(facts.fetch(:submitted_answer)),
          "turn_history" => history.last(TurnContext::HISTORY), "app_context" => app_context(facts, history, previous)).compact
      end

      def problem_statement
        body = [statement]
        if @support.fields.many?
          @support.fields.each_with_index do |field, i|
            body << ([field_label(field)] + options(field, i).pluck("label")).join(" · ")
          end
        end
        body.join("\n")
      end

      # The online text tutor needs the same public choices and table as
      # a replay, including units printed beside (not inside) a field.
      def transcript
        parts = [statement, @support.description]
        if (data = table)
          parts << NotebookTable.new(data).text
        end
        @support.fields.each_with_index do |field, i|
          label = field_label(field)
          label = "#{label} · unité affichée #{field["unit"]}" if field["unit"].present?
          parts << [label, *options(field, i).pluck("label")].join(" · ")
        end
        parts.flat_map(&:lines).map(&:strip).compact_blank.uniq.join("\n")
      end

      private

      def public_answer(submitted)
        fields = @support.fields
        fields.map do |field|
          values = Array(submitted[field.fetch("id")]).map { |value| choice_label(value, field) }.join(" · ")
          fields.one? ? values : "#{field_label(field)} : #{values}"
        end.join(" ; ")
      end

      def public_verdicts(verdicts)
        @support.fields.to_h do |field|
          [field_label(field), verdicts.fetch(field.fetch("id")) == "juste" ? "correct" : "incorrect"]
        end
      end

      def app_context(facts, history, previous)
        mode = MODES.fetch(facts.fetch(:mode_attendu))
        guiding = mode == "guide"
        fields = @support.fields
        ctx = { "deterministic_verdict" => VERDICTS.fetch(facts.fetch(:verdict_deterministe)), "expected_mode" => mode,
          "error_number" => facts.fetch(:numero_erreur), "demonstration_threshold" => facts.fetch(:seuil_demonstration) }
        ctx.merge!("previous_approaches" => history.pluck("tutor_message").uniq,
          "available_tools" => guiding ? @support.tools : [],
          "allowed_answers" => guiding ? fields.map { |f| field_info(f) } : [],
          "current_support" => @support.description)
        ctx["previous_support"] = previous if previous
        gestures = @support.gestures
        ctx["observed_actions"] = gestures if gestures.any?
        ctx["required_evidence_source"] = PROOF.keys if guiding && proof?
        ctx["partial_type"] = "mixed_fields" if ctx["deterministic_verdict"] == "partial"
        ctx["field_verdicts"] = public_verdicts(facts.fetch(:field_verdicts)) if fields.many?
        if mode == "demonstrate"
          ctx["visual_steps"] = VisualDemonstration.new(@support).steps
          ctx["current_support"] = "Démonstration de l’exercice, une étape à la fois."
        end
        ctx
      end

      def ref(i) = "c#{i + 1}"
      def proof? = @support.study.phase == "proof"

      def pupil_field(field, i, submission, linked)
        out = field_info(field).merge("ref" => ref(i), "required" => field["required"])
        choices = options(field, i)
        out["choices"] = choices if choices.any?
        if submission
          verdict = submission.field_verdicts&.dig(field["id"])
          out["feedback"] = { "juste" => "Juste", "incorrect" => "À revoir" }[verdict] unless linked
          if linked || verdict == "juste"
            out["selection"] = selected_refs(field, i, submission.submitted_answer[field["id"]])
          end
        end
        out.compact
      end

      # A caption can include a picture description or a number after a letter.
      # Never reverse-lookup an answer by its decorated (or repeated) caption.
      def selected_refs(field, i, answer)
        return answer.to_s if field.fetch("options").empty?

        positions = @task.option_indices(field)
        refs = Array(answer).filter_map do |value|
          index = positions.index(choice_index(field, value))
          choice_ref(i, index) if index
        end
        @task.selection_count(field) ? refs : refs.first
      end

      def choice_index(field, value)
        field["indexing"] == "position_zero" ? value : field.fetch("options").index(value)
      end

      def choice_ref(i, position) = "#{ref(i)}o#{position + 1}"

      # The browser sends the original indices. Sol uses opaque references
      # in display order. Preserve order for ordered lists in both directions.
      def translate(field, i, value, from_form: false)
        return if value.nil?

        multiple = @task.selection_count(field)
        if multiple
          raise StudyFlow::Stale unless value.is_a?(Array) && value.size <= field.fetch("options").size && value.uniq == value
        else
          raise StudyFlow::Stale unless value.is_a?(String) && value.length <= 180
          return value if value.blank? || field.fetch("options").empty?
        end
        mapping = options(field, i).pluck("ref").zip(@task.option_indices(field).map(&:to_s)).to_h
        mapping = mapping.invert if from_form
        translated = Array(value).map { |entry| mapping.fetch(entry) { raise StudyFlow::Stale } }
        multiple ? translated : translated.first
      end

      def statement
        page = @support.notebook_page
        return [page.statement, @support.mark_instruction].compact.join("\n") if @support.worksheet?
        return [@decoding.statement, @support.mark_instruction].compact.join("\n") if @decoding
        if @support.draft
          text = [page.heading, page.context_line, page.question_line]
          if @support.study.phase == "exercise" && @support.view == :split
            text << page.instruction(@support.observations.size)
          end
          return text.compact.join("\n")
        end
        if page
          return page.title unless @support.study.phase == "exercise"

          return [page.title, page.instruction(@support.view, @support.step.positive?)].join("\n")
        end
        text = @task.steps_for(@support.board).flat_map { |s| s.values_at("scene", "prompt") }.compact_blank
        text << @support.visible_letters.join(" → ") if @support.kind == :letters
        text << @task.support.fetch("text") if %i[directions portraits].include?(@support.kind)
        text.join("\n")
      end

      def table
        return if @support.kind == :bundles && @support.view != :split

        data = @task.support
        return unless data&.dig("type") == "tableau"

        { "title" => data.fetch("title"), "columns" => data.fetch("columns"),
          "rows" => data.fetch("rows").map { |row| row.map(&:to_s) } }
      end

      def field_info(field)
        info = { "label" => field_label(field), "type" => FIELD_TYPES.fetch(field.fetch("type")), "unit" => field["unit"] }.compact
        if (count = @task.selection_count(field))
          info.merge!("choice_count" => field.fetch("options").size, "expected_count" => count)
        end
        info
      end

      def field_label(field) = @decoding ? @decoding.field_label(field) : field.fetch("label")
      def choice_label(value, field)
        index = choice_index(field, value)
        index ? display_option(field, index) : value
      end

      def display_option(field, index)
        caption = @task.option_label(field, index)
        @decoding ? @decoding.choice_label(caption, field) : caption
      end

      def options(field, i)
        @task.option_indices(field).map.with_index do |original, j|
          { "ref" => choice_ref(i, j), "label" => display_option(field, original) }
        end
      end
    end
  end
end
