module MekaV2
  module Pupil
    class TurnContext
      MODES = { demonstration: "DEMONTRER", transmission: "TRANSMETTRE" }.freeze
      VERDICTS = { "juste" => "JUSTE", "partiel" => "PARTIEL", "incorrect" => "FAUX",
        "manquant" => "A_PRECISER", "a_preciser" => "A_PRECISER" }.freeze
      HISTORY = 12

      def initialize(study, task, theme:, support: nil)
        @support = support
        @study, @task, @theme = study, task, theme
        @task = Task.new(task.exercise, study: study) if task.estimation
      end

      def call(answer:, result:, repere:, mode:, threshold:)
        grade = @task.exercise.curriculum_unit.grade_level
        board = @support ? @support.board : pupil_board
        gestures = if @support
          @support.gestures
        elsif SealedReader.exercise_route(@task.exercise)
          board.fetch("observed_moves", [])
        else
          @study.observations.grep(String)
        end
        {
          grade: grade.code, age_cible: "#{grade.age_min}–#{grade.age_max} ans",
          visible_context: visible_context(board), submitted_answer: answer,
          verdict_deterministe: VERDICTS[result[:status]], field_verdicts: result.fetch(:fields, {}),
          numero_erreur: @study.errors_count, seuil_demonstration: threshold,
          mode_attendu: MODES.fetch(mode, "GUIDER"), approches_deja_essayees: @support ? [] : [repere, *gestures].compact.uniq,
          outils_disponibles: @support ? (mode == :hint || mode == :proof ? @support.tools : []) : tools(board), historique_tours: history, gestures: gestures
        }
      end

      private

      def pupil_board
        return ReaderBoard::EMPTY if @task.audio_blocked? || @task.clips.any? || @task.native_board

        @task.board(theme: @theme, moves: @study.observations.grep(String))
      end

      def visible_context(board)
        support = @task.support unless board["statement_only"]
        material = @task.native_board
        table = @task.table_coverage(support) if support&.fetch("type") == "tableau"
        figures = board.fetch("visual_data")
        reading = ReadingTranscript.new(@task) if @task.reading? && @task.exercise.curriculum_unit.grade_level.code == "CI"
        text = @task.steps_for(board).flat_map { |step| step.values }.compact_blank
        text << @task.drawing_note(board)
        text << @task.paper_note
        text.concat(@task.estimation.observations) if @task.estimation
        if @support&.kind == :letters
          text << @support.visible_letters.join(" → ")
        elsif support&.fetch("type") == "texte_partage" && !board["includes_reading_text"]
          text << (reading ? reading.support(support["text"]) : support["text"])
        elsif support&.fetch("type") == "livraison"
          text << "Dessin · #{support['object']} #{support['colour']}"
          text << "#{support['speaker']} dit « #{support['quote']} »."
          text << support["rule"]
        elsif table
          # Text-only tutors cannot infer positions, quantities or relations
          # from pixels, even when the pupil has a fully legible board.
          text << table.description
        end
        text << (@task.empty_bowl? ? "Un bol vide" : grid_text(material&.dig("view")))
        text << @support.description if @support
        figures.each do |figure|
          text << figure["label"]
          text << figure["compass"]
          text.concat(figure.fetch("labels").map(&:last))
        end
        text.concat(board.fetch("reading_alts", []))
        text.concat(@task.reading_cues)
        text.concat(@task.listening.prompts.map(&:last)) if @task.listening
        @task.fields.each_with_index do |field, position|
          text << @task.visible_text(field.fetch("label"))
          text << "#{field['label']} · unité affichée #{field['unit']}" if field["unit"].present?
          text << @task.listening&.questions&.dig(field.fetch("id"), 1)
          vector = @task.vector_material(field, position)
          text << @task.answer_hint(field) if @task.fields.one? || field["type"] == "selection_multiple"
          @task.option_indices(field).each do |index|
            label = vector ? "Carte #{index + 1}" : @task.option_label(field, index)
            text << (reading && !vector ? reading.option(label, field, index) : label)
          end
        end
        text.compact_blank.uniq.join("\n")
      end

      def grid_text(view)
        grid = view&.fetch("support")
        return unless grid&.fetch("type") == "grille"

        rows = grid.fetch("squares").group_by(&:last).sort_by(&:first)
        rows = rows.take(1) if view["tool"] == "follow" && !@study.observations.include?("move")
        occupied = rows.map do |row, cells|
          columns = cells.map { |column, _| column + 1 }.sort
          "ligne #{row + 1} · cases #{columns.join(', ')}"
        end
        [grid["title"], "Grille de #{grid.fetch('columns')} colonnes et #{grid.fetch('rows')} lignes",
          occupied.empty? ? "Aucune case occupée" : occupied.join(" ; ")].compact.join(". ")
      end

      def tools(board)
        material = @task.native_board
        tool = material&.dig("view", "tool")
        [material&.dig("autonomy", "tools", tool), @task.local_tool&.dig(:title), *board.fetch("moves"),
          ("Observer la planche" if material || board.fetch("drawings").any?),
          ("Écouter" if @task.clips.any?)].compact_blank.uniq
      end

      def history
        return [] unless @study.persisted?
        entries = @study.turns.order(turn_index: :desc).limit(HISTORY)
        if @support || @study.resolved_variant
          entries = entries.take_while { |t| t.exercise_id == @study.exercise_id && t.mode_attendu == "GUIDER" }
        end
        entries.reverse.map do |turn|
          turn.attributes.slice("turn_index", "phase", "mode_attendu", "submitted_answer",
            "repere", "verdict_deterministe", "tutor_messages")
        end
      end
    end
  end
end
