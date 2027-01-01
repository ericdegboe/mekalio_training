# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # The pupil places C in one gesture. Snapping is to pairs of whole
      # centimetres, never to the expected answer or to a fractional distance.
      class Triangle < Diagram
        def description = "Le segment AB et un quadrillage en centimètres."
        def cue = "Touche la grille pour placer C."
        # One radius per frame. Joining the sides and reasoning about
        # their lengths both need the completed triangle on screen.
        def frame_groups(lines) = [[lines.first], [lines.second], lines.drop(2)]
        def marks(history)
          VertexPencil.new(view, history, initial.targets.map(&:label), cue: cue)
        end

        def build(stage, _example)
          plot = Sketch.new(base + margin * 2, height, inset: 1.55)
          plot.grid
          plot.line(*a, *b)
          plot.text(a.first, height + 0.65, "A")
          plot.text(b.first, height + 0.65, "B")
          plot.text(plot.width / 2.0, height + 0.63, "#{base} cm")
          if stage.zero?
            choices.each { |p| plot.target(*position(p), "AC #{p.left} cm, BC #{p.right} cm") }
          else
            demonstrate(plot, stage)
          end
          plot
        end

        def annotate(plot, marks)
          return if marks.selected.empty?

          choice = choices.fetch(marks.selected.last)
          close_triangle(plot, choice)
          plot.circle(*position(choice), plot.size, "vertex-grip")
        end

        private

        def base = values.first
        def height = [values.max + 1, 8].max
        def margin = (height / 2.0).ceil
        def a = [margin, height]
        def b = [margin + base, height]
        def position(pair) = [margin + pair.x, height - pair.y]

        def choices
          @choices ||= begin
            lengths = (1..Math.hypot(base + margin, height).ceil).to_a
            lengths.product(lengths).filter_map do |l, r|
              pair = CirclePair.new(base, l, r)
              pair if pair.count == 2 && pair.y <= height && pair.x.between?(-margin, base + margin)
            end
          end
        end

        def demonstrate(plot, stage)
          pair = CirclePair.new(*values.first(3))
          draw_arc(plot, a, pair.left, pair.x, pair.y, stage == 1)
          return if stage == 1

          draw_arc(plot, b, pair.right, pair.x - base, pair.y, stage == 2)
          plot.dot(*position(pair))
          plot.text(position(pair).first, position(pair).last - 0.62 * plot.size, "C")
          return unless stage == 3

          close_triangle(plot, pair, label: false)
          place_square(plot, pair) if template == "triangle_coin"
        end

        def draw_arc(plot, origin, radius, x, y, active)
          angle = Math.atan2(y, x) * 180 / Math::PI
          start, finish = [[angle - 18, 0].max, [angle + 18, 180].min]
          return plot.angle(origin, radius, start, finish, "trace dash") unless active

          plot.angle(origin, radius, start, finish, "swept-arc", pathLength: 1)
          plot.tools.compass(origin, plot.ray(origin, finish, radius), sweep: finish - start)
        end

        def place_square(plot, pair)
          vertices = [a, b, position(pair)]
          lengths = [pair.right, pair.left, base]
          # Compare at the widest corner. A visible gap remains for a
          # triangle that has no right angle.
          plot.tools.square(*vertices.rotate(lengths.index(lengths.max)))
        end

        def close_triangle(plot, pair, label: true)
          x, y = position(pair)
          plot.polygon([a, b, [x, y]])
          plot.dot(x, y)
          plot.text(x, y - 0.62 * plot.size, "C") if label
          plot.caption = "AC = #{pair.left} cm · BC = #{pair.right} cm"
        end
      end
    end
  end
end
