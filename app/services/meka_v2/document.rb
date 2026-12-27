module MekaV2
  # Only accepts internal, sealed material. The original compiler is pinned by
  # three external dependency manifests. Keep its source and behaviour intact.
  module Document
    module_function

    def canonical(code)
      code.sub(/\A(CI|CP2|CE1|CE2|CM1|CM2)-(M|R|CT)-/, '\2-\1-')
    end

    def compile(batch)
      alignments = {}
      input = batch.deep_dup
      input.fetch("exercises").each do |row|
        target = row.fetch("target")
        link = target.delete("alignment")
        next unless link
        link["unit"] = canonical(link.fetch("unit"))
        link["prerequisites"] = link.fetch("prerequisites").map { |code| canonical(code) }
        prefix = { "MATH" => "M", "READ" => "R", "CT" => "CT" }.fetch(target.fetch("subject"))
        grade = input.fetch("grade")
        raise ArgumentError, "Classe invalide" unless Meka::Exercise::GRADES.include?(grade)
        raise ArgumentError, "Alignement invalide" unless link["unit"].match?(/\A#{prefix}-#{grade}-[A-Z][0-9]{2}\z/)
        raise ArgumentError, "Prérequis invalide" unless link["prerequisites"].all? do |code|
          code.match?(/\A#{prefix}-(CI|CP2|CE1|CE2|CM1|CM2)-[A-Z][0-9]{2}\z/)
        end
        alignments[row.fetch("id")] = link
      end
      records = {}
      Meka::Document.compile(input).each do |page|
        page.questions.each_value do |question|
          payload = question.fetch(:exercise).grading_record
          code = payload.fetch("code")
          if (link = alignments[code])
            payload.merge!("unit" => link["unit"], "grade" => input["grade"], "prerequisites" => link["prerequisites"])
            payload["source"]["alignment"] = link
          end
          records[code] = payload
        end
      end
      revisions = {}
      resolve = lambda do |code|
        revisions[code] ||= begin
          payload = records.fetch(code)
          payload["source"]["required_revisions"].keys.each do |parent|
            payload["source"]["required_revisions"][parent] = resolve.call(parent)
          end
          Meka::Exercise.digest(payload)
        end
      end
      records.each_key { |code| resolve.call(code) }
      records
    end
  end
end
