module MekaV2
  module Pupil
    # The board is the primary support. Only expose a second representation
    # when it supplies information the pupil cannot read from the drawing.
    class TableCoverage
      NATIVE_MATH = %w[digit_words quantity_sign number_order neighbours place_check band_move band_neighbours
        band_compare_order skip_extend skip_inside skip_pair seek_goal find_fact pick_data missing_icon odd_icon repair_copy
        compare_ribbons match_ribbons carry_length order_starts order_ends compare_spans repeat_block next_mark next_pair].freeze
      NATIVE_THINKING = %w[detail compare sort odd rhythm story prediction belongings twin window].freeze
      MEASURE = /(?:(?:da|[khdcm])?(?:g|m[²³]?|l)|km\/h|fcfa|min|h|s|ha|a|ca|°|%)/i
      CP2_SCENES = %w[change order regroup both clarify repair].freeze
      # A location picture does not convey its availability. A plant or a
      # magnifier cannot reliably identify the species or group either.
      WRITTEN_CAPTIONS = ["Information", "Plantation", "Groupe observé"].freeze
      OPERANDS = {
        ["première fraction", "second facteur"] => "×",
        ["nombre à multiplier", "multiplicateur"] => "×",
        ["nombre à multiplier", "nombre de fois"] => "×",
        ["nombre à partager", "diviseur"] => "÷",
        ["nombre à partager", "parts égales"] => "÷",
        ["dividende", "diviseur"] => "÷",
        ["quantité de départ", "quantité retirée"] => "-"
      }.freeze
      SYNONYMS = {
        "avant" => ["au départ"],
        "total commun" => ["ensemble"],
        "on donne" => ["à donner"],
        "côté du carreau" => ["côté de"],
        "autre facteur" => ["second facteur"],
        "résultat proposé" => ["proposition"],
        "écart perpendiculaire" => ["écart"],
        "côté oblique" => ["bord incliné"],
        "aire de la parcelle" => ["aire connue"],
        "côté du losange" => ["côté"],
        "aire du losange" => ["aire"],
        "budget initial" => ["tout le budget"],
        "taux consacré au projet" => ["taux"],
        "part du budget en pourcentage" => ["taux"],
        "somme consacrée au projet" => ["somme consacrée"],
        "somme pour le projet" => ["somme consacrée"],
        "caisse au départ" => ["au départ"],
        "parcours connu" => ["distance"],
        "durée du trajet" => ["durée"],
        "vitesse du trajet" => ["vitesse moyenne"],
        "débit annoncé" => ["débit constant"],
        "temps de marche" => ["durée"],
        "eau recueillie" => ["volume"],
        "volume à verser" => ["volume"],
        "salaire du jour" => ["salaire"],
        "salaire de la semaine" => ["salaire"],
        "salaire du mois" => ["salaire"],
        "dépenses du jour" => ["dépenses"],
        "dépenses de la semaine" => ["dépenses"]
      }.freeze
      HOPS = ["Départ", "Premier bond", "Deuxième bond", "Troisième bond", "Quatrième bond", "À chaque bond"].freeze
      DECIMAL_STEPS = ["Nombre de départ", "Première opération", "Premier nombre décimal", "Deuxième opération", "Second nombre décimal"].freeze
      FRACTION_SUM = ["Première fraction", "Signe du calcul", "Seconde fraction"].freeze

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
        if @exercise.curriculum_unit.subject == "CT"
          return figures.all? { |figure| figure["view"] == "scene" } || captions(figures).present?
        end

        return true unless duplicate(material: nil, figures: figures).nil?
        return true if segment_lengths?(figures) || measurement_after_choice.present?

        labels = figures.flat_map { |figure| figure.fetch("labels", []).map(&:last) }.map { |value| normalize(value) }
        words = [normalize(@statement), *labels]
        return false if missing_measure?(words)

        !@explicit || table_drawn?(labels, words)
      end

      # The first part asks for an estimate. The measured value belongs
      # between the estimate and the question about its difference.
      def measurement_after_choice
        return unless @rows.one? && @columns.last == "Lecture après le choix"

        @rows.first.last.presence
      end

      def captions(figures)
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

        figures.find_index { |figure| projected?(figure) }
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
        [@table["title"], *@rows.map do |row|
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

      def projected?(figure)
        return true if cp2_scene?(figure)

        labels = figure.fetch("labels", []).filter_map do |x, y, text|
          [x, y, normalize(text)] if text.present?
        end
        return false if labels.empty?

        if @columns.one?
          return column_values?(labels, figure["label"])
        end

        matrix?(labels) || cards?(labels) || (@rows.one? && (labelled_values?(labels) || equation?(labels) || number_track?(labels)))
      end

      def cp2_scene?(figure)
        return false unless @exercise.curriculum_unit.subject == "CT" && @exercise.curriculum_unit.grade_level.code == "CP2" &&
          figure["view"] == "scene" && CP2_SCENES.include?(figure["layout"])

        expected = @rows.map { |row| row.join(", ") }.join(". ")
        normalize(figure["label"]).include?(normalize(expected))
      end

      def column_values?(labels, description)
        values = @rows.filter_map { |row| formatted(row.first, 0) if row.first.present? }
        return false if values.empty?

        case normalize(@columns.first)
        when "nombres à additionner"
          return ordered_expression?(labels, values.join("+"))
        when "écriture"
          return ordered_expression?(labels, values.first) if values.one? && values.first.match?(/\A[\d()+×÷\-\s]+\z/)
        end

        if values.one?
          value = values.first
          described = normalize(description)
          heading = normalize(@columns.first)
          described.include?(heading) && described.include?(value) &&
            labels.any? { |_, _, text| text == value || text.delete_suffix(" fcfa") == value }
        else
          # The individual cards or list entries must occur in the same order.
          runs = [labels, labels.sort_by { |x, y, _| [y / 18, x] }, labels.sort_by { |x, y, _| [x / 18, y] }]
          runs.any? { |run| run.map(&:last).each_cons(values.size).include?(values) }
        end
      end

      def matrix?(labels)
        headings = @columns.each_with_index.map { |column, index| formatted(column, index) }
        labels.select { |_, _, text| text == headings.first }.any? do |_, top, _|
          heading = headings.map { |value| labels.find { |_, y, text| (y - top).abs <= 22 && text == value } }
          next false unless heading.all? && heading.map(&:first).each_cons(2).all? { |left, right| left < right }

          last_y = top
          @rows.all? do |row|
            cells = row.each_with_index.filter_map do |value, index|
              [heading[index].first, formatted(value, index, with_unit: false)] if value.present?
            end
            next true if cells.empty?

            x, value = cells.first
            match = labels.sort_by { |_, y, _| y }.find do |anchor_x, y, text|
              y > last_y + 22 && (anchor_x - x).abs <= 35 && text == value &&
                cells.all? { |column_x, cell| labels.any? { |cx, cy, label| (cx - column_x).abs <= 35 && (cy - y).abs <= 22 && label == cell } }
            end
            last_y = match[1] if match
            match.present?
          end
        end
      end

      def cards?(labels)
        return false unless @columns.size == 2 && @rows.size > 1 && @units.all?(&:blank?) && normalize(@columns.first) == "carte"

        @rows.all? { |name, value| labelled?(labels, "carte #{normalize(name)}", normalize(value)) }
      end

      def labelled_values?(labels)
        names = @columns.map { |column| normalize(column).sub(/\s*\([^()]+\)\z/, "") }
        @rows.first.each_with_index.all? do |value, index|
          next true if value.blank?

          name = names.fetch(index)
          unit = @units[index].presence || @columns[index][/\(([^()]+)\)\s*\z/, 1]
          expected = normalize([value, unit].compact.join(" "))
          unit_in_legend = normalize(unit) == "fcfa" &&
            labels.any? { |_, _, text| ["montants en fcfa", "carnet de caisse · fcfa"].include?(text) }
          candidates = unit_in_legend ? [expected, normalize(value)] : [expected]
          if unit.present? && name.start_with?("#{normalize(unit)} ")
            next true if labels.any? { |_, _, text| text == "#{normalize(value)} #{name}" }
          end

          if (marker = name.match(/\A([a-d])\s*·\s*(.+)\z/))
            candidates.any? { |candidate| labelled?(labels, marker[2], candidate, marker: marker[1], other_names: names - [name]) }
          else
            names_for(name).any? do |head|
              candidates.any? { |candidate| labelled?(labels, head, candidate, other_names: (names - [name]).flat_map { |other| names_for(other) }) }
            end
          end
        end
      end

      def names_for(name) = [name, *SYNONYMS.fetch(name, [])]

      def labelled?(labels, name, value, marker: nil, other_names: [])
        labels.any? do |x, y, text|
          next false if marker && labels.none? { |mx, my, item| item == marker && (mx - x).abs <= 22 && (my - y).abs <= 350 }

          combined = text.split(/\s+·\s+/)
          direct = combined.any? do |item|
            item == "#{name} #{value}" || item == "#{name} : #{value}" || item == "#{value} #{name}"
          end || text == "#{name} · #{value}"
          next true if direct
          next false unless text == name

          right = labels.select { |vx, vy, _| (vy - y).abs <= 15 && (vx - x).between?(25, 330) }.min_by(&:first)
          next true if right && value_label?(right.last, value)

          labels.any? do |vx, vy, item|
            distance = (vy - y).abs
            (vx - x).abs <= 25 && distance.between?(15, 750) && value_label?(item, value) &&
              labels.none? do |hx, hy, heading|
                (hx - x).abs <= 25 && hy.between?(*[y, vy].minmax) && other_names.include?(heading)
              end
          end
        end
      end

      def equation?(labels)
        values = @rows.first
        if @columns == DECIMAL_STEPS.take(@columns.size) && [3, 5].include?(@columns.size)
          return ordered_expression?(labels, values.map { |value| normalize(value) }.join)
        end

        if @units.all?(&:blank?) && @columns == FRACTION_SUM && %w[+ − -].include?(values[1])
          left, operator, right = values
          return ordered_expression?(labels, values.join) || fractions?(labels, left, operator, right)
        end

        op = OPERANDS[@columns.map { |column| normalize(column) }]
        return false unless op && values.all?(&:present?)

        left, right = values.each_with_index.map { |value, index| formatted(value, index) }
        ordered_expression?(labels, "#{left}#{op}#{right}") ||
          (@units.all?(&:blank?) && @columns == ["Première fraction", "Second facteur"] && fractions?(labels, left, op, right))
      end

      def fractions?(labels, left, operator, right)
        numerator, denominator = normalize(left).split("/")
        return false unless [numerator, denominator].all? { |part| part&.match?(/\A\d+\z/) }

        labels.select { |_, _, text| text == normalize(operator) }.any? do |x, y, _|
          left_side = labels.select { |lx, ly, _| ((lx - x).abs <= 22 && ly < y) || (x - lx).between?(23, 190) }
          right_side = labels.select { |rx, ry, _| ((rx - x).abs <= 22 && ry > y) || (rx - x).between?(23, 190) }
          fraction_at?(left_side, numerator, denominator, y) && operand_at?(right_side, right, y)
        end
      end

      def operand_at?(labels, value, baseline)
        value = normalize(value)
        if value.include?("/")
          numerator, denominator = value.split("/", 2)
          fraction_at?(labels, numerator, denominator, baseline)
        else
          labels.any? { |_, y, text| (y - baseline).abs <= 22 && text == value }
        end
      end

      def fraction_at?(labels, numerator, denominator, baseline)
        labels.select { |_, _, text| text == numerator }.any? do |x, y, _|
          bottom = labels.select { |bx, by, _| (bx - x).abs <= 22 && by > y + 22 }.min_by { |_, by, _| by }
          next false unless bottom && bottom.last == denominator

          (bottom[1] - y) <= 300 && (y - baseline).abs <= 285 && (bottom[1] - baseline).abs <= 285
        end
      end

      def ordered_expression?(labels, expression)
        equation = arithmetic(expression)
        labels.any? do |_, y, text|
          next true if arithmetic(text) == equation

          line = labels.select { |_, row_y, _| (row_y - y).abs <= 22 }.sort_by(&:first).map(&:last)
          line.each_index.any? do |start|
            (1..[line.length - start, 5].min).any? { |length| arithmetic(line.slice(start, length).join(" ")) == equation }
          end
        end
      end

      def number_track?(labels)
        if @columns == HOPS
          step = arithmetic(@rows.first.last)
          return false unless labels.any? { |_, _, text| arithmetic(text) == step } && labels.any? { |_, _, text| text == "départ" }

          values = @rows.first[0...-1]
        elsif @columns == ["Suite", *(2..@columns.size).map { |i| "Case #{i}" }]
          values = @rows.first
        else
          return false
        end

        points = values.each_with_index.filter_map { |value, i| [i, normalize(value)] if value.present? }
        return false if points.size < 2

        first, last = points.values_at(0, -1)
        labels.select { |_, _, text| text == first[1] }.any? do |x, y, _|
          labels.select { |end_x, end_y, text| end_x > x && (end_y - y).abs <= 22 && text == last[1] }.any? do |end_x, _, _|
            spacing = (end_x - x).fdiv(last[0] - first[0])
            points.all? do |index, value|
              estimated = x + spacing * (index - first[0])
              labels.any? { |px, py, text| (px - estimated).abs <= 22 && (py - y).abs <= 22 && text == value }
            end
          end
        end
      end

      def value_label?(label, expected)
        label == expected || (expected.match?(/\A[+-]?\d+(?:[,.]\d+)?\z/) &&
          label.match?(/\A#{Regexp.escape(expected)} (?:bâtonnets?|oranges?|mangues?|billes?|perles?|tomates?)\z/))
      end

      def formatted(value, index, with_unit: true)
        normalize([value, (@units[index] if with_unit)].compact.join(" "))
      end

      def normalize(value)
        value.to_s.unicode_normalize(:nfc).downcase.tr("−’", "-'").gsub(/[[:space:]]+/, " ")
          .gsub(/(?<=\d) (?=\d{3}\b)/, "").strip
      end

      def arithmetic(value) = normalize(value).delete(" ")
    end
  end
end
