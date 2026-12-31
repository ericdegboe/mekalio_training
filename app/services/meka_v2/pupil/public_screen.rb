# frozen_string_literal: true

module MekaV2
  module Pupil
    # Only the public material of the current exercise is projected. The
    # teacher sees the same statement and options as the pupil, with no
    # reader coordinates, private ids or answer controls.
    class PublicScreen
      PROOF = { "consigne" => "Dans ce que la consigne demande", "support" => "Dans ce que je vois ou j’entends" }.freeze
      SUBJECTS = { "MATH" => "maths", "READ" => "lecture", "CT" => "critique" }.freeze

      def initialize(support)
        @support = support
        @task = support.task
      end

      def pupil(submission)
        fields = @task.fields.map.with_index do |field, i|
          out = field_info(field).merge("ref" => ref(i), "obligatoire" => field["required"])
          verdict = submission&.field_verdicts&.dig(field["id"])
          out["retour"] = { "juste" => "Juste", "incorrect" => "À revoir" }[verdict]
          choices = options(field, i)
          out["choix"] = choices if choices.any?
          if verdict == "juste"
            selected = submission.submitted_answer[field["id"]]
            out["selection"] = if choices.empty?
              selected.to_s
            else
              refs = Array(selected).map { |v| choices.find { |o| o["libelle"] == v }&.fetch("ref") }
              @task.selection_count(field) ? refs : refs.first
            end
          end
          out.compact
        end
        { "contenu" => [statement, @support.description].join("\n"),
          "champs" => fields, "actions" => @support.actions, "outils_disponibles" => @support.tools,
          "reperes" => proof? ? PROOF.map { |key, label| { "ref" => key, "libelle" => label } } : [],
          "tableau_structure" => table }.compact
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

      def form_event(values, repere)
        fields = @task.fields.each_with_index.to_h do |field, i|
          [ref(i), translate(field, i, values[field.fetch("id")], from_form: true)]
        end
        { "type" => "soumission", "champs" => fields.compact, "repere" => repere.presence }.compact
      end

      def tour(facts, request, history, previous: nil)
        mode = facts.fetch(:mode_attendu)
        guiding = mode == "GUIDER"
        fields = @task.fields
        labels = fields.map { |f| f.fetch("label") }
        answers = fields.map { |f| Array(facts.fetch(:submitted_answer)[f.fetch("id")]).join(" · ") }
        ctx = facts.slice(:verdict_deterministe, :mode_attendu, :numero_erreur, :seuil_demonstration).stringify_keys
        ctx.merge!("approches_deja_essayees" => history.pluck("message_tuteur").uniq,
          "outils_disponibles" => guiding ? @support.tools : [],
          "reponses_autorisees" => guiding ? fields.map { |f| field_info(f) } : [],
          "support_actuel" => @support.description)
        ctx["support_precedent"] = previous if previous
        ctx["gestes_observes"] = @support.gestures if @support.gestures.any?
        ctx["repere_requis"] = PROOF.keys if guiding && proof?
        ctx["type_partiel"] = "champs_mixtes" if ctx["verdict_deterministe"] == "PARTIEL"
        if fields.many?
          ctx["field_verdicts"] = fields.to_h { |f| [f.fetch("label"), facts[:field_verdicts].fetch(f.fetch("id"))] }
        end
        if mode == "DEMONTRER"
          ctx["etapes_visuelles"] = VisualDemonstration.new(@support).steps
          ctx["support_actuel"] = "Démonstration de l’exercice, une étape à la fois."
        end

        body = [statement]
        if fields.many?
          fields.each_with_index do |f, i|
            body << ([labels[i]] + options(f, i).pluck("libelle")).join(" · ")
          end
        end
        choices = options(fields.first, 0).pluck("libelle") if fields.one?
        request.slice("classe", "age_cible", "memoire_enfant").merge(
          "matiere" => SUBJECTS.fetch(@task.exercise.curriculum_unit.subject),
          "enonce" => body.join("\n"), "tableau_structure" => table, "choix_disponibles" => choices.presence,
          "reponse_eleve" => fields.one? ? answers.first.to_s : labels.zip(answers).map { |k, v| "#{k} : #{v}" }.join(" ; "),
          "historique_tours" => history.last(TurnContext::HISTORY), "contexte_app" => ctx).compact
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

        { "titre" => data.fetch("title"), "colonnes" => data.fetch("columns"),
          "lignes" => data.fetch("rows").map { |row| row.map(&:to_s) } }
      end

      def field_info(field)
        info = { "libelle" => field.fetch("label"), "type" => field.fetch("type"), "unite" => field["unit"] }.compact
        if (count = @task.selection_count(field))
          info.merge!("nombre_de_choix" => field.fetch("options").size, "nombre_attendu" => count)
        end
        info
      end

      def options(field, i)
        @task.option_indices(field).map.with_index do |original, j|
          { "ref" => "#{ref(i)}o#{j + 1}", "libelle" => @task.option_label(field, original) }
        end
      end
    end
  end
end
