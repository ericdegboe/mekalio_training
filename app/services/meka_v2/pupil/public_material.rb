# frozen_string_literal: true

module MekaV2
  module Pupil
    # Only public parts of a source document reach either reader.
    # A hidden state (a balanced scale or a classification) isn't a material.
    class PublicMaterial
      def initialize(task)
        @task = task
        @exercise = task.exercise
        @unit = @exercise.curriculum_unit
        @source = @exercise.payload.dig("source", "support")
      end

      def visible
        return unless @source
        return if @task.estimation || LocalTool.calculator_choices(@exercise)
        return if @source["title"] == "À écouter" && @task.listening

        case @source["type"]
        when "texte_partage" then document unless card_legend?
        when "tableau" then table unless weighing?
        end
      end

      def weighing?
        @unit.code == "M-CE1-M04" && @source&.dig("columns", 0).to_s.end_with?(" à l’équilibre")
      end

      # A numbered report header identifies which record is being queried.
      # Keep it once in the scene. Unnumbered titles belong to the passage.
      def result_heading
        return unless @unit.code == "R-CM2-T09"

        headline = @source&.fetch("text", "").to_s.lines.first.to_s.strip
        headline if headline.match?(/·\s*\d/)
      end

      # Keep gaps inside a word (po□) and numbered cases. Only a legend
      # made entirely of placeholders for existing vector cards is redundant.
      def card_legend?
        return false unless @task.reading? && @task.reading_parameters["path_1_1"]

        lines = @source&.dig("text").to_s.lines
        lines.size == @task.fields.size && @task.fields.each_with_index.all? do |field, index|
          cards = @task.vector_material(field, index)&.fetch("paths")
          cards.present? && cards.all?(&:present?) && lines[index].strip.split(/\s*·\s*/) == Array.new(cards.size, "□")
        end
      end

      private

      def document
        text = @task.visible_text(@source["text"])
        if @unit.code == "R-CE2-T02"
          grid = ReadingFigure.workshop_table(@task.reading_parameters)
          lines = [grid["columns"], *grid["rows"]].map { |row| row.join(" · ") }
          return grid if [grid["title"], *lines].join("\n") == text
        end
        text = text.lines.drop(1).join if result_heading
        @source.slice("type", "title").merge("text" => text)
      end

      def table
        data = @source.slice("type", "title", "rows", "columns", "units")
        columns = data.fetch("columns")
        return distribution if columns == ["Total à partager", "Écart fixe", "Groupe le mieux servi", "Objets"]
        return delivery if columns == ["Ce que je vois", "Parole entendue", "Règle connue"]
        return Evidence.arrange(data) if @unit.subject == "CT"
        return data unless columns.first == "Valeur du pas vertical"

        labels = columns.zip(data.fetch("units")).map { |title, unit| unit ? title : "#{title} · pas" }
        data.merge("columns" => labels)
      end

      def distribution
        @source.slice("type", "title").merge("columns" => @source["columns"].values_at(0, 1, 3),
          "rows" => @source.fetch("rows").map { |row| row.values_at(0, 1, 3) })
      end

      def delivery
        observation, quote, rule = @source.fetch("rows").sole
        object, colour = observation.delete_prefix("Le ").split(" est ", 2)
        { "type" => "livraison", "object" => object, "colour" => colour,
          "speaker" => @source.fetch("title").delete_prefix("Une livraison avec "), "quote" => quote, "rule" => rule }
      end
    end
  end
end
