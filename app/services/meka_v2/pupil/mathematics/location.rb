# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Location < Diagram
        def cue = "Touche les cases ou les points à repérer."
        def description = "Cases et croisements du quadrillage."

        def build(stage, example)
          cells = template == "cells"
          plot = Sketch.new(5, 5)
          plot.grid(1, x: cells ? 0.5 : 1, y: cells ? 0.5 : 1, w: cells ? 4 : 3, h: cells ? 4 : 3)
          1.upto(4) do |i|
            plot.text(0, i, i)
            plot.text(i, 0, i)
            1.upto(4) { |j| plot.target(i, j, "Ligne #{j}, colonne #{i}") }
          end
          rows.each do |letter, y, x|
            plot.dot(x, y) unless cells
            plot.text(x, y + (cells ? 0 : -0.32), letter, scale: 0.9)
          end
          highlight(plot, example, stage) if example
          plot
        end

        private

        def highlight(plot, example, stage)
          if template == "aligned"
            trace_alignment(plot, stage)
          else
            letter = example.answers.values.first.split.last
            _, y, x = rows.find { |label,| label == letter }
            horizontal = scene.index("ligne").to_i < scene.index("colonne").to_i
            plot.line(0.4, y, 4.5, y, "trace") if horizontal || stage > 1
            plot.line(x, 0.4, x, 4.5, "trace") if !horizontal || stage > 1
            plot.circle(x, y, 0.46, "trace") if stage == 3
          end
        end

        def trace_alignment(plot, stage)
          if stage == 1
            rows.map(&:second).uniq.each { |y| plot.line(0.4, y, 4.5, y, "trace") }
          elsif stage == 2
            rows.map(&:last).uniq.each { |x| plot.line(x, 0.4, x, 4.5, "trace") }
          else
            plot.line(*rows.first.last(2).reverse, *rows.last.last(2).reverse, "trace")
          end
        end
      end
    end
  end
end
