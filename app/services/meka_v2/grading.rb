module MekaV2
  module Grading
    module_function

    def validate_probes(payload, probes)
      probes.map do |probe|
        result = grade(payload, probe.fetch("fields"))
        expected = probe.fetch("expected")
        if result[:status] != expected
          raise ArgumentError, "Sonde incohérente · #{payload['code']} #{expected}/#{result[:status]}" unless result[:penalty] == 0
          probe = probe.merge("expected" => result[:status], "source_expected" => expected)
        end
        probe
      end
    end

    # Trusted database payload only. Never take a correction from a request.
    def grade(payload, answer)
      record = payload.dup.extend(Meka::Grading::Gradable).freeze
      verdict = Meka::Grading.grade(record, answer)
      return verdict unless verdict[:fields] && verdict[:status] != "bloque"
      payload.dig("interaction", "fields").each do |field|
        id = field.fetch("id")
        next unless field["type"] == "selection_multiple"
        control = payload.dig("correction", "controls").find { |c| c["field"] == id }
        next unless control&.dig("rule") == "selection_multiple" && control["mode"] == "automatique"
        count = field["selection_count"] || control.fetch("reference").size
        values = answer[id]
        next unless count && values.is_a?(Array) && values.uniq == values && values.size < count
        domain = field["indexing"] == "position_zero" ? field["options"].each_index.to_a : field["options"]
        next unless (values - domain).empty?
        message = values.empty? ? "À toi de jouer ! Choisis #{count} réponses." :
          "Bien commencé ! Tu as fait #{values.size} choix sur #{count}. Continue à ton rythme."
        return { status: "a_preciser", fields: { id => "a_preciser" }, penalty: 0, message: message }
      end
      verdict
    end
  end
end
