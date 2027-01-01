# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class CompositeArea < Diagram
        def description = "Plan de la surface composée."
        def show_data? = true

        def build(stage, _example)
          width, height, depth, side = values
          case template
          when "separer_arc_joint" then rounded(width, height, stage)
          when "distinguer_joint" then extension(width, height, depth, side, stage)
          when "suivre_decoupe" then cutout(width, height, depth, side, stage)
          end
        end

        private

        def rounded(w, h, stage)
          r = h / 2.0
          plot = Sketch.new(w + r, h)
          plot.path("M #{w} 0 H 0 V #{h} H #{w}")
          plot.angle([w, r], r, -90, 90, stage == 2 ? "trace" : "stroke")
          plot.line(w, 0, w, h, stage == 1 ? "trace" : "stroke dash")
          plot
        end

        def extension(w, h, depth, side, stage)
          plot = Sketch.new(w + depth, h)
          start = (h - side) / 2.0
          plot.path("M 0 0 H #{w} V #{start} h #{depth} v #{side} h -#{depth} V #{h} H 0 Z", "shape")
          plot.line(w, start, w, start + side, stage == 1 ? "trace" : "stroke dash")
          plot.rect(w, start, depth, side, "band") if stage > 1
          plot
        end

        def cutout(w, h, length, depth, stage)
          plot = Sketch.new(w, h)
          x = columns.last == "Profondeur" ? (w - length) / 2.0 : 0
          left = x.zero? ? "M 0 #{depth}" : "M 0 0 H #{x} V #{depth}"
          plot.path("#{left} h #{length} V 0 H #{w} V #{h} H 0 Z", "shape")
          plot.rect(x, 0, length, depth, "stroke dash") if stage.positive?
          plot.path("#{left} h #{length} V 0", "trace") if stage > 1
          plot
        end
      end
    end
  end
end
