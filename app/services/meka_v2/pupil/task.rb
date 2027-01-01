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
          visible.map { |field| display_field(field) }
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

      def steps = @steps ||= statement.steps
      def support = material.visible
      def decode(values) = AnswerDecoder.new(self).decode(values)
      def weighing? = material.weighing?
      def letter_cases? = %w[R-CI-D04 R-CI-D05].include?(payload["unit"])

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
        if material.card_legend?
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

      # An explicitly empty counting frame is an observation. Neither a
      # missing support nor a zero in the correction establishes emptiness.
      def counting_bowl?
        grid = payload.dig("source", "support")
        grid&.dig("id") == "figure_bol" && grid["type"] == "grille" &&
          exercise.template_payload&.dig("family") == "digit_match" &&
          exercise.lesson.autonomy_contract.dig("support_layout", "tools", "visit", "empty") == "zero"
      end

      def empty_bowl? = counting_bowl? && payload.dig("source", "support", "squares") == []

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
        if letter_cases? && numbered_reading?
          letters = payload.dig("source", "support", "text").split(/\s*·\s*/)
          return "#{value} · #{letters.fetch(index)}" if letters.size == field["options"].size
        end
        if payload["unit"] == "R-CE2-C07"
          ranks = listening&.verse_ranks(field, index)
          return ranks if ranks
        end
        if statement.math && (caption = statement.math.card_caption(field, value))
          return caption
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

      def submission_notice(result, fallback: "Complète ta réponse.", hint_on_missing: false)
        return result[:message] if result[:message].present?
        return fallback unless hint_on_missing || result[:status] == "a_preciser"

        field = fields.find { |item| result.dig(:fields, item.fetch("id")) == result[:status] }
        (field && answer_instruction(field)) || fallback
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

      def data_parameters
        @data_parameters ||= Array(payload.dig("steps", 0, "data", "parameters")).to_h { |entry| entry.values_at("id", "value") }
      end
      alias reading_parameters data_parameters

      def numbered_reading?
        return false unless reading? && fields.one? && %w[choix selection_multiple].include?(fields.first["type"])
        return false unless payload.dig("source", "support", "type") == "texte_partage"
        return false unless Voice.bindings(exercise).empty? || letter_cases?

        options = fields.first.fetch("options")
        options.any? && options.each_with_index.all? { |label, i| label == "Case #{i + 1}" }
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

      private

      def payload = exercise.payload
      def material = @material ||= PublicMaterial.new(self)
      def statement = @statement ||= TaskStatement.new(self, material)

      def display_field(field)
        if payload["unit"] == "R-CP2-F03"
          cue = reading_parameters["instruction_script_#{field['id']}"]
          return field.merge("label" => PrintedDirections.choice(cue)) if cue.present?
        end
        display = AnswerUnits.display(payload["code"], field)
        label = PrintedDirections.choice(display["label"])
        return display.merge("label" => label) if label != display["label"]
        return display unless payload["unit"] == "M-CM1-M11" && display["unit"]

        display.merge("label" => display["label"].delete_suffix(" (#{display['unit']})"))
      end
    end
  end
end
