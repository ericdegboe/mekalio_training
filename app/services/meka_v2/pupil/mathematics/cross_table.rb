# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Build the visible double-entry grid from its coordinates. A card has
      # no position in this grid until the pupil decides where it belongs.
      class CrossTable < Table
        def partial = "cross_table"
        def cells = @cells ||= rows.select { |row| row.first == "case" }
        def cards = @cards ||= rows.select { |row| row.first == "carte" }
        def vertical = @vertical ||= cells.group_by { |row| row[2] }.sort.to_h
        def horizontal = @horizontal ||= cells.group_by { |row| row[3] }.sort.to_h
        def feature(group) = group.map { |row| row[4] }.uniq.one? ? group.first[4] : group.first[5]

        def table
          @table ||= NotebookTable.new("columns" => ["", *horizontal.values.map { |group| feature(group) }],
            "rows" => vertical.values.map { |group| [feature(group), *group.sort_by { |row| row[3] }.map(&:second)] })
        end

        def marks(history)
          labels = table.positions.flatten
          labels.concat(cards.map { |row| "Carte #{row[1]}" })
          markings(history, labels, cue: "Touche une carte ou une case.")
        end
      end
    end
  end
end
