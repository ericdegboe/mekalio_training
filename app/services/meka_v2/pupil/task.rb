module MekaV2
  module Pupil
    class Task
      attr_reader :exercise

      def initialize(exercise)
        @exercise = exercise
      end

      def fields = payload.fetch("interaction").fetch("fields")
      def clips = @clips ||= Voice.clips(exercise)
      def audio_blocked? = Voice.bindings(exercise).size > clips.size
      def reading? = exercise.curriculum_unit.subject == "READ"
      def silent_text? = reading? && exercise.curriculum_unit.channel_policy["target_audio"] == "instructions_only"

      def listening
        return @listening if defined?(@listening)

        @listening = Listening.new(self) if clips.any? && !audio_blocked?
      end

      def answer_format
        return "qcm_2" if fields.one? && fields.first["type"] == "choix" && fields.first.fetch("options").size == 2
        return "qcm_3_4" if fields.all? { |field| %w[choix selection_multiple ordre passage].include?(field["type"]) }

        "ouvert_maths"
      end

      def steps
        @steps ||= payload.fetch("steps").map do |step|
          visible = step.slice("scene", "prompt").transform_values { |value| visible_text(value) }
          scene = visible["scene"].to_s.squish
          visible.delete("scene") if reading? && (scene == "À toi" || (scene == "À toi." && clips.any?))
          visible
        end
      end

      # Some CI riddles are attached to individual fields. Keep them in
      # display order in the statement, without repeating the question.
      def reading_cues
        return [] unless reading?

        params = Array(payload.dig("steps", 0, "data", "parameters")).to_h { |p| p.values_at("id", "value") }
        scripts = ["instruction_script", *fields.map { |field| "instruction_script_#{field.fetch('id')}" }]
        known = (steps.flat_map(&:values) + fields.map { |field| field["label"] }).map { |text| text.to_s.squish }.to_set
        scripts.filter_map do |key|
          text = visible_text(params[key]).squish
          next if text.blank? || known.include?(text)

          text.split(/(?<=[.?!])\s+/).select { |sentence| known.add?(sentence) }.join(" ").presence
        end
      end

      def answer_hint(field)
        case field["type"]
        when "selection_multiple" then "Coche #{selection_count(field)} réponses."
        when "ordre", "passage" then "Du premier au dernier."
        when "decimal" then "Utilise une virgule si nécessaire."
        when "fraction"
          parts = []
          parts << "Simplifie la fraction au maximum." if field["irreducible"]
          parts << "Pour un entier, laisse la case du bas vide." if whole_number_fraction?(field)
          parts.join(" ").presence
        end
      end

      def support
        data = payload.dig("source", "support")
        return unless data
        return if data["title"] == "À écouter" && listening
        case data["type"]
        when "texte_partage" then data.slice("type", "title").merge("text" => visible_text(data["text"]))
        when "tableau" then data.slice("type", "title", "rows", "columns", "units")
        end
      end

      def native_board
        return if reading? || SealedReader.exercise_route(exercise)

        VisualMaterial.board(exercise)
      end

      def table_coverage(table)
        TableCoverage.new(table, exercise: exercise, steps: steps)
      end

      def tiles(field)
        projection = exercise.vision_sheet
        return unless reading? && projection.is_a?(Hash) && projection.fetch("scenes", {}).key?(field.fetch("id"))

        material = VisualMaterial.reading(projection, field)
        material["tiles"] = material.fetch("tiles").map do |tile|
          tile["kind"] == "audio" ? tile.slice("kind", "slot") : tile
        end
        material
      end

      def vector_material(field, index)
        return unless reading?

        params = Array(payload.dig("steps", 0, "data", "parameters")).to_h { |entry| entry.values_at("id", "value") }
        return unless params["view_box"] && (params.key?("path_1_1") || params.key?("baseline"))

        VisualMaterial.reading_paths(params, field: field, row: index + 1)
      rescue KeyError
        nil
      end

      def option_label(field, index)
        value = field.fetch("options").fetch(index)
        visible_text(value).presence || "Choix #{index + 1}"
      end

      def selection_count(field)
        case field["type"]
        when "ordre" then field.fetch("options").size
        when "passage", "selection_multiple"
          control = payload.dig("correction", "controls").find { |row| row["field"] == field.fetch("id") }
          field["selection_count"] || field["expected_count"] || control.fetch("reference").length
        end
      end

      def whole_number_fraction?(field)
        field["type"] == "fraction" && steps.any? { |step| step["prompt"].to_s.match?(/nombre entier ou en fraction/i) }
      end

      def answer_instruction(field, cards: false)
        case field["type"]
        when "choix" then cards ? "Choisis une carte." : "Choisis une réponse."
        when "selection_multiple" then "Coche #{selection_count(field)} #{cards ? 'cartes' : 'réponses'}."
        when "ordre" then "Choisis les éléments dans l’ordre, du premier au dernier."
        when "passage" then "Choisis #{selection_count(field)} étiquettes dans l’ordre."
        when "entier" then "Écris le nombre en chiffres, sans virgule."
        when "decimal" then "Écris le nombre en chiffres. Utilise une virgule si nécessaire."
        when "pliage_cube" then "Indique la colonne, puis la ligne. Commence à compter à zéro."
        when "fraction"
          hint = "Écris le numérateur en haut et le dénominateur en bas."
          hint += " Simplifie la fraction au maximum." if field["irreducible"]
          hint += " Pour un nombre entier, remplis seulement la case du haut." if whole_number_fraction?(field)
          hint
        else "Écris ta réponse dans la case."
        end
      end

      def invalid_choice_count(answer)
        fields.find do |field|
          field["type"] == "selection_multiple" && answer.fetch(field.fetch("id"), []).size > selection_count(field)
        end
      end

      def decode(values)
        fields.to_h do |field|
          raw = values[field.fetch("id")]
          options = field.fetch("options")
          value = if %w[ordre selection_multiple passage].include?(field["type"])
            Array(raw).take(options.length).filter_map { |entry| option_value(field, entry) }
          elsif field["type"] == "pliage_cube"
            Array(raw).take(2).filter_map { |entry| number(entry) }
          elsif options.present?
            option_value(field, raw)
          elsif field["type"] == "fraction"
            fraction_value(field, raw)
          elsif raw.is_a?(String)
            raw.first(180)
          end
          [field.fetch("id"), value]
        end
      end

      private

      def payload = exercise.payload

      def fraction_value(field, input)
        if input.is_a?(String)
          value = input.first(180)
          return "#{value.strip}/1" if whole_number_fraction?(field) && integer_text?(value.strip)
          return value
        end
        return unless input.is_a?(Hash)

        numerator, denominator = input.values_at("numerator", "denominator")
        return unless numerator.is_a?(String) && numerator.present? && denominator.is_a?(String)

        numerator = numerator.strip
        denominator = denominator.strip
        denominator = "1" if denominator.empty? && whole_number_fraction?(field) && integer_text?(numerator)
        return if denominator.empty?

        value = "#{numerator}/#{denominator.sub(/\A0+(?=\d)/, '')}"
        value if value.size <= 96
      end

      def integer_text?(text) = text.match?(/\A[+−-]?\d+\z/)

      def number(value)
        Integer(value, 10, exception: false) if value.is_a?(String) && value.length <= 4
      end

      def option_value(field, value)
        options = field.fetch("options")
        index = number(value)
        return unless index&.between?(0, options.length - 1)

        field["indexing"] == "position_zero" ? index : options[index]
      end

      def visible_text(value)
        text = value.to_s
        return text unless reading? && clips.any?
        clips.each do |clip|
          next if clip["transcript_visible"] == true
          spoken = Voice.transcript(clip).to_s
          return "" if text.strip.casecmp?(spoken.strip)
          text = text.gsub(/(?<!\p{L})#{Regexp.escape(spoken)}(?!\p{L})/i, "") if spoken.length >= 3
        end
        text.strip
      end

      public :visible_text
    end
  end
end
