# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # A metre, a square metre and a cubic metre have one, two and three
      # columns per step respectively. Equal units share the same heading.
      class MeasureScale
        MASS = %w[t q — kg hg dag g dg cg mg].freeze
        LITRES = %w[hL daL L dL cL mL].freeze
        LENGTH = %w[km hm dam m dm cm mm].freeze
        AREA = %w[km² hm² dam² m² dm² cm² mm²].freeze
        attr_reader :headings, :width

        def self.common_lengths(values, units)
          ranks = units.map { |name| LENGTH.index(name) }
          values.zip(ranks).map { |length, rank| length * 10**(ranks.max - rank) }
        end

        def initialize(page)
          @page = page
          @width = 1
          @headings = choose
        end

        def quantity
          number, unit = measures.first
          [number, position(unit)] if number
        end

        def target
          targets.filter_map { |unit| position(unit) }.first
        end

        def position(unit)
          headings.index { |heading| heading.split(" · ").include?(unit) }
        end

        # Use explicit units from the support. In French, scanning the
        # whole question for "t" also matches the liaison in "reste-t-il".
        def measures
          @measures ||= @page.rows.flat_map do |row|
            row.each_with_index.filter_map { |value, i| measure(value, i) }
          end
        end

        private

        def measure(value, index)
          text = value.to_s
          unit = @page.table.fetch("units", [])[index].presence || unit_in_heading(index)
          match = /\A(\d[\d  ,.]*)\s*([^\d\s,.]+)\z/.match(text)
          text, unit = match.captures if match
          [text.strip, unit] if unit.present? && text.match?(/\A\d[\d  ,.]*\z/)
        end

        def unit_in_heading(index)
          label = @page.columns[index].to_s
          label == "Mètres entiers" ? "m" : label[/ en (\S+)\z/, 1]
        end

        def targets
          @targets ||= begin
            names = @page.fields.pluck("unit").compact_blank
            names.concat(@page.rows.first.last.split(/,\s*/)) if @page.columns.last.to_s.start_with?("Unité demandée", "Unités demandées")
            names.uniq
          end
        end

        def choose
          return cubes if units.any? { |name| name.end_with?("³") }
          return surfaces if units.intersect?(AREA) || land?
          return MASS if units.intersect?(MASS)
          return LITRES if units.intersect?(LITRES)

          LENGTH
        end

        def land? = units.intersect?(%w[ha a ca])

        def cubes
          @width = 3
          ["m³", "dm³ · L", "cm³ · mL", "mm³"]
        end

        def surfaces
          @width = 2
          return AREA unless land?

          ["km²", "hm² · ha", "dam² · a", "m² · ca", "dm²"]
        end

        def units = @units ||= measures.map(&:last) | targets
      end
    end
  end
end
