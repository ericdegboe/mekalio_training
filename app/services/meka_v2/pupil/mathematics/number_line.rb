# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Ticks come from the interval stated on this edition. Blank or hidden
      # graduations must stay blank until the pupil has finished.
      class NumberLine < Figure
        Tick = Data.define(:label, :mark)
        def partial = "number_line"
        def description
          return "Les paires de nombres à comparer, ligne par ligne." if comparison?
          return landmark_labels.join(" · ") if landmarks

          "Une droite graduée. #{ticks.map { |tick| tick.mark || tick.label || '·' }.join(' ')}"
        end
        def jump? = pencil == "axis.jumps"
        def ticks = @ticks ||= build
        def marks(history)
          if comparison?
            return markings(history, table.positions.flatten, cue: "Touche deux nombres à comparer sur la même ligne.")
          end
          if landmarks
            return markings(history, landmark_labels, cue: "Touche un repère pour le marquer.", mode: jump? ? :route : :pencil)
          end

          labels = ticks.map.with_index(1) { |tick, n| "Trait #{n} · #{tick.mark || tick.label}" }
          cue = jump? ? "Touche le départ, puis les arrivées de tes sauts." : "Touche un trait pour y mettre un repère."
          markings(history, labels, cue: cue, mode: jump? ? :route : :pencil)
        end

        def show_data? = !series?
        def graduations? = values[1].to_s.include?("|")
        # "cross" also describes missing entries in a sequence. Only the
        # directed walk has a unit step and explicit limits for the scale.
        def decimal_walk? = values.size == 6 && values[1] == "1/10"
        def backwards?
          return values.first == values.last if decimal_walk?

          template == "skip_pair" && (columns.second.to_s.end_with?("B") || question.match?(/vers la gauche/i))
        end
        def comparison? = template == "decimaux"
        def estimate? = template == "lost"
        def rounding? = %w[bound nearest distance mesure_dixieme mesure_centieme mesurer_ecart].include?(template)
        def adjustment? = %w[add_ten sub_ten adjust].include?(template)
        def segment? = %w[intervalle_ouvert ouvrir_centiemes ouvrir_milliemes].include?(template)
        def between? = template == "interval" && values.size == 2

        # Here the scale itself is the question. Use labelled, unscaled
        # positions instead of revealing either bound or implying a midpoint.
        def landmarks
          if adjustment?
            [["Départ", values.first], ["Grand saut"], ["Ajustement"]]
          elsif estimate?
            [["Minimum"], ["Arrondi", values.first], ["Maximum"]]
          elsif rounding?
            [["Avant"], ["Nombre", values.first], ["Après"]]
          end
        end
        def loop?(_stage = 0) = false
        def ticks_at(_stage) = ticks
        def explanation(stage, example) = (AxisExample.new(self, stage, example) if example)

        # A demonstration can change the scale itself. Label the ticks on
        # this frame, which need not have the same length as the initial axis.
        def labels_for(scale, stage, example)
          labels = scale.map(&:label)
          return labels unless stage > 1 && labels.include?("?")

          answers = example.answers.except("pas").values
          return labels unless labels.count("?") == answers.size

          answers.reverse! if backwards?
          labels.map { |label| label == "?" ? answers.shift : label }
        end

        private

        def landmark_labels = landmarks.map { |point| point.join(" · ") }

        def build
          return labelled(values[1].split) if graduations?
          return [] if landmarks || comparison?

          step_count ? intervals : series
        end

        def series?
          rows.one? && values.any?(&:nil?)
        end

        def labelled(labels)
          labels.map.with_index do |marker, i|
            edge = values.first if i.zero?
            edge = values.last if i == labels.size - 1
            Tick.new(edge, marker == "|" ? nil : marker)
          end
        end

        def series
          sequence = values.last.to_s.match?(/\A[+−-]\s*\d/) ? values[0...-1] : values
          sequence.map { |n| Tick.new(n || "?", nil) }
        end

        def step_count
          return values[2] if segment?
          return (values.last - values.first).abs if between?
          return (values.last - endpoints.first).abs * 10 if decimal_walk? || template == "decimal"

          case template
          when "encadrer" then values[4]
          when "band_compare_order", "jump_tens", "tens_goal" then (values.last - values.first).abs
          end
        end

        def endpoints
          return values.last(2) if decimal_walk?

          case template
          when "decimal" then [values.first < values.last ? values.first : values.second, values.last]
          when "encadrer" then values.values_at(1, 2)
          when "band_compare_order" then values.minmax
          else values.first(2)
          end
        end

        def intervals
          left, right = endpoints
          points = Array.new(step_count + 1) { Tick.new(nil, nil) }
          if decimal_walk? || template == "decimal"
            (0..step_count).step(10) { |i| points[i] = Tick.new(left + i / 10, nil) }
          end
          points[0] = Tick.new(left, nil)
          points[-1] = Tick.new(right, nil)
          points
        end
      end
    end
  end
end
