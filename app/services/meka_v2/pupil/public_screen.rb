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
      end

      def pupil(submission)
        fields = @task.fields.map.with_index do |field, i|
          out = field_info(field).merge("ref" => ref(i), "required" => field["required"])
          verdict = submission&.field_verdicts&.dig(field["id"])
          out["feedback"] = { "juste" => "Juste", "incorrect" => "À revoir" }[verdict]
          choices = options(field, i)
          out["choices"] = choices if choices.any?
          if verdict == "juste"
            selected = submission.submitted_answer[field["id"]]
            out["selection"] = if choices.empty?
              selected.to_s
            else
              refs = Array(selected).map { |v| choices.find { |o| o["label"] == v }&.fetch("ref") }
              @task.selection_count(field) ? refs : refs.first
            end
          end
          out.compact
        end
        { "content" => [statement, @support.description].join("\n"),
          "fields" => fields, "actions" => @support.actions, "available_tools" => @support.tools,
          "evidence_sources" => proof? ? PROOF.map { |key, label| { "ref" => key, "label" => label } } : [],
          "structured_table" => table }.compact
      end

      # Convert only references offered by this screen to the indices used
      # by the ordinary Rails form. The same decoder handles both paths.
      def decode(values)
        fields = @task.fields
        raise StudyFlow::Stale unless values.is_a?(Hash) && (values.keys - fields.each_index.map { |i| ref(i) }).empty?

        raw = fields.each_with_index.to_h do |field, i|
          [field.fetch("id"), translate(field, i, values[ref(i)])]
        end
        @task.decode(raw)
      end

      def form_event(values, evidence_source)
        fields = @task.fields.each_with_index.to_h do |field, i|
          [ref(i), translate(field, i, values[field.fetch("id")], from_form: true)]
        end
        { "type" => "submission", "fields" => fields.compact, "evidence_source" => (evidence_source == "consigne" ? "instruction" : evidence_source.presence) }.compact
      end

      def tutor_turn(facts, request, history, previous: nil)
        mode = MODES.fetch(facts.fetch(:mode_attendu))
        guiding = mode == "guide"
        fields = @task.fields
        labels = fields.map { |f| f.fetch("label") }
        answers = fields.map { |f| Array(facts.fetch(:submitted_answer)[f.fetch("id")]).join(" · ") }
        ctx = { "deterministic_verdict" => VERDICTS.fetch(facts.fetch(:verdict_deterministe)), "expected_mode" => mode,
          "error_number" => facts.fetch(:numero_erreur), "demonstration_threshold" => facts.fetch(:seuil_demonstration) }
        ctx.merge!("previous_approaches" => history.pluck("tutor_message").uniq,
          "available_tools" => guiding ? @support.tools : [],
          "allowed_answers" => guiding ? fields.map { |f| field_info(f) } : [],
          "current_support" => @support.description)
        ctx["previous_support"] = previous if previous
        ctx["observed_actions"] = @support.gestures if @support.gestures.any?
        ctx["required_evidence_source"] = PROOF.keys if guiding && proof?
        ctx["partial_type"] = "mixed_fields" if ctx["deterministic_verdict"] == "partial"
        if fields.many?
          ctx["field_verdicts"] = fields.to_h { |f| [f.fetch("label"), facts[:field_verdicts].fetch(f.fetch("id")) == "juste" ? "correct" : "incorrect"] }
        end
        if mode == "demonstrate"
          ctx["visual_steps"] = VisualDemonstration.new(@support).steps
          ctx["current_support"] = "Démonstration de l’exercice, une étape à la fois."
        end

        body = [statement]
        if fields.many?
          fields.each_with_index do |f, i|
            body << ([labels[i]] + options(f, i).pluck("label")).join(" · ")
          end
        end
        choices = options(fields.first, 0).pluck("label") if fields.one?
        request.slice("grade", "target_age", "student_memory").merge(
          "subject" => SUBJECTS.fetch(@task.exercise.curriculum_unit.subject),
          "problem_statement" => body.join("\n"), "structured_table" => table, "available_choices" => choices.presence,
          "student_answer" => fields.one? ? answers.first.to_s : labels.zip(answers).map { |k, v| "#{k} : #{v}" }.join(" ; "),
          "turn_history" => history.last(TurnContext::HISTORY), "app_context" => ctx).compact
      end

      private

      def ref(i) = "c#{i + 1}"
      def proof? = @support.study.phase == "proof"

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
        text = @task.steps_for(@support.board).flat_map { |s| s.values_at("scene", "prompt") }.compact_blank
        text << @support.visible_letters.join(" → ") if @support.kind == :letters
        text << @task.support.fetch("text") if %i[directions portraits].include?(@support.kind)
        text.join("\n")
      end

      def table
        data = @task.support
        return unless data["type"] == "tableau"

        { "title" => data.fetch("title"), "columns" => data.fetch("columns"),
          "rows" => data.fetch("rows").map { |row| row.map(&:to_s) } }
      end

      def field_info(field)
        info = { "label" => field.fetch("label"), "type" => FIELD_TYPES.fetch(field.fetch("type")), "unit" => field["unit"] }.compact
        if (count = @task.selection_count(field))
          info.merge!("choice_count" => field.fetch("options").size, "expected_count" => count)
        end
        info
      end

      def options(field, i)
        @task.option_indices(field).map.with_index do |original, j|
          { "ref" => "#{ref(i)}o#{j + 1}", "label" => @task.option_label(field, original) }
        end
      end
    end
  end
end
