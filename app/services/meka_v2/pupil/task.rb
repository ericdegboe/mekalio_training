module MekaV2
  module Pupil
    class Task
      NUMBERED_CARD_DIRECTIONS = [
        "Touche deux cartes.", "Montre deux cartes.", "Touche ses deux places.",
        "Touche le mot avant ce point.", "Retrouve ce morceau sur deux cartes."
      ].freeze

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
          visible["prompt"] = form_prompt(visible["prompt"]) if visible["prompt"].present?
          visible.delete("scene") if reading? && visible["scene"].to_s.squish.match?(/\AÀ toi\.?\z/)
          visible
        end
      end

      # Some CI riddles are attached to individual fields. Keep them in
      # display order in the statement, without repeating the question.
      def reading_cues
        return [] unless reading?

        params = reading_parameters
        scripts = ["instruction_script", *fields.map { |field| "instruction_script_#{field.fetch('id')}" }]
        # For pictogram cards the request itself ("Je veux…") identifies
        # the button. The other scripts only repeat the task above the cards.
        if card_legend?
          return [] unless fields.any? { |field| field["id"] == "action" }

          scripts = [fields.one? ? "instruction_script" : "instruction_script_action"]
        end
        known = (steps.flat_map(&:values) + fields.map { |field| field["label"] }).map { |text| text.to_s.squish }.to_set
        scripts.filter_map do |key|
          text = visible_text(params[key]).squish
          next if text.blank? || known.include?(text)

          # Retain the clue itself. The numbered form tells the child how
          # to select a position, and the words above it are not buttons.
          sentences = text.split(/(?<=[.?!])\s+/)
          sentences -= NUMBERED_CARD_DIRECTIONS if numbered_reading?
          sentences.select { |sentence| known.add?(sentence) }.join(" ").presence
        end
      end

      def answer_hint(field)
        if numbered_reading?
          return field["type"] == "choix" ? "Choisis le numéro de la case." : "Coche les #{selection_count(field)} numéros."
        end

        case field["type"]
        when "entier" then "Écris un chiffre dans la case." if field["label"] == "Chiffre"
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
        when "texte_partage"
          return if card_legend?

          data.slice("type", "title").merge("text" => visible_text(data["text"]))
        when "tableau" then data.slice("type", "title", "rows", "columns", "units")
        end
      end

      # An explicitly empty counting frame is an observation. Neither a
      # missing support nor a zero in the correction establishes emptiness.
      def empty_bowl?
        grid = payload.dig("source", "support")
        grid&.dig("id") == "figure_bol" && grid["type"] == "grille" && grid["squares"] == [] &&
          exercise.template_payload&.dig("family") == "digit_match" &&
          exercise.lesson.autonomy_contract.dig("support_layout", "tools", "visit", "empty") == "zero"
      end

      def native_board
        return if reading? || SealedReader.exercise_route(exercise) || empty_bowl?

        board = VisualMaterial.board(exercise)
        return board unless board&.dig("view", "tool") == "read_words" && fields.all? { |field| field["type"] == "entier" }

        # Supply one instruction to both the drawing and the text tutor.
        # The nested tools in the catalogue projection belong to the lesson.
        board.deep_merge("autonomy" => { "tools" => { "read_words" => "Écris un chiffre pour chaque mot." } })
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

      def letter_models
        return unless reading? && reading_parameters["baseline"] && reading_parameters["view_box"]

        models = VisualMaterial.reading_paths(reading_parameters)
        models if models["paths"].size == fields.size && models["paths"].all?(&:present?)
      rescue KeyError
        nil
      end

      def vector_material(field, index)
        return unless reading?

        params = reading_parameters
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
        return answer_hint(field) if numbered_reading?

        case field["type"]
        when "choix" then cards ? "Choisis une carte." : "Choisis une réponse."
        when "selection_multiple" then "Coche #{selection_count(field)} #{cards ? 'cartes' : 'réponses'}."
        when "ordre" then "Choisis les éléments dans l’ordre, du premier au dernier."
        when "passage" then "Choisis #{selection_count(field)} étiquettes dans l’ordre."
        when "entier" then answer_hint(field) || "Écris le nombre en chiffres, sans virgule."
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

      def form_prompt(prompt)
        if reading?
          if numbered_reading?
            return prompt.sub(/\ATouche /, "Repère ").sub("les deux cartes qui montrent ce mot", "les deux écritures de ce mot")
              .sub("ce mot sur deux cartes", "les deux écritures de ce mot")
          end
          return prompt.sub(/\ARelie /, "Associe ") if fields.many? && fields.all? { |field| field["type"] == "choix" }

          return prompt
        end

        # The pupil works out a written operation off-screen, then fills
        # only the requested result or the two division fields here.
        if fields.map { |field| field["label"] } == ["Quotient", "Reste à la fin"]
          return prompt.sub(/\APose la division\./, "Pose la division au brouillon.")
        end
        return prompt unless fields.one?

        field = fields.first
        if field["type"] == "entier" && prompt == "Pose le calcul et trouve le résultat."
          "Pose le calcul au brouillon, puis écris le résultat dans la case."
        elsif field["type"] == "ordre" && field["options"] == %w[A B C D]
          prompt.sub(/\ATouche les cartes dans l’ordre,/, "Choisis les lettres des cartes dans l’ordre,")
        elsif field["type"] == "passage"
          prompt.sub(/\AÉcris ce nombre en lettres(?: ou choisis les trois étiquettes dans l’ordre)?\.\z/,
            "Choisis les étiquettes dans l’ordre pour écrire ce nombre en lettres.")
        else
          prompt
        end
      end

      def reading_parameters
        @reading_parameters ||= Array(payload.dig("steps", 0, "data", "parameters")).to_h { |entry| entry.values_at("id", "value") }
      end

      def numbered_reading?
        return false unless reading? && fields.one? && %w[choix selection_multiple].include?(fields.first["type"])
        return false unless Voice.bindings(exercise).empty? && payload.dig("source", "support", "type") == "texte_partage"

        options = fields.first.fetch("options")
        options.any? && options.each_with_index.all? { |label, i| label == "Case #{i + 1}" }
      end

      # Keep gaps inside a word (po□) and numbered cases. Only a legend
      # made entirely of placeholders for existing vector cards is redundant.
      def card_legend?
        return false unless reading? && reading_parameters["path_1_1"]

        lines = payload.dig("source", "support", "text").to_s.lines
        lines.size == fields.size && fields.each_with_index.all? do |field, index|
          cards = vector_material(field, index)&.fetch("paths")
          cards.present? && cards.all?(&:present?) && lines[index].strip.split(/\s*·\s*/) == Array.new(cards.size, "□")
        end
      end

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
