# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Project a table of observations as a tally or a cross product. The school
      # data remains unchanged. Only the demonstration can ask for this projection.
      class Tabulation
        def initialize(figure, stage, example)
          @figure, @stage, @example = figure, stage, example
        end

        def table
          return distance if @figure.template == "rouler"
          return order_prices if @figure.template == "choisir_rapport"
          return counts if columns.first == "Titres à placer"
          return crossings if @figure.display == "table.outcomes" && columns.size == 2

          @figure.table
        end

        def series
          return unless columns.last == "Valeur cherchée"

          @figure.rows.map do |label, terms, target|
            [label, terms.split, target.to_s]
          end
        end

        private

        delegate :values, :columns, to: :@figure

        def distance
          speed, duration = values
          hours = @stage == 1 ? [1] : (1..duration.to_i).to_a
          covered = hours.map { |n| n == 1 || @stage == 3 ? n * speed : "?" }
          NotebookTable.new("columns" => ["Temps", *hours.map { |n| "#{n} h" }],
            "rows" => [["Distance (km)", *covered]])
        end

        def order_prices
          quantity, price, target = values
          captions = ["Quantité", "Prix (#{@figure.units.second})"]
          rows = [[quantity, price]]
          if @stage > 1 && @example.answers["direct"] == "Non" && (price % quantity).zero?
            rows << [1, price / quantity]
          end
          rows << [target, @stage == 3 ? @example.answers.fetch("prix") : "?"]
          if @stage == 1
            captions = captions.take(1)
            rows = rows.map { |row| row.take(1) }
          end
          NotebookTable.new("columns" => captions, "rows" => rows)
        end

        def counts
          headings, *events = values.map { |cell| cell.split(" · ") }
          tallies = events.map(&:tally)
          rows = headings.map do |name|
            [name, *tallies.map { |tally| counted(tally.fetch(name, 0)) }]
          end
          NotebookTable.new("columns" => ["Produit", *columns.drop(1)], "rows" => rows)
        end

        def counted(number)
          return number if @stage > 1

          number.zero? ? "—" : "│" * number
        end

        def crossings
          names, options = values.map { |cell| cell.split(" · ") }
          rows = names.map.with_index do |name, line|
            mark = @stage == 3 || (@stage == 2 && line.zero?)
            [name, *Array.new(options.length, mark ? "✓" : "")]
          end
          NotebookTable.new("columns" => [columns.first, *options], "rows" => rows)
        end
      end
    end
  end
end
