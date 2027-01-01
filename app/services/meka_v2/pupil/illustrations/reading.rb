# frozen_string_literal: true

module MekaV2
  module Pupil
    module Illustrations
      # A set of choices is drawn as a unit. Never single out an answer by
      # mixing studio scenes, composed scenes and the original atlas.
      class Reading
        include Drawing

        BACKDROPS = { "cour" => :courtyard, "jardin" => :garden, "terrasse" => :terrace, "chambre" => :bedroom }.freeze
        ACTIONS = %w[boit court dort mange].freeze

        def choices(material)
          return unless %w[READ-CI-6-RENDERING READ-CI-7-RENDERING].include?(material["bank"])

          scenes = material.fetch("tiles").map { |tile| picture(tile) }
          scenes if scenes.all? && scenes.uniq.size == scenes.size
        end

        private

        def picture(tile)
          case tile["kind"]
          when "strip" then strip(tile.fetch("items"))
          when "space" then SpatialScene.new(tile).picture
          when "object" then setting(tile, Objects.noun(tile.fetch("element")))
          when "motion" then motion(tile)
          when "command" then command(tile.fetch("action"), Objects.noun(tile.fetch("element")))
          end
        end

        def strip(items)
          images = items.map.with_index { |item, i| layer(Objects.noun(item), i * 120, 0, 112, 112) }
          frame(*images, width: 120 * items.size, height: 112)
        end

        def motion(tile)
          action, place = tile.values_at("action", "setting")
          return unless ACTIONS.include?(action)
          return single("#{action}-#{place}") if %w[jardin terrasse].include?(place)

          setting(tile, action == "dort" ? "dort-natte" : action)
        end

        def setting(tile, key)
          place = tile["setting"]
          return single(key) if place == "plain"

          figure = case key
          when "boit", "mange" then grounded(key, 22, 204, 196)
          when "dort-natte" then grounded(key, 14, 174, 212)
          else grounded(key, 38, 174, 164)
          end
          frame(layer(BACKDROPS[place], 0, 0, 240, 200), figure, width: 240, height: 200)
        end

        def command(action, item)
          case action
          when "lève", "pose"
            raised = action == "lève"
            frame(layer(:desk), grounded(item, 4, raised ? 91 : 139, 112),
              layer(:arrow, 117, 27, 39, 104, effect: raised ? nil : :down))
          when "montre"
            frame(layer(item, 62, 26, 100, 108), layer(:pointing_hand, 0, 50, 71, 65))
          when "cache"
            frame(layer(item, 0, 19, 126, 126), layer(:veil, 51, 16, 109, 130))
          when "colorie", "entoure"
            tool = action == "entoure" ? :circle_pencil : :colour_pencil
            frame(layer(item, 10, 27, 110, 110), layer(tool))
          end
        end
      end
    end
  end
end
