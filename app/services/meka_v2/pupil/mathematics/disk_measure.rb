# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class DiskMeasure < Diagram
        def description = "Le disque, ses mesures et son bord."
        def show_data? = true

        def build(stage, _example)
          return fraction(stage) if template == "fraction_decimale"

          partial = columns.first.include?("portion") || columns.first.include?("entier")
          plot = Sketch.new(10, 10)
          centre = [5, 5]
          if partial
            angle = scene.include?("quart") ? 90 : 180
            sector(plot, centre, angle, stage)
          else
            plot.circle(*centre, 4.5, stage > 1 ? "trace" : "shape")
            width = columns.first.start_with?("Diamètre") || values[1] == "diamètre"
            if !columns.first.start_with?("Tour") || stage > 1
              plot.line(width ? 0.5 : 5, 5, 9.5, 5, stage.positive? ? "trace" : "stroke")
            end
          end
          plot.dot(*centre)
          plot
        end

        private

        def sector(plot, centre, angle, stage)
          plot.circle(*centre, 4.5, "guide dash")
          plot.line(*centre, 9.5, 5, stage == 3 ? "trace" : "stroke")
          plot.line(*centre, *plot.ray(centre, angle, 4.5), stage == 3 ? "trace" : "stroke")
          plot.angle(centre, 4.5, 0, angle, stage.positive? ? "trace" : "stroke")
        end

        def fraction(stage)
          count, total = values.first.split("/").map(&:to_i)
          plot = Sketch.new(10, 10)
          plot.circle(5, 5, 5)
          degrees = 360.0 * count / total
          if count == total
            plot.circle(5, 5, 5, "band")
          else
            endpoint = plot.ray([5, 5], 90 - degrees, 5)
            plot.path("M 5 5 L 5 0 A 5 5 0 #{degrees > 180 ? 1 : 0} 1 #{endpoint.join(' ')} Z", "band")
          end
          total.times { |i| plot.line(5, 5, *plot.ray([5, 5], 90 - i * 360.0 / total, 5), "guide") } if total <= 50
          plot.text(5, 5, values.first, "ink-focus") if stage.positive?
          plot
        end
      end
    end
  end
end
