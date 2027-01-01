# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # One lookup per material. Only shapes whose meaning depends on the
      # public data need a second decision (e.g. graph vs cross-table).
      module FigureLayout
        TYPES = FamilyIndex.build(
          Bundles => "tokens.bundles", PlaceValue => "tokens.place_blocks",
          Collection => %w[tokens.objects tokens.groups picture.array picture.collection],
          Money => "tokens.coins", TenFrame => "tokens.ten_frame",
          ClockFace => "measure.clock", Liquid => "measure.liquid", Balance => "measure.balance",
          Duration => "axis.duration", Timeline => "axis.timeline", Calendar => "axis.days",
          BarPlot => %w[chart.bars chart.construct], Curve => %w[chart.points chart.timeline],
          Sectors => %w[chart.sectors chart.wheel], Pictogram => "chart.pictograms",
          Bag => "picture.bag", Scale => "map.scale", Bars => "bars.model", PartitionBar => "bars.share"
        )
        FAMILIES = { "ribbons" => Ribbons, "cards" => Cards, "calendar" => Calendar,
          "document" => Evidence }.freeze

        module_function

        def for(page, material)
          return TenFrame if material.pencil == "tokens.ten_frame"

          TYPES.fetch(material.display) do
            family = material.display.partition(".").first
            FAMILIES.fetch(family) { by_shape(family, page, material) }
          end
        end

        def by_shape(family, page, material)
          case family
          when "geometry" then GeometryLayout.for(page, material)
          when "solid" then SolidLayout.for(page)
          when "map" then MapLayout.for(page)
          when "place" then material.paper? ? Figure : PlaceValue
          when "axis" then %w[jalonner boucler espacer].include?(page.template) ? IntervalLine : NumberLine
          when "table" then cross_table?(page) ? CrossTable : Table
          when "direct" then material.pencil&.start_with?("bars.") ? Bars : Figure
          else raise ArgumentError, "Unknown math layout #{material.display}"
          end
        end

        def cross_table?(page)
          page.rows.first&.first == "case" && page.rows.last&.first == "carte"
        end
      end
    end
  end
end
