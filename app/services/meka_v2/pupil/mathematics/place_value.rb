# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class PlaceValue < Figure
        def partial = "place_value"
        def label = "Utiliser le tableau des rangs"
        def description = "Chaque chiffre a sa case dans le tableau des rangs."
        def blocks? = display == "tokens.place_blocks"
        def marks(history) = RankEntries.new(view, history, slots, interval: interval)
        def interval = template == "composer" ? (@interval ||= DecimalInterval.new(page, view)) : nil
        def interval_offset = slots.size + 10

        def circled_digit
          return unless columns.last == "Colonne du chiffre entouré"

          offset = %w[unités dizaines centaines milliers].index(values.last)
          values.first.to_s.size - 1 - offset if offset
        end

        def ranks = @ranks ||= metric? ? metric_ranks : number_ranks
        def slots
          @slots ||= ranks.each_with_index.flat_map do |rank, index|
            next rank if widths[index] == 1

            Array.new(widths[index]) { |i| "#{rank} · #{i + 1}" }
          end
        end

        def heading(index, stage)
          rank = ranks.fetch(index)
          return rank unless display == "place.capacity" && stage < 2

          # Reveal the equivalence only once the starting unit is in place.
          units = rank.split(" · ")
          original = scale.measures.first.last
          stage == 1 && units.include?(original) ? original : units.first
        end

        def focused_rank?(index, stage)
          return false if stage.zero?

          if metric?
            source = scale.quantity&.last
            target = scale.target
            return index == source if stage == 1
            return index == target if stage == 3

            return source && target && index.between?(*[source, target].minmax)
          end
          return class_heading?(index, stage) if class_reading?
          return index == ranks.index("Unités") if shifting?
          return false unless circled_digit

          i = ranks.index("Unités") - values.first.to_s.length + 1 + circled_digit
          i -= values[1].to_s.length - 1 if stage > 1
          i == index
        end

        def shifting? = columns.first == "Nombre à déplacer"
        def shift = (values[2].to_s.size - 1) * (values[1] == "×" ? 1 : -1)

        def width = metric? ? scale.width : 1
        def metric? = %w[place.length place.units place.capacity].include?(pencil)
        def scale = @scale ||= MeasureScale.new(page)
        def metric_ranks = scale.headings

        def number_ranks
          digits = %w[Unités Dizaines Centaines]
          return ["Milliers", *digits.reverse, "Dixièmes", "Centièmes", "Millièmes"] if decimal?

          classes = %w[Milliers Millions Milliards]
          return (digits + classes).reverse if large?

          length = { "CI" => 2, "CP2" => 3, "CE1" => 4 }.fetch(grade, 6)
          length += 1 if columns.last == "À ajouter"
          (digits + ["Milliers", "Dizaines de mille", "Centaines de mille", "Millions"]).first(length).reverse
        end

        def widths
          return Array.new(ranks.size, width) unless large? && !decimal? && !metric?

          [3, 3, 3, 1, 1, 1]
        end

        def entry(stage, example)
          return unless example

          @entries ||= {}
          @entries[stage] ||= RackEntry.new(self, stage, example)
        end

        def written_at(index, stage, example) = entry(stage, example)&.digits&.[](index)

        private

        def class_reading?
          values.one? && (values.first.to_s.match?(/millions?|milliards?/i) ||
            values.first.to_s.delete("  ").match?(/\A\d{4,}\z/))
        end

        def class_heading?(index, stage)
          return false if stage > 2

          units = ranks.index("Unités")
          return stage == 1 ? index < units - 2 : index >= units - 2 if widths.max == 1

          # Whole groups of three digits occupy one heading on the advanced chart.
          index == ranks.index(stage == 1 ? "Millions" : "Milliers")
        end

        def grade = page.task.exercise.curriculum_unit.grade_level.code
        def decimal?
          return false if columns.first.to_s.include?("FCFA")

          page.fields.any? { |field| field["type"] == "decimal" && !field["unit"].to_s.include?("FCFA") } ||
            [scene, question, *values].join(" ").match?(/\d,\d|virgule|dixièmes|centièmes|millièmes/i)
        end
        def large? = %w[CM1 CM2].include?(grade)
      end
    end
  end
end
