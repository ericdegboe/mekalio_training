# frozen_string_literal: true

module MekaV2
  module Pupil
    # Introductory statements aren't observations. Recognise their shape in
    # the public source, independent of the exercise, edition or grade.
    module Evidence
      module_function

      def arrange(table)
        rows = table.fetch("rows")
        return table if rows.empty?

        if rows.size == 3 && rows[1].first == "Premier passage" && rows.first.size == 3
          witness(table, rows)
        elsif rows.last.first == "Message" && table["columns"] == %w[Lieu Matin Soir]
          table.merge("context" => [rows.last.join(" · ")], "rows" => rows[0...-1], "crossing" => true)
        elsif rows.first[1] == "Demande"
          documents(table, rows)
        elsif rows.first[1] == "Question" && rows.first.size == 5
          label = rows.first.values_at(0, 2, 3, 4).join(" · ")
          table.merge("context" => [label], "rows" => rows.drop(1))
        elsif rows.take(2).map(&:first) == %w[Objet Question]
          table.merge("context" => rows.take(2).map { |row| row.join(" · ") }, "rows" => rows.drop(2))
        else
          table
        end
      end

      def witness(table, rows)
        who, place, message = rows.first
        table.merge("context" => ["#{place} · #{who} dit « #{message} »"], "rows" => rows.drop(1))
      end

      def documents(table, rows)
        club, label, request, session = rows.first
        docs = rows.drop(1).map do |name, date, report, signature|
          parts = report.to_s.split(", ").map { |part| part.split(" au ") }
          by_source = parts.to_h { |day, source| [source, day] }
          return table unless by_source.size == 2 && by_source.key?("carnet") && by_source.key?("sondage")

          [name, date, by_source["carnet"], by_source["sondage"], signature]
        end
        table.merge("context" => ["#{club} · #{session}", "#{label} · #{request}"],
          "columns" => ["Source", "Parution", "Jour au carnet", "Jour au sondage", "Repère"], "rows" => docs)
      end
    end
  end
end
