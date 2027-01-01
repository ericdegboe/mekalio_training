# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # A list of adjacent panels is shared by cube, box and prism nets.
      class NetBand < Sketch
        Panel = Data.define(:x, :y, :width, :height) do
          def centre = [x + width / 2.0, y + height / 2.0]
          def edge(above) = above ? y : y + height
        end
        attr_reader :panels

        def initialize(widths, heights, room:, names: nil)
          super(widths.sum, heights.max + room * 2, inset: widths.sum / 14.0)
          @panels = widths.each_with_index.map do |w, i|
            h = heights.fetch(i)
            panel = Panel.new(widths.take(i).sum, room + heights.max - h, w, h)
            tagged(panel, names ? names.fetch(i) : (i + 1).to_s)
            panel
          end
        end

        def attach(i, above, depth, label: nil, width: nil, css: "shape")
          panel = panels.fetch(i)
          y = panel.edge(above) - (above ? depth : 0)
          tagged(Panel.new(panel.x, y, width || panel.width, depth), label, css)
        end

        def flap(i, above, pair, css)
          panel = panels.fetch(i)
          x = panel.x
          y = panel.edge(above)
          tip = [x + pair.x, y + (above ? -pair.y : pair.y)]
          polygon([[x, y], [x + panel.width, y], tip], css)
          target(x + pair.x / 2.0, (y + tip.last) / 2.0, "Base #{above ? 'en haut' : 'en bas'} · #{i + 1}")
        end

        def emphasize(i)
          p = panels.fetch(i)
          rect(p.x, p.y, p.width, p.height, "trace")
        end

        private

        def tagged(panel, name, css = "shape")
          rect(panel.x, panel.y, panel.width, panel.height, css)
          text(*panel.centre, name) if name
          target(*panel.centre, "Face #{name || targets.size + 1}")
        end
      end
    end
  end
end
