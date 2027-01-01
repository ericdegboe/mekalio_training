# frozen_string_literal: true

module MekaV2
  module Pupil
    # Project the explanation onto the table actually shown. Match a row
    # before looking for quantities, since other rows may repeat a value.
    class ReadingTableFocus
      attr_reader :row, :columns

      def initialize(table, sentence)
        @sentence = sentence
        @row = table.rows.index { |values| mentions?(values.first) }
        @columns = table.columns.each_index.select do |col|
          next false if col.zero?

          heading = table.columns.fetch(col)
          if row
            mentions?(table.rows.fetch(row).fetch(col)) || named_heading?(heading)
          else
            # A missing period is checked against the headings alone.
            mentions?(heading.split(" · ").last)
          end
        end
      end

      def visible? = columns.any?
      def cell?(i, j) = row == i && columns.include?(j)

      private

      def named_heading?(heading)
        heading.gsub(/\([^)]*\)/, "").split(" · ").all? { |label| mentions?(label.strip) }
      end

      def mentions?(value)
        value.present? && @sentence.match?(/(?<![[:alnum:]])#{Regexp.escape(value)}(?![[:alnum:]])/i)
      end
    end
  end
end
