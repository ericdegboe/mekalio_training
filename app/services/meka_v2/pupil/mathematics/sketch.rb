# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Geometry in logical units. Only this renderer knows the SVG palette.
      # The same coordinates serve touch, keyboard and the signed Rails replay.
      class Sketch
        Shape = Data.define(:kind, :attrs, :content)
        Point = Data.define(:x, :y, :label)
        attr_reader :width, :height, :shapes, :targets, :inset
        attr_accessor :caption, :join, :instrument

        def initialize(width, height, inset: 0.85, join: false)
          @width, @height, @inset, @join = width, height, inset, join
          @shapes, @targets = [], []
        end

        def initialize_copy(other)
          super
          @shapes = other.shapes.dup
        end

        def tools = DraftingTools.new(self)
        def viewport = [-inset, -inset, width + 2 * inset, height + 2 * inset].join(" ")
        def size = ([width, height].max + inset * 2) / 11.7
        def target(x, y, label) = targets << Point.new(x, y, label)
        def line(x1, y1, x2, y2, css = "stroke")
          draw(:line, { x1: x1, y1: y1, x2: x2, y2: y2 }, css)
        end

        def rect(x, y, w, h, css = "stroke")
          draw(:rect, { x: x, y: y, width: w, height: h }, css)
        end

        def circle(x, y, radius, css = "stroke")
          draw(:circle, { cx: x, cy: y, r: radius }, css)
        end

        def dot(x, y, css = "pin") = circle(x, y, size * 0.13, css)
        def polygon(points, css = "shape") = draw(:polygon, { points: points.map { |p| p.join(",") }.join(" ") }, css)
        def path(data, css = "stroke", **attrs) = draw(:path, attrs.merge(d: data), css)

        def text(x, y, message, css = "ink", scale: 1)
          draw(:text, { x: x, y: y, "font-size": size * 0.56 * scale }, css, message)
        end

        def picture(x, y, name, length)
          draw(:image, { x: x - length / 2.0, y: y - length / 2.0, width: length, height: length }, nil, name)
        end

        def ray(centre, angle, length)
          radians = angle * Math::PI / 180
          [centre[0] + length * Math.cos(radians), centre[1] - length * Math.sin(radians)]
        end

        def diameter(centre, angle, radius, css = "stroke")
          line(*ray(centre, angle, radius), *ray(centre, angle + 180, radius), css)
        end

        def angle(centre, radius, start, finish, css = "trace", **attrs)
          a = ray(centre, start, radius)
          b = ray(centre, finish, radius)
          large = (finish - start).abs > 180 ? 1 : 0
          sweep = start < finish ? 0 : 1
          path("M #{a.join(' ')} A #{radius} #{radius} 0 #{large} #{sweep} #{b.join(' ')}", css, **attrs)
        end

        def grid(step = 1, x: 0, y: 0, w: width, h: height)
          x.step(x + w, step) { |n| line(n, y, n, y + h, "guide") }
          y.step(y + h, step) { |n| line(x, n, x + w, n, "guide") }
        end

        def axes
          grid
          line(0, 0, 0, height)
          line(0, height, width, height)
          (0..width).each { |n| text(n, height + 0.55, n) }
          (1..height).each { |n| text(-0.55, height - n, n) }
        end

        def highlight(indices)
          stroke = indices.map { |i| targets.fetch(i) }
          stroke.each_cons(2) { |a, b| line(a.x, a.y, b.x, b.y, "trace") } if join
          stroke.each { |p| circle(p.x, p.y, size * 0.4, "trace") }
        end

        private

        def draw(kind, attrs, css, content = nil)
          shapes << Shape.new(kind, attrs.merge(class: css), content)
        end
      end
    end
  end
end
