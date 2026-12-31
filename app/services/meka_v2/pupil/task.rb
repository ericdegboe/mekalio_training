module MekaV2
  module Pupil
    class Task
      NUMBERED_CARD_DIRECTIONS = [
        "Touche deux cartes.", "Montre deux cartes.", "Touche ses deux places.",
        "Touche le mot avant ce point.", "Retrouve ce morceau sur deux cartes."
      ].freeze
      CERTAINTY = ["C’est certain.", "C’est possible sans être certain.", "C’est impossible."].freeze

      attr_reader :exercise, :estimation

      def initialize(exercise, study: nil)
        @exercise = exercise
        @attempted = study&.errors_count.to_i.positive?
        @estimation = Estimation.for(payload, study) if exercise.respond_to?(:payload) && payload
      end

      def fields
        @fields ||= begin
          original = payload.fetch("interaction").fetch("fields")
          visible = estimation ? estimation.fields(original) : original
          visible.map do |field|
            if payload["unit"] == "R-CP2-F03"
              cue = reading_parameters["instruction_script_#{field['id']}"]
              next field.merge("label" => cue) if cue.present?
            end
            display = AnswerUnits.display(payload["code"], field)
            if payload["unit"] == "M-CM1-M11" && display["unit"]
              display = display.merge("label" => display["label"].delete_suffix(" (#{display['unit']})"))
            end
            display
          end
        end
      end
      def clips = @clips ||= Voice.clips(exercise)
      def local_tool = LocalTool.for(exercise, attempted: @attempted)
      def paper_note = PaperWork.for(exercise)&.note
      def audio_blocked? = Voice.bindings(exercise).size > clips.size
      def reading? = exercise.curriculum_unit.subject == "READ"
      def silent_text? = reading? && exercise.curriculum_unit.channel_policy["target_audio"] == "instructions_only"

      def listening
        return @listening if defined?(@listening)

        @listening = Listening.new(self) if clips.any? && !audio_blocked?
      end

      def answer_format
        return "ouvert_maths" if estimation
        return "qcm_2" if fields.one? && fields.first["type"] == "choix" && fields.first.fetch("options").size == 2
        return "qcm_3_4" if fields.all? { |field| %w[choix selection_multiple ordre passage].include?(field["type"]) }

        "ouvert_maths"
      end

      def steps
        @steps ||= payload.fetch("steps").map do |step|
          visible = step.slice("scene", "prompt").transform_values { |value| visible_text(value) }
          next estimation.statement(visible) if estimation
          if code.start_with?("M-CE1-C01-")
            visible["scene"] = payload.dig("source", "support", "rows").flatten.join(" + ")
          end
          if code.match?(/\AM-CE1-C06-GROUPER[12]\z/)
            product = payload.dig("source", "support", "rows", 0).join(" × ")
            visible["scene"] = "#{product}. #{visible['scene']}"
          end
          visible["prompt"] = form_prompt(visible["prompt"]) if visible["prompt"].present?
          visible["scene"] = result_heading if result_heading
          visible.delete("scene") if reading? && visible["scene"].to_s.squish.match?(/\AÀ toi\.?\z/)
          visible
        end
      end

      # Share the same support and description between the page and tutor.
      # A missing preview must not leave a question about an invisible model.
      def board(theme:, moves: [])
        projected = ReaderBoard.new(exercise, theme: theme, moves: moves).call
        return projected unless reading? && exercise.template_engine == "read_material"
        return projected if projected["document"] || clips.any? || audio_blocked?

        if projected.fetch("drawings").empty? && (document = ReaderBoard.document(exercise))
          return document
        end
        figure = ReadingFigure.build(exercise.curriculum_unit.code, reading_parameters)
        return projected unless figure

        description = ReadingFigure.transcript(figure)
        if projected.fetch("drawings").empty?
          projected.merge("reading_figure" => figure, "reading_alts" => [description])
        elsif projected.fetch("drawings").one? && projected["includes_reading_text"]
          projected.merge("reading_alts" => [[support&.dig("text"), description].compact_blank.join("\n")])
        else
          projected
        end
      end

      # Use the same wording in the spoken statement and in TurnContext.
      # When the drawing is missing the table can still be used on paper.
      def steps_for(board)
        return steps if board.fetch("drawings").any?

        case payload["unit"]
        when "M-CM2-G01"
          steps.map { |step| step.merge("prompt" => step["prompt"].sub("Sur le quadrillage à l’écran", "Sur du papier quadrillé")) }
        when "M-CM2-G06"
          steps.map { |step| step.merge("prompt" => step["prompt"].sub("sur le quadrillage", "sur du papier quadrillé")) }
        else
          steps
        end
      end

      def drawing_note(board)
        if board.fetch("drawings").any?
          return "Colorie les bandes, puis réponds sous le dessin." if %w[M-CM1-N03 M-CM1-N04].include?(payload["unit"])
          if payload["unit"] == "M-CM1-M11" && payload.dig("source", "support", "rows", 0, 0) == "Premier trajet"
            return "Avant de grouper les secondes ou les minutes, vérifie que tu en as au moins 60."
          end
          return
        end

        case payload["unit"]
        when "M-CM1-N03", "M-CM1-N04", "M-CM1-C10"
          "Dessine les bandes sur papier pour faire tes essais."
        when "M-CP2-C09", "M-CP2-C10"
          "Dessine les paniers sur papier. Ajoute un objet dans chaque panier à chaque tour."
        when "M-CM1-C06"
          "Sur papier, trace un tableau de numération pour déplacer les chiffres."
        when "M-CE1-G02", "M-CE2-G02", "M-CE2-G05", "M-CM1-G03"
          "Fais le tracé sur papier avec tes instruments."
        when "M-CE2-N08"
          "Trace la droite graduée sur papier." unless local_tool
        when "M-CM2-G08"
          "Sur papier quadrillé, trace le graphique à partir du tableau."
        end
      end

      # Some CI riddles are attached to individual fields. Keep them in
      # display order in the statement, without repeating the question.
      def phoneme_layout
        return @phoneme_layout if defined?(@phoneme_layout)

        @phoneme_layout = PhonemeLayout.for(exercise) if listening
      end

      def reading_cues
        return [] unless reading?
        return [] if phoneme_layout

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
        # The base selector is for trials. The graded length goes here.
        return "Écris ici la longueur que tu as trouvée." if payload["unit"] == "M-CM2-G14" && field["id"] == "limite"

        if numbered_reading?
          return field["type"] == "choix" ? "Choisis le numéro de la case." : "Coche les #{selection_count(field)} numéros."
        end
        if payload["unit"] == "R-CE1-C09" && listening
          return "Écoute chaque proposition, puis choisis ta réponse."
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
        return if estimation || LocalTool.calculator_choices(exercise)

        data = payload.dig("source", "support")
        return unless data
        return if data["title"] == "À écouter" && listening
        case data["type"]
        when "texte_partage"
          return if card_legend?

          text = visible_text(data["text"])
          if payload["unit"] == "R-CE2-T02"
            table = ReadingFigure.workshop_table(reading_parameters)
            lines = [table["columns"], *table["rows"]].map { |row| row.join(" · ") }
            return table if [table["title"], *lines].join("\n") == text
          end
          text = text.lines.drop(1).join if result_heading
          data.slice("type", "title").merge("text" => text)
        when "tableau"
          if data["columns"] == ["Total à partager", "Écart fixe", "Groupe le mieux servi", "Objets"] &&
              exercise.curriculum_unit.code == "M-CM2-P02"
            return data.slice("type", "title").merge("columns" => data["columns"].values_at(0, 1, 3),
              "rows" => data["rows"].map { |row| row.values_at(0, 1, 3) })
          end
          if exercise.curriculum_unit.code == "M-CM2-G08" && data["columns"].first == "Valeur du pas vertical"
            columns = data["columns"].zip(data["units"]).map { |title, unit| unit ? title : "#{title} · pas" }
            return data.slice("type", "title", "rows", "units").merge("columns" => columns)
          end
          # For a weighing task these counts describe the *finished*
          # balance. The SVG already describes its live state, even to
          # a screen reader. Keep the weights supplied in the kilo tasks.
          return if weighing?

          # The source columns classify the evidence. The child must do
          # that classification from the picture, quotation and rule.
          if data["columns"] == ["Ce que je vois", "Parole entendue", "Règle connue"] &&
              exercise.curriculum_unit.code == "CT-CM1-O01"
            observation, quote, rule = data.fetch("rows").sole
            object, colour = observation.delete_prefix("Le ").split(" est ", 2)
            return { "type" => "livraison", "object" => object, "colour" => colour,
              "speaker" => data.fetch("title").delete_prefix("Une livraison avec "), "quote" => quote, "rule" => rule }
          end
          table = data.slice("type", "title", "rows", "columns", "units")
          return Evidence.arrange(exercise.curriculum_unit.code, table) if exercise.curriculum_unit.subject == "CT"

          table
        end
      end

      def weighing?
        payload["code"].to_s.start_with?("M-CE1-M04-") &&
          payload.dig("source", "support", "columns", 0).to_s.end_with?(" à l’équilibre")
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

      # Keep the original index (including for position_zero and audio slots)
      # when the visual order differs from the signed order.
      def option_indices(field)
        options = field.fetch("options")
        indices = options.each_index.to_a
        if %w[R-CE1-L02 R-CE1-L05].include?(payload["unit"]) && options.all? { |v| v.match?(/\ALigne \d+\z/) }
          return indices.sort_by { |i| options[i].split.last.to_i }
        end
        if exercise.curriculum_unit.code == "CT-CE2-L03" && options.sort == CERTAINTY.sort
          return indices.sort_by { |i| CERTAINTY.index(options[i]) }
        end
        indices
      end

      def option_label(field, index)
        value = field.fetch("options").fetch(index)
        return estimation.option(value) if estimation
        if field["id"] == "touches" && (choices = LocalTool.calculator_choices(exercise))
          return "#{value} · #{choices.fetch(value)}"
        end
        if %w[R-CI-D04 R-CI-D05].include?(payload["unit"]) && numbered_reading?
          letters = payload.dig("source", "support", "text").split(/\s*·\s*/)
          return "#{value} · #{letters.fetch(index)}" if letters.size == field["options"].size
        end
        if payload["unit"] == "R-CE2-C07"
          ranks = listening&.verse_ranks(field, index)
          return ranks if ranks
        end
        if code == "M-CE2-N02-COMPARER2" && field["id"] == "carte"
          number = payload.dig("source", "support", "rows", 0, %w[A B].index(value))
          return "#{value} · #{number.to_s.gsub(/(?<=\d)(?=(?:\d{3})+\z)/, ' ')}"
        end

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
      def code = exercise.code.to_s

      def result_heading
        return unless code.match?(/\AR-CM2-T09-E0[1235]\z/)

        payload.dig("source", "support", "text").lines.first.strip
      end

      def form_prompt(prompt)
        if reading?
          if numbered_reading?
            if %w[R-CI-D04 R-CI-D05].include?(payload["unit"])
              return fields.first["type"] == "choix" ? "Choisis la case de la lettre qui va avec ce son." :
                "Coche les cases des lettres qui vont avec ce son."
            end
            return prompt.sub(/\ATouche /, "Repère ").sub("les deux cartes qui montrent ce mot", "les deux écritures de ce mot")
              .sub("ce mot sur deux cartes", "les deux écritures de ce mot")
          end
          return prompt.sub(/\ARelie /, "Associe ") if fields.many? && fields.all? { |field| field["type"] == "choix" }

          return prompt
        end

        case code
        when /\AM-CE1-C02-VERIFIER/
          return "#{prompt} La case □ représente le résultat que tu as trouvé."
        when "M-CE2-N01-ECRIRE1"
          return "Choisis les trois étiquettes dans l’ordre pour écrire ce nombre en lettres."
        when "M-CE2-N02-COMPARER2"
          return prompt.sub("Quel nombre est le plus grand", "Quelle carte porte le plus grand nombre")
        when /\AM-CE2-M01-SYMBOLE/
          return prompt.delete_suffix(" Vérifie dans le tableau.")
        when /\AM-CP2-C(?:09|10)-/
          return "Un tour, c’est un objet dans chaque panier. #{prompt}"
        when /\AM-CE2-N08-(POINT|TRAVERSER)/
          return "#{prompt} Le premier trait compte pour zéro pas. Seul le nombre écrit est vérifié."
        when /\AM-CM1-C04-ECRIRE/
          return prompt.sub("Place les parenthèses autour du groupe A ou B", "Choisis le groupe A ou B à mettre entre parenthèses")
        when /\AM-CM2-G01-/
          method = code.end_with?("SOMMET2") ? "Sur papier" : "Sur le quadrillage à l’écran"
          return "#{method}, #{prompt.sub(/\A./, &:downcase)} Seules tes réponses sont vérifiées."
        when /\AM-CM2-G06-/
          return "#{prompt} Place tes points sur le quadrillage avant de tracer les trajets."
        when /\AM-CM2-G08-/
          support = payload.dig("source", "support")
          return "Un pas vertical vaut #{support.dig('rows', 0, 0)} #{support.dig('units', 0)}. #{prompt}"
        end

        return prompt unless fields.one?

        field = fields.first
        if field["type"] == "entier" && prompt == "Pose le calcul et trouve le résultat."
          "Pose le calcul, puis écris le résultat dans la case."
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
        return false unless payload.dig("source", "support", "type") == "texte_partage"
        return false unless Voice.bindings(exercise).empty? || %w[R-CI-D04 R-CI-D05].include?(payload["unit"])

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
