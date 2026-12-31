# frozen_string_literal: true

module MekaV2
  module Pupil
    # These six documentary tasks have flat page previews, including
    # response options. Build just the documents from the public fields
    # of the current instance, in the author's order.
    module ReadingDocument
      CODES = %w[R-CM1-T02 R-CM1-T03 R-CM1-T07 R-CM2-T02 R-CM2-T04 R-CM2-T08].freeze
      module_function

      def build(code, data)
        return unless CODES.include?(code)

        p = data.fetch("parameters").to_h { |entry| entry.values_at("id", "value") }
        case code
        when "R-CM1-T03", "R-CM2-T02"
          period = code == "R-CM1-T03" ? "day" : "period"
          columns = 4.times.map do |i|
            ["#{p.fetch("product_#{i}")} (#{p.fetch("unit_#{i}")})", p.fetch("#{period}_#{i}")]
          end
          rows = (1..4).map { |i| (0..4).map { |j| p.fetch("cell_#{i}_#{j}") } }
          { "title" => p.fetch("table_title"), "label" => p.fetch("cell_0_0"),
            "columns" => columns, "rows" => rows }
        when "R-CM1-T02"
          cards do |i|
            [p.fetch("tool_#{i}"), *2.times.map { |j| "#{p.fetch("term_#{i}_#{j}")} · #{p.fetch("entry_#{i}_#{j}")}" }]
          end
        when "R-CM1-T07"
          cards do |i|
            [p.fetch("cover_#{i}"), "Dos · #{p.fetch("spine_#{i}")}", p.fetch("back_#{i}"),
              "Sommaire · #{p.fetch("chapter_#{i}")} · #{p.fetch("start_#{i}")}",
              "Glossaire · #{p.fetch("glossary_#{i}")}", "#{p.fetch("word_#{i}")} · #{p.fetch("meaning_#{i}")}"]
          end
        when "R-CM2-T04"
          { "title" => p.fetch("index_title"), "cards" => 4.times.map { |i| [p.fetch("term_#{i}"), "Page #{p.fetch("page_#{i}")}"] } }
        when "R-CM2-T08"
          cards { |i| [p.fetch("tag_#{i}"), p.fetch("note_#{i}")] }.merge("title" => p.fetch("note_title"))
        end
      end

      def cards(&block)
        { "cards" => 4.times.map(&block) }
      end

      # Legacy 2C-CM1 sometimes quotes the last cover on the shelf. Only
      # replace that exact line for the named book, while the signed
      # revision and the teacher's original evidence remain unchanged.
      def book_steps(steps, data)
        fields = data.fetch("parameters").to_h { |entry| entry.values_at("id", "value") }
        steps.map do |line|
          slot = 4.times.find do |i|
            line == "La présentation de « #{fields["cover_#{i}"]} » pose la bonne question. #{fields['back_3']}"
          end
          slot ? line.delete_suffix(fields.fetch("back_3")) + fields.fetch("back_#{slot}") : line
        end
      end

      def transcript(document)
        if document["rows"]
          [document["title"], [document["label"], *document["columns"].map { |col| col.join(" · ") }].join(" | "),
            *document["rows"].map { |row| row.join(" | ") }].join("\n")
        else
          [document["title"], *document.fetch("cards").map { |lines| lines.join(" · ") }].compact.join("\n")
        end
      end
    end
  end
end
