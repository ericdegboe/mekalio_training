# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class LoopMap < Diagram
        def cue = "Suis le trait avec ton doigt. Touche un endroit pour le marquer."
        def description = "Trait et repères."
        def build(stage, example)
          plot = Sketch.new(11, 11, join: true)
          rows.each_with_index do |(shape, x, y, a, b), i|
            if shape == "trait"
              plot.line(x, y, a, b, stage == 1 ? "trace" : "stroke")
              plot.target(x, y, "Coin #{i + 1}")
            else
              plot.dot(x, y)
              plot.picture(x + 0.54, y - 0.54, Objects.images(shape).first, 1.12) unless shape == "point"
              plot.target(x, y, shape.capitalize)
              plot.circle(x, y, 0.5, "trace") if example && (shape == "point" || example.clue?(shape, stage))
            end
          end
          if template == "trace_loop" && stage > 1
            plot.circle(*values[1, 2], 0.4, "trace")
            plot.circle(*rows.last.last(2), 0.46, "trace")
          end
          plot
        end
      end
    end
  end
end
