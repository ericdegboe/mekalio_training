# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Work in box units along each of the three axes. A leftover strip
      # belongs to the container and is never counted as a further box.
      class Layers < Diagram
        def cue = "Touche une couche pour la repérer."
        def description = "Une pile de boîtes vue de face et de dessus."
        def show_data? = true
        def changing? = template == "choisir_orientation"

        def build(stage, _example)
          plot = pile(dimensions, stage)
          plot.caption = "Disposition A" if changing?
          plot
        end

        def sheets(stage, example, marks)
          list = super
          if changing? && stage > 1
            second = pile(dimensions(swapped: true), stage)
            second.caption = "Disposition B"
            list << second
          end
          list
        end

        private

        def dimensions(swapped: false)
          return values.first(3) if template.start_with?("couche")

          box = changing? ? values.last(3) : [values[3]] * 3
          if swapped
            index = scene.include?("la hauteur des boîtes") ? 2 : 1
            box[0], box[index] = box[index], box[0]
          end
          values.first(3).zip(box).map { |w, edge| w.fdiv(edge) }
        end

        def pile(dimensions, stage)
          w, d, h = dimensions
          plot = BoxSketch.new(w, h, d)
          floor = plot.height
          cut = template.start_with?("couche") || stage.positive?
          draw_front(plot, floor, w, h, stage) if cut
          draw_top(plot, floor - h.floor, w, d) if cut
          if cut
            h.floor.times { |n| plot.target(w / 2, floor - n - 0.5, "Couche #{n + 1}") }
          else
            plot.vertices.each { |key, p| plot.target(*p, "Coin #{key}") }
          end
          plot
        end

        def draw_front(plot, y, width, height, stage)
          w, h = width.floor, height.floor
          1.upto(w) { |x| plot.line(x, y, x, y - h) }
          1.upto(h) { |n| plot.line(0, y - n, w, y - n) }
          plot.rect(0, y - 1, w, 1, "band") if stage.positive?
          plot.rect(0, y - h, w, h, "trace") if stage == 3
        end

        def draw_top(plot, y, width, depth)
          w, d = width.floor, depth.floor
          0.upto(w) { |x| plot.line(x, y, x + d * 0.46, y - d * 0.36) }
          0.upto(d) { |n| plot.line(n * 0.46, y - n * 0.36, w + n * 0.46, y - n * 0.36) }
        end
      end
    end
  end
end
