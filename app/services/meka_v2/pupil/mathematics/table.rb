# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Table < Figure
        def partial = "table"
        def label = "Voir le tableau"
        def description = "Les données sont disposées en lignes et en colonnes."

        def table
          @table ||= NotebookTable.new("columns" => headings, "rows" => rows.map { |row| row.map { |cell| cell.nil? ? "?" : cell } })
        end

        def marks(history)
          return if material.paper?

          options = if pencil == "cards.order"
            { cue: "Touche les valeurs dans l’ordre que tu choisis.", verb: "Numéroter", mode: :route }
          else
            { cue: "Touche une case pour suivre sa ligne et sa colonne." }
          end
          markings(history, table.positions.flatten, **options)
        end

        private

        def headings
          columns.map.with_index do |column, j|
            unit = units[j]
            next column if unit.blank? || unit == "unités" || column.to_s.include?(unit)

            "#{column} (#{unit})"
          end
        end
      end
    end
  end
end
