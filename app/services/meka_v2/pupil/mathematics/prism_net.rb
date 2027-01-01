# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class PrismNet < SolidDrawing
        def show_data? = true
        def cue = "Touche les faces que tu compares."
        def description = "Bande de rectangles et bases du prisme."

        def build(stage, _example)
          case template
          when "lire_la_bande" then band(stage)
          when "aligner_les_bords" then joined(stage)
          when "placer_les_bases" then bases(stage)
          end
        end

        private

        def band(stage)
          widths = values.size == 4 ? values.first(3) : values.first(2) * 2
          plot = NetBand.new(widths, [values.last] * widths.size, room: 0)
          return plot if stage.zero?

          plot.line(0, plot.height, plot.width, plot.height, "trace")
          plot.line(0, plot.height, 0, 0, "trace") if stage > 1
          plot
        end

        def joined(stage)
          widths, heights = values.last(2).map { |string| string.scan(/\d+/).map(&:to_i) }
          pair = CirclePair.new(*values.values_at(0, 2, 1))
          plot = NetBand.new(widths, heights, room: pair.y)
          plot.flap(0, true, pair, stage.positive? ? "band" : "shape")
          plot.flap(0, false, pair, "shape")
          if stage > 1
            plot.line(0, pair.y, plot.width, pair.y, "trace dash")
            widths.zip(heights).each_with_index do |(w, h), i|
              plot.emphasize(i) if values[i] != w || values[3] != h
            end
          end
          plot
        end

        def bases(stage)
          widths = values[-3].scan(/\d+/).map(&:to_i)
          plot = NetBand.new(widths, [values[-4]] * widths.size, room: widths.max)
          values.last(2).each_with_index do |label, i|
            index = Integer(label[/\d+/]) - 1
            above = label.include?("haut")
            style = stage > i ? "band" : "shape"
            if widths.size == 3
              plot.flap(index, above, CirclePair.new(*widths), style)
            else
              plot.attach(index, above, widths[(index + 1) % widths.size], css: style)
            end
          end
          plot
        end
      end
    end
  end
end
