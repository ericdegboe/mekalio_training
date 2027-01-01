# frozen_string_literal: true

module MekaV2
  module Pupil
    # In a pair of observations, identical words can occur several times.
    # Focus the source being discussed, not every occurrence of "Oui" or a day.
    class ReasoningExample < WorksheetExample
      def initialize(support)
        @family = support.notebook_page.template
        super
      end

      def cell_clue?(table, row, column, stage)
        return repair_focus?(table.rows.fetch(row), column, stage) if @family == "repair"

        if stage == 1
          @opening_focus ||= opening_focus(table)
          return @opening_focus.include?([row, column])
        end

        mentioned?(table, row, column, stage)
      end

      # Several source cells can describe a single picture. Follow the
      # narrated cue instead of highlighting every shared colour or object.
      def panel_focus(table, row, stage)
        values = table.rows.fetch(row)
        case @family
        when "rhythm"
          motif_focus(table, row, stage)
        when "belongings", "window"
          (stage == 1 ? :caption : :image) if relevant?(values.fetch(1), 1)
        when "twin", "compare", "story"
          :image if relevant?(values.first, stage)
        when "detail"
          :image if relevant?(values.fetch(stage), stage)
        else
          return :caption if cell_clue?(table, row, 0, stage)
          :image if (1...values.size).any? { |col| cell_clue?(table, row, col, stage) }
        end
      end

      private

      # The first half supplies the model. On the next frame, compare
      # just the mismatched positions, even if the same bead occurs elsewhere.
      def repair_focus?(row, column, stage)
        return false unless relevant?(row.first, 1)

        length = (row.size - 1) / 2
        return column <= length if stage == 1
        return false if column.zero?

        counterpart = column > length ? column - length : column + length
        row[column] != row[counterpart]
      end

      def motif_focus(table, row, stage)
        length = @motif_length ||= motif_length(table)
        return unless length

        active = stage == 1 ? row < length : row >= length
        :image if active
      end

      def motif_length(table)
        values = table.rows.map(&:last)
        (1..values.size / 2).find do |length|
          values.each_index.all? { |index| values[index] == values[index % length] }
        end
      end

      # An opening description often reads out the entire document. Start
      # on the named rows and leave the comparison for the next frame.
      def opening_focus(table)
        cells = table.rows.each_index.to_a.product(table.columns.each_index.to_a)
        matches = cells.select { |row, col| mentioned?(table, row, col, 1) }
        return matches if matches.size <= cells.size * 0.7

        labels = matches.select { |_, col| col.zero? } if table.columns.many?
        focus = labels.presence || matches.take(1)
        comparison = cells.select { |row, col| mentioned?(table, row, col, 2) }
        focus == comparison ? [] : focus
      end

      def mentioned?(table, row, column, stage)
        case @family
        when "prediction" then row == (stage == 1 ? 1 : 0)
        when "worlds" then column == stage
        when "discriminate" then question_row?(table.rows[row], stage)
        when "fitness" then document_source?(table, column, stage)
        when "bounds" then vote?(table.rows[row].first, stage)
        else relevant?(table.rows.fetch(row).fetch(column), stage)
        end
      end

      def question_row?(row, stage)
        question = row.first[/\AQuestion \p{L}\./]
        question && steps.fetch(stage - 1).include?(question)
      end

      def document_source?(table, column, stage)
        name = table.columns[column]
        return name == "Parution" if stage == 1

        source = steps.last[/\ble (carnet|sondage)\b/i, 1]
        source && name == "Jour au #{source.downcase}"
      end

      def vote?(name, stage)
        stage == 1 ? %w[Matin Soir].include?(name) : name == "Absents"
      end
    end
  end
end
