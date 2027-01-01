# frozen_string_literal: true

module MekaV2
  module Pupil
    # A rectangular table is shared by the paper, the tutor and examples.
    # No grouping or sorting of the source rows is allowed.
    class NotebookTable
      attr_reader :title, :columns, :rows, :context

      def initialize(source)
        @title = source["title"]
        @context = Array(source["context"]).compact_blank
        @columns = source.fetch("columns").map { |heading| Array(heading).join(" · ") }
        @columns.unshift(source["label"]) if source["label"].present?
        @rows = source.fetch("rows").map { |row| row.map(&:to_s) }
      end

      def valid? = rows.any? && columns.any? && rows.all? { |row| row.size == columns.size }
      def text = [title, *context, columns.join(" · "), *rows.map { |row| row.join(" · ") }].compact_blank.join("\n")

      def positions
        rows.map.with_index(1) do |row, i|
          row.map.with_index { |value, j| "Ligne #{i}, #{columns.fetch(j)} · #{value}" }
        end
      end
    end
  end
end
