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
        return PublicScreen.new(@support).transcript if @support&.notebook_page

        reading = ReadingTranscript.new(@task) if @task.reading? && @task.exercise.curriculum_unit.grade_level.code == "CI"
        text = @task.steps_for(board).flat_map { |step| step.values }.compact_blank
        text << @task.drawing_note(board) << @task.paper_note
        text.concat(@task.estimation.observations) if @task.estimation
        text.concat(material_lines(board, reading))
        text.concat(figure_lines(board))
        text.concat(board.fetch("reading_alts", []))
        text.concat(@task.reading_cues)
        text.concat(@task.listening.prompts.map(&:last)) if @task.listening
        @task.fields.each_with_index { |field, position| text.concat(field_lines(field, position, reading)) }
        text.compact_blank.uniq.join("\n")
      end

      def material_lines(board, reading)
        support = @task.support unless board["statement_only"]
        return [@support.visible_letters.join(" → ")] if @support&.kind == :letters

        case support&.fetch("type")
        when "texte_partage"
          return [] if board["includes_reading_text"]

          [reading ? reading.support(support["text"]) : support["text"]]
        when "livraison"
          ["Dessin · #{support['object']} #{support['colour']}", "#{support['speaker']} dit « #{support['quote']} ».", support["rule"]]
        when "tableau"
          [@task.table_coverage(support)&.description]
        else []
        end
      end

      def figure_lines(board)
        lines = [@task.empty_bowl? ? "Un bol vide" : grid_text(@task.native_board&.dig("view")), @support&.description]
        board.fetch("visual_data").each do |figure|
          lines.push(figure["label"], figure["compass"], *figure.fetch("labels").map(&:last))
        end
        lines
      end

      def field_lines(field, position, reading)
        text = [@task.visible_text(field.fetch("label"))]
        text << "#{field['label']} · unité affichée #{field['unit']}" if field["unit"].present?
        text << @task.listening&.questions&.dig(field.fetch("id"), 1)
        vector = @task.vector_material(field, position)
        text << @task.answer_hint(field) if @task.fields.one? || field["type"] == "selection_multiple"
        @task.option_indices(field).each do |index|
          label = vector ? "Carte #{index + 1}" : @task.option_label(field, index)
          text << (reading && !vector ? reading.option(label, field, index) : label)
        end
        text
      end

      def grid_text(view)
        grid = view&.fetch("support")
        return unless grid&.fetch("type") == "grille"

        first_only = view["tool"] == "follow" && !@study.observations.include?("move")
        text = Mathematics::TokenGrid.new(grid, :whole).description(first_row: first_only)
        [grid["title"], text].compact.join(". ")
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
