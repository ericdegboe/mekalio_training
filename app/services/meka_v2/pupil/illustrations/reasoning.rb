# frozen_string_literal: true

module MekaV2
  module Pupil
    module Illustrations
      # An illustrated strip is atomic. If a new property has no drawing,
      # keep the catalogue renderer for the entire strip.
      class Reasoning
        Panel = Data.define(:caption, :portrait, :picture)
        PORTRAITS = {
          "Yao" => "portrait-07", "Awa" => "portrait-12", "Moussa" => "portrait-11",
          "Adama" => "portrait-01", "Yaro" => "portrait-06", "Issa" => "portrait-10",
          "Fatou" => "portrait-05", "Safi" => "portrait-03"
        }.freeze

        def initialize
          @objects = Objects.new
          @scenes = Scenes.new
        end

        def panels(material)
          rows = material.dig("support", "rows")
          return unless rows.present?

          panels = rows.map.with_index { |row, i| panel(material.fetch("family"), row, i) }
          panels if panels.all? { |entry| entry&.picture }
        end

        private

        def panel(family, row, index)
          label, subject, *traits = row
          case family
          when "belongings"
            named(label, subject, @scenes.belonging(label.sub(/\s+\d+\z/, ""), traits.first))
          when "window"
            named(label, subject, @scenes.contents(*traits))
          when "prediction"
            name = label.split.last if index.zero?
            Panel.new(label, PORTRAITS[name], @scenes.event(subject))
          when "story"
            Panel.new(label, nil, @scenes.moment(subject))
          when "rhythm"
            Panel.new((index + 1).to_s, nil, @objects.object(subject))
          when "odd", "sort"
            Panel.new(label, nil, @objects.object(subject))
          when "detail"
            noun = label.sub(/\s+\d+\z/, "")
            Panel.new(label, nil, @objects.described(noun, row.drop(1)))
          when "compare", "twin"
            Panel.new(label, nil, @objects.described(subject, traits))
          end
        end

        def named(label, name, picture)
          Panel.new("#{label} · #{name}", PORTRAITS[name], picture)
        end
      end
    end
  end
end
