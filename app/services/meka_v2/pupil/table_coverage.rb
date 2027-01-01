module MekaV2
  module Pupil
    # The board is the primary support. Only expose a second representation
    # when it supplies information the pupil cannot read from the drawing.
    class TableCoverage
      module LabelText
        private

        def normalize(value)
          value.to_s.unicode_normalize(:nfc).downcase.tr("−’", "-'").gsub(/[[:space:]]+/, " ")
            .gsub(/(?<=\d) (?=\d{3}\b)/, "").strip
        end
      end

      include LabelText

      NATIVE_MATH = %w[digit_words quantity_sign number_order neighbours place_check band_move band_neighbours
        band_compare_order skip_extend skip_inside skip_pair seek_goal find_fact pick_data missing_icon odd_icon repair_copy
        compare_ribbons match_ribbons carry_length order_starts order_ends compare_spans repeat_block next_mark next_pair].freeze
      NATIVE_THINKING = %w[detail compare sort odd rhythm story prediction belongings twin window].freeze
      MEASURE = /(?:(?:da|[khdcm])?(?:g|m[²³]?|l)|km\/h|fcfa|min|h|s|ha|a|ca|°|%)/i
      CP2_SCENES = %w[change order regroup both clarify repair].freeze
      # A location picture does not convey its availability. A plant or a
      # magnifier cannot reliably identify the species or group either.
      WRITTEN_CAPTIONS = ["Information", "Plantation", "Groupe observé"].freeze

      def initialize(table, exercise:, steps:)
        @table = table
        @exercise = exercise
        @statement = steps.flat_map(&:values).compact.join(" ")
        @explicit = @statement.match?(/\btableaux?\b/i)
        @columns = table.fetch("columns")
        @rows = table.fetch("rows")
        @units = table["units"] || []
      end

      def fallback?(material:, figures:)
        if material
          return false if material["subject"] == "CT" && VisualMaterial::CT_DOSSIER_FAMILIES.include?(material["family"])

          # Native boards receive the actual support, including their own
          # interactive grids. Failure to mount restores the source table.
          return true
        end
        return false if figures.empty?
        return true if figures.one? && figures.first["compass"].present?
        if @exercise.curriculum_unit.subject == "CT"
          return figures.all? { |figure| figure["view"] == "scene" } || captions(figures).present?
        end

        return true unless duplicate(material: nil, figures: figures).nil?
        return true if segment_lengths?(figures)

        labels = figures.flat_map { |figure| figure.fetch("labels", []).map(&:last) }.map { |value| normalize(value) }
        words = [normalize(@statement), *labels]
        return false if missing_measure?(words)

        !@explicit || table_drawn?(labels, words)
      end

      def captions(figures)
        return [figures.first["compass"]] if figures.one? && figures.first["compass"].present?

        # The axis numbers of a grid are not segment lengths. A scale
        # factor is not encoded by a drawing of the starting figure either.
        if figures.one? && @rows.one? && @exercise.curriculum_unit.subject == "MATH"
          givens = @columns.each_with_index.filter_map do |column, index|
            value = @rows.first[index]
            next unless value.present?

            case column
            when /\A[A-Z]{2} en carreaux\z/ then "#{column.delete_suffix(" en carreaux")} = #{value} carreaux"
            when "Facteur pour agrandir", "Longueurs à multiplier par" then "Multiplie chaque longueur par #{value}."
            when "Facteur pour réduire", "Longueurs à diviser par" then "Divise chaque longueur par #{value}."
            end
          end
          return [givens.join(" · ")] if givens.any?
        end

        # A short set of side lengths belongs beside the figure. Never
        # transcribe its internal grid coordinates or the answer fields.
        if segment_lengths?(figures)
          values = @columns.each_with_index.map { |name, i| "#{name.delete_prefix('Côté ')} = #{@rows.first[i]} #{@units[i]}" }
          return [values.join(" · ")]
        end

        # A series of individual objects loses its surrounding owner/day
        # labels when extracted from the reader. Retain these below each scene.
        return unless @exercise.curriculum_unit.subject == "CT" && figures.size == @rows.size
        return if figures.empty? || figures.any? { |figure| figure["view"] == "scene" }

        @rows.zip(figures).map do |row, figure|
          description = normalize(figure["label"])
          # A thumbnail that merely illustrates the title of a written dossier
          # says nothing about its facts. Keep the dossier in that case.
          return unless row.drop(1).any? { |cell| cell.present? && description.include?(normalize(cell)) }

          details = row.each_with_index.filter_map do |cell, i|
            cell if i.zero? || WRITTEN_CAPTIONS.include?(@columns[i]) || (cell.present? && !description.include?(normalize(cell)))
          end
          details.compact_blank.join(" · ")
        end
      end

      def duplicate(material:, figures:)
        return if @explicit
        return :native if native?(material)

        projection = Projection.new(@table)
        figures.find_index { |figure| cp2_scene?(figure) || projection.matches?(figure) }
      end

      # Some readers export an empty scratchpad as an image, without its
      # input cells. Drop it only when the statement supplies all the data.
      def redundant_workspace?(board)
        return false if @explicit || @exercise.curriculum_unit.subject != "MATH" || !@rows.one?
        return false unless board.fetch("moves").compact.empty? && board.fetch("visual_data").one?

        labels = board.fetch("visual_data").first.fetch("labels").map(&:last)
        scratchpad = labels.intersect?([
          "Pose les deux nombres.", "Pose le calcul à gauche.", "Pose les deux facteurs.",
          "Aligne les unités à droite.", "La partie cherchée suivra ta réponse.",
          "La longueur de la seconde barre suivra ton prix de vente."
        ])
        values = @rows.first
        statement = normalize(@statement)
        if labels.include?("Classe des milliers") && labels.none? { |item| item.match?(/\d/) }
          return false unless values.first.present? && statement.include?(normalize(values.first))
          return true if @columns == ["Nombre en lettres"]

          return @columns == ["Nombre de départ en lettres", "À ajouter"] &&
            values.last == 1 && statement.include?("ajoute une unité.")
        end
        if labels == %w[Milliards Millions Milliers Unités] ||
            labels.reject { |label| label == "," } == ["Unités entières", "Dixièmes", "Centièmes", "Millièmes"]
          return false unless ["Classes du tableau", "Rangs après la virgule", "Rangs"].include?(@columns.last)

          values = values[0...-1]
        elsif !scratchpad
          return false
        end

        values.present? && values.all? do |value|
          value.present? && statement.match?(/(?<![[:alnum:]])#{Regexp.escape(normalize(value))}(?![[:alnum:]])/)
        end
      end

      def description
        [*@table["context"], @table["title"], *@rows.map do |row|
          row.each_with_index.filter_map do |value, i|
            next if value.blank?

            "#{@columns[i]} : #{[value, @units[i]].compact.join(' ')}"
          end.join(", ")
        end].compact_blank.join(". ")
      end

      private

      def segment_lengths?(figures)
        return false if @explicit || !figures.one? || !@rows.one? || !@columns.size.between?(2, 4)
        return false unless @columns.each_with_index.all? do |column, i|
          column.match?(/\A(?:Côté )?[A-Z]{2}\z/) && @units[i].to_s.match?(/\A[cdm]?m\z/) && @rows.first[i].present?
        end

        missing_measure?([normalize(@statement), *figures.first.fetch("labels", []).map { |label| normalize(label.last) }])
      end

      def missing_measure?(words)
        # Parse each SVG label separately so adjacent values like "2" and
        # "100" never become the number "2 100". Ignore hidden SVG metadata.
        visible = words.flat_map { |word| numbers(word) }.to_set
        @rows.any? do |row|
          row.each_with_index.any? do |cell, i|
            unit = @units[i].to_s
            # The scales of a measuring instrument are read on the tool.
            # Its internal tick positions are not independent measurements.
            column = @columns[i].to_s
            next false if column == "Pas de mesure" && cell.to_s == "1" && @statement.match?(/nombre entier de centimètres/i)

            measured = (unit.match?(/\A#{MEASURE}\z/) && !column.start_with?("Échelle ")) ||
              cell.to_s.match?(/\d\s*#{MEASURE}(?!\p{L})/) ||
              (column.end_with?("en degrés") && @statement.match?(/bissectrice|chaque part|superposer les deux côtés/i)) ||
              (column.match?(/\Acôté .+ en #{MEASURE}\z/i) && @statement.match?(/centimètres|tour complet/i))
            measured && numbers(normalize(cell)).any? { |value| !visible.include?(value) }
          end
        end
      end

      def numbers(word) = word.scan(/\d+(?:[,.]\d+)?/).map { |number| number.tr(",", ".") }

      def table_drawn?(labels, words)
        return false if labels.empty?
        return true if labels.include?("haut des barres") && @rows.all? { |row| labels.include?(normalize(row.first)) }
        # Place-value boards show objects in columns, not the number of
        # objects. Printing their totals would solve the counting exercise.
        return true if @columns.size >= 2 && @columns.all? do |heading|
          %w[milliers centaines dizaines unités].include?(normalize(heading)) && labels.include?(normalize(heading))
        end

        visible = words.flat_map { |word| numbers(word) }.to_set
        text = words.join(" ")
        @rows.flatten.compact_blank.all? do |cell|
          value = normalize(cell)
          digits = numbers(value)
          if value.include?(" · ")
            value.split(" · ").all? { |part| labels.include?(part) }
          elsif digits.any?
            digits.all? { |number| visible.include?(number) }
          else
            text.include?(value)
          end
        end
      end

      def native?(material)
        return false unless material

        if material["subject"] == "CT"
          NATIVE_THINKING.include?(material["family"])
        else
          NATIVE_MATH.include?(material["family"]) || calculation_cells?(material)
        end
      end

      def calculation_cells?(material)
        material.dig("autonomy", "support_layout", "calculation").present? && @rows.one? &&
          @columns == ("A".."Z").take(@rows.first.size) && @units.all?(&:blank?) &&
          @rows.first.all? { |cell| cell.nil? || cell.is_a?(Integer) || %w[+ − =].include?(cell) }
      end

      def cp2_scene?(figure)
        return false unless @exercise.curriculum_unit.subject == "CT" && @exercise.curriculum_unit.grade_level.code == "CP2" &&
          figure["view"] == "scene" && CP2_SCENES.include?(figure["layout"])

        expected = @rows.map { |row| row.join(", ") }.join(". ")
        normalize(figure["label"]).include?(normalize(expected))
      end
    end
  end
end
