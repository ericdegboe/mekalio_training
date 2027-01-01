# frozen_string_literal: true

module MekaV2
  module Pupil
    module Illustrations
      # Follow the public atlas coordinates, including the two mirror images
      # of "à côté". The order of the layers carries the idea of depth.
      class SpatialScene
        include Drawing

        LANDMARKS = {
          "le banc" => "banc", "la table" => "table", "le panier" => "panier-bas", "la boîte" => "boite-ouverte",
          "le sac" => "sac", "les deux sacs" => "sac", "le seau" => "seau", "les deux seaux" => "seau"
        }.freeze

        def initialize(tile)
          @tile = tile
          @anchor = LANDMARKS[tile["landmark"]]
          @item = Objects.noun(tile.fetch("element"))
        end

        def picture
          return unless @tile["view"] == "fixed_front" && @anchor
          return unless [@tile["item_box"], *@tile["anchor_boxes"]].all? { |box| valid?(box) }

          order = Array(@tile["layers"])
          return unless order.one?("item") && order.one?("anchor") && @tile["anchor_boxes"].present?

          layers = order.flat_map do |part|
            case part
            when "anchor" then anchors
            when "item" then object
            when "rim" then anchors(:rim)
            end
          end
          cropped(layers) if layers.all?
        end

        private

        # The atlas reserves the same page for a single row and a tall scene.
        # Remove unused paper above and below without changing the geometry.
        def cropped(layers)
          top = [layers.map { |part| part.box[1] }.min - 6, 0].max
          bottom = [layers.map { |part| part.box[1] + part.box[3] }.max + 6, 200].min
          return unless bottom > top

          visible = layers.map do |part|
            x, y, width, height = part.box
            layer(part.key, x, y - top, width, height, effect: part.effect)
          end
          frame(*visible, width: 240, height: bottom - top)
        end

        def valid?(box)
          box.is_a?(Array) && box.length == 4 && box.all? { |n| n.is_a?(Numeric) && n >= 0 } && box.last(2).all?(&:positive?)
        end

        def anchors(effect = nil)
          @tile.fetch("anchor_boxes").map do |box|
            x, y, width, height = box
            case @anchor
            when "table", "banc" then layer(@anchor, x, y - 32, width, height + 62)
            when "panier-bas" then layer(@anchor, x, y + 25, width, height, effect: effect)
            else layer(@anchor, *box, effect: effect)
            end
          end
        end

        def object
          x, y, width, height = @tile.fetch("item_box")
          case @tile["relation"]
          when "sur", "sous"
            offset = @tile["relation"] == "sous" ? 5 : (@anchor == "banc" ? 37 : 14)
            grounded(@item, x - 2, y + height + offset, width + 4)
          when "dedans", "dehors"
            lift = @tile["relation"] == "dedans" ? (@anchor == "panier-bas" ? 17 : 37) : 12
            layer(@item, x - 14, y - lift, width + 28, height + 28)
          when "devant", "derrière"
            # The two silhouettes must overlap, even for a shallow bowl.
            layer(@item, x - 32, y + (@tile["relation"] == "derrière" ? 7 : -6), width + 12, height + 12)
          when "entre", "à côté de"
            layer(@item, x - 6, y - 6, width + 12, height + 12)
          end
        end
      end
    end
  end
end
