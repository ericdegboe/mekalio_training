# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Ribbons < Figure
        MODES = { "ribbons.mark" => :mark, "ribbons.align" => :align,
          "ribbons.cut" => :cut, "ribbons.assemble" => :assemble }.freeze

        def partial = "ribbons"
        def label = "Utiliser des bandes"
        def description
          return "Deux surfaces de même aire. Chaque carré se partage au toucher." if area_model?
          return "Chaque ruban est gradué en carreaux de même taille." if display == "ribbons.units"

          mode == :cut ? "Les bandes entières se découpent au toucher." : "Rubans et parts de bande."
        end
        def mode
          action = MODES[pencil]
          action == :mark && template != "complete_strip" ? :trace : action
        end
        def model = @model ||= StripData.new(self)
        def area_model? = mode == :cut && strips.any? { |strip| strip.limit == 100 }

        def marks(history)
          return unless mode
          if mode == :cut && strips.all? { |strip| strip.limit.between?(2, CuttingDesk::DIVISIONS) }
            return CuttingDesk.new(view, history, strips)
          end

          StripWork.new(view, history, strips, mode, area: area_model?)
        end

        def strips
          @strips ||= case
          when mode == :cut then denominators.map.with_index { |count, i| Strip.new(("A".ord + i).chr, 1, limit: count) }
          when display == "ribbons.length", display == "ribbons.units" then model.lengths
          when display == "ribbons.pieces" then model.pieces
          when display == "ribbons.given" then model.given
          else model.references
          end
        end

        def candidates
          return [] unless template == "share" && values.size == 4

          values.last(2).map.with_index { |parts, i| Strip.new(%w[A B][i], parts.split("+").map(&:to_i)) }
        end

        def combined(stage, marks)
          return unless template == "join"

          parts = marks ? marks.painted.sum : (stage > 1 ? strips.sum(&:limit) : 0)
          Strip.equal("Ensemble", parts, strips.first.widths.size) if parts.positive?
        end

        def drawing(i, marks, stage, example)
          strip = strips[i]
          return [strip] unless %i[cut mark assemble].include?(mode)

          if marks
            Strip.equal(strip.name, marks.painted[i], marks.pieces[i])
          elsif mode == :assemble
            amount = stage == 1 ? 1 : strip.limit
            Strip.equal(strip.name, amount, strip.widths.size)
          elsif mode == :mark
            [stage == 1 ? strip : Strip.new(strip.name, values.first, colours: values[2].to_i)]
          else
            cut_example(i, strip, stage, example)
          end
        end

        def show_values?
          %w[ribbons.pieces ribbons.reference ribbons.model].include?(display) || template == "comparaisons"
        end

        private

        def denominators
          case template
          when "compare_parts" then values.last(2)
          when "share" then [values[1]]
          when "plis", "complement" then [written_parts]
          when "unite" then [values[0]]
          when "regrouper", "transition", "partager" then [denominator(values.first), *values.drop(1)]
          when "comparer_parts" then [denominator(values.first), 100]
          else values.grep(/\A\d+\/\d+\z/).map { |value| denominator(value) }
          end
        end

        def denominator(text) = text.split("/").last.to_i

        def written_parts
          return values.first.to_i if values.first.to_i.positive?

          words = %w[demi tiers quart cinquième sixième septième huitième neuvième dixième onzième douzième]
          words.index(values.last.split.last.delete_suffix("s")) + 2
        end

        def cut_example(i, strip, stage, example)
          return area_example(strip, values[i].to_i, stage) if template == "comparer_parts"
          return [strip] if stage == 1

          top = case template
          when "share", "compare_parts" then 1
          when "unite" then values[1] + (values[2] == "Colorier" ? 1 : -1) * values[3]
          when "plis" then example.answers.fetch("numerateur")
          when "complement" then strip.limit - example.answers.fetch("numerateur")
          else values.first.to_i * strip.limit / denominator(values.first)
          end
          Strip.equal(strip.name, top, strip.limit)
        end

        # Show the given shares first. A third or a seventh must never be
        # rounded to a whole number of squares to make the grids look alike.
        def area_example(strip, top, stage)
          bottom = strip.limit
          common = stage == 1 ? bottom : strips.map(&:limit).reduce(:lcm)
          numerator = top * (common / bottom)
          label = "#{strip.name} · #{numerator}/#{common}"
          return Strip.equal(label, numerator, common) if common == 100

          Strip.equal(label, top, bottom)
        end
      end
    end
  end
end
