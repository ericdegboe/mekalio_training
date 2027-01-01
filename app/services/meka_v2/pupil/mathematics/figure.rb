# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Presentation objects only see the current question and public givens.
      # A worked example is passed to the template separately after grading.
      class Figure
        attr_reader :page, :view, :material
        delegate :rows, :columns, :parameters, :scene, :question, :stock, :template, to: :page

        def self.for(page, view)
          FigureLayout.for(page, page.plan[view]).new(page, view)
        end

        def initialize(page, view)
          @page, @view = page, view
          @material = page.plan[view]
        end

        def state(_marks) = description
        def display = material.display
        def pencil = material.pencil
        def label = material.paper? ? "Poser le calcul" : "Voir les données"
        def description = material.paper? ? "Une feuille quadrillée pour poser le calcul." : "Les données de l’énoncé."
        def partial = "data"
        def frame_groups(_lines) = yield
        def marks(_history) = nil
        def values = rows.first || []
        def units = page.table.fetch("units", [])

        def table
          return if columns.empty?

          @table ||= NotebookTable.new(page.table)
        end

        def needs_data?
          story = scene.delete("  ").downcase
          rows.many? || values.any? do |value|
            value.blank? || !story.include?(value.to_s.delete("  ").downcase)
          end
        end

        def text(value, index)
          unit = units[index]
          return "?" if value.nil? || value == ""
          return value.to_s unless value.is_a?(Numeric) && unit.present? && unit != "unités"

          "#{value} #{unit}"
        end

        private

        def markings(history, labels, **options)
          Marks.new(view, history, labels, **options) if pencil && labels.any?
        end
      end
    end
  end
end
