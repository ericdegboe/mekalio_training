module MekaV2
  module Pupil
    # Source statements are not observations in the following table.
    # Keep the same presentation for a practice sheet and a guided example.
    module Evidence
      module_function

      def arrange(code, table)
        rows = table.fetch("rows")
        case code
        when "CT-CE1-A01"
          return table unless rows.size == 3 && rows[1][0] == "Premier passage"

          who, place, message = rows.first
          table.merge("context" => ["#{place} · #{who} dit « #{message} »"], "rows" => rows.drop(1))
        when "CT-CE1-O02"
          return table unless rows.last.first == "Message"

          table.merge("context" => [rows.last.join(" · ")], "rows" => rows[0...-1], "crossing" => true)
        when "CT-CM1-A03"
          return table unless rows.first[1] == "Demande"

          club, label, request, session = rows.first
          docs = rows.drop(1).map do |name, date, report, signature|
            parts = report.split(", ").map { |part| part.split(" au ") }
            by_source = parts.to_h { |day, source| [source, day] }
            return table unless by_source.size == 2 && by_source.key?("carnet") && by_source.key?("sondage")

            [name, date, by_source["carnet"], by_source["sondage"], signature]
          end
          table.merge("context" => ["#{club} · #{session}", "#{label} · #{request}"],
            "columns" => ["Source", "Parution", "Jour au carnet", "Jour au sondage", "Repère"], "rows" => docs)
        when "CT-CM1-A04"
          return table unless rows.first[1] == "Question"

          title, _, group, day, request = rows.first
          table.merge("context" => [[title, group, day, request].join(" · ")], "rows" => rows.drop(1))
        when "CT-CM1-I01"
          return table unless rows.take(2).map(&:first) == %w[Objet Question]

          table.merge("context" => rows.take(2).map { |row| row.join(" · ") }, "rows" => rows.drop(2))
        else
          table
        end
      end
    end
  end
end
