# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Read both projections from their coordinates. The paper edge is
      # deliberately visible even when the model has no thickness.
      class Silhouette < SolidDrawing
        def flat_view = "Les contours à comparer"
        def description
          return "Vue de face et vue de côté sur le même quadrillage." if view == :profile

          profile? ? "Vue de face et vue de côté." : "Contours sur la feuille."
        end
        def cue = "Touche chaque vue pour y placer un repère."
        def profile? = template == "solid_or_flat"

        def build(stage, _example)
          figures = rows.group_by(&:first)
          width = profile? || figures.many? ? 42 : 20
          plot = Sketch.new(width, 20)
          if view == :profile && stage.zero?
            plot.grid(2, h: 18)
            plot.target(10, 10, "Vue de face")
            plot.target(32, 10, "Vue de côté")
          end
          figures.values.each_with_index do |figure, index|
            outline(plot, figure, index * 22, stage)
          end
          side(plot, stage) if profile?
          plot
        end

        private

        def outline(plot, figure, offset, stage)
          x, y, radius = figure.first[2..4]
          style = stage > 1 ? "trace" : "shape"
          if radius.positive?
            plot.circle(x + offset, y, radius, style)
          else
            points = figure.map { |row| [row[2] + offset, row[3]] }
            plot.polygon(points, style)
            points.each { |p| plot.dot(*p) } if stage > 1
          end
        end

        def side(plot, stage)
          radius, depth, round = values.last(3)
          top, bottom = rows.map { |r| r[3] }.minmax
          top, bottom = 10 - radius, 10 + radius if radius.positive?
          style = stage.positive? ? "trace" : "shape"
          if round.positive?
            plot.circle(32, 10, round, style)
          elsif depth.positive?
            plot.rect(32 - depth / 2.0, top, depth, bottom - top, style)
          else
            plot.line(32, top, 32, bottom, style)
          end
          plot.text(10, 20, "De face")
          plot.text(32, 20, "De côté")
        end
      end
    end
  end
end
