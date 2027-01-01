# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # A recipe declares the shape of a lesson or template. The drawing and
      # quantities are deliberately absent. They belong to the current request.
      module Catalogue
        Material = Data.define(:display, :pencil) do
          def self.from(row) = new(row.fetch("display"), row["pencil"])
          def cut? = pencil == "ribbons.cut"
          def paper? = pencil == "paper.grid"
        end

        Recipe = Data.define(:initial, :concrete, :collection)

        def self.load_recipes
          path = Rails.root.join("config/meka/math_pages.yml")
          index = {}
          YAML.safe_load_file(path, freeze: true).each do |row|
            recipe = Recipe.new(Material.from(row), row["concrete"] && Material.from(row.fetch("concrete")), row["collection"])
            keys = Array(row["units"]).map { |unit| [unit, nil] }
            row.fetch("templates", {}).each do |unit, names|
              keys.concat(names.map { |name| [unit, name] })
            end
            keys.each do |key|
              raise ArgumentError, "Duplicate math layout #{key.inspect}" if index.key?(key)

              index[key] = recipe
            end
          end
          index.freeze
        end

        INDEX = load_recipes
        CALCULATION = Recipe.new(Material.new("direct.data", "paper.grid"), nil, nil)
        private_class_method :load_recipes

        def self.for(exercise)
          unit = exercise.curriculum_unit.code
          family = exercise.template_payload&.dig("family")
          INDEX[[unit, family]] || INDEX[[unit, nil]] || calculation(exercise)
        end

        # A new arithmetic unit may use ordinary graph paper straight away.
        # Do not infer an instrument, a scale or a hidden operand from a title.
        def self.calculation(exercise)
          unit = exercise.curriculum_unit
          return unless unit.subject == "MATH" && unit.domain == "calculation_and_operations"
          return unless unit.channel_policy&.dig("mode") == "math" && exercise.template_engine == "math_declarative"
          return if exercise.template_payload&.dig("family").blank?

          source = exercise.payload.dig("source", "support")
          return unless source.is_a?(Hash) && source["type"] == "tableau"

          columns, rows = source.values_at("columns", "rows")
          return unless columns.is_a?(Array) && columns.any? && rows.is_a?(Array) && rows.any?
          return unless rows.all? { |row| row.is_a?(Array) && row.size == columns.size && row.all?(Numeric) }

          fields = exercise.payload.dig("interaction", "fields")
          return unless fields.is_a?(Array) && fields.any?

          CALCULATION if fields.all? { |field| field.is_a?(Hash) && %w[entier decimal fraction].include?(field["type"]) }
        end
        private_class_method :calculation
      end
    end
  end
end
