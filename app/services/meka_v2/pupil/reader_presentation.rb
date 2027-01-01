# frozen_string_literal: true

module MekaV2
  module Pupil
    # The fallback drawing and its spoken description must agree. The same
    # projection serves the reader view, the tutor and the signed workshop.
    class ReaderPresentation
      SETTINGS = YAML.safe_load_file(Rails.root.join("config/meka/reader_supports.yml"), freeze: true)
      INLINE_UNITS = SETTINGS.fetch("inline_boards")
      PAPER = FamilyIndex.build(SETTINGS.fetch("paper").symbolize_keys)
      LISTENING = FamilyIndex.build(SETTINGS.fetch("listening").symbolize_keys)

      def self.inline?(unit) = INLINE_UNITS.include?(unit.code)
      def self.land_area?(unit) = SETTINGS.fetch("land_area").include?(unit&.code)

      def initialize(task)
        @task = task
        @exercise = task.exercise
      end

      def listening_mode = LISTENING[@exercise.curriculum_unit.code]
      def duration_table? = @exercise.payload.dig("source", "support", "columns") == %w[Durée Heures Minutes Secondes]

      def board(theme:, moves: [])
        projected = ReaderBoard.new(@exercise, theme: theme, moves: moves).call
        return projected unless @task.reading? && @exercise.template_engine == "read_material"
        return projected if projected["document"] || @task.clips.any? || @task.audio_blocked?

        if projected.fetch("drawings").empty? && (document = ReaderBoard.document(@exercise))
          return document
        end
        figure = ReadingFigure.build(@exercise.curriculum_unit.code, @task.data_parameters)
        figure ? describe_figure(projected, figure) : projected
      end

      def drawing_note(board)
        tool = PAPER[@exercise.curriculum_unit.code]
        return drawing_instruction(tool) if board.fetch("drawings").any?

        case tool
        when :strips, :coloured_strips then "Dessine les bandes sur papier pour faire tes essais."
        when :baskets then "Dessine les paniers sur papier. Ajoute un objet dans chaque panier à chaque tour."
        when :place_values then "Sur papier, trace un tableau de numération pour déplacer les chiffres."
        when :instruments then "Fais le tracé sur papier avec tes instruments."
        when :number_line then "Trace la droite graduée sur papier." unless @task.local_tool
        when :graph then "Sur papier quadrillé, trace le graphique à partir du tableau."
        end
      end

      private

      def describe_figure(projected, figure)
        description = ReadingFigure.transcript(figure)
        drawings = projected.fetch("drawings")
        if drawings.empty?
          projected.merge("reading_figure" => figure, "reading_alts" => [description])
        elsif drawings.one? && projected["includes_reading_text"]
          projected.merge("reading_alts" => [[@task.support&.dig("text"), description].compact_blank.join("\n")])
        else
          projected
        end
      end

      def drawing_instruction(tool)
        return "Colorie les bandes, puis réponds sous le dessin." if tool == :coloured_strips
        return unless duration_table?
        return unless @exercise.payload.dig("source", "support", "rows", 0, 0) == "Premier trajet"

        "Avant de grouper les secondes ou les minutes, vérifie que tu en as au moins 60."
      end
    end
  end
end
