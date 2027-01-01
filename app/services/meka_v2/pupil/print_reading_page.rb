# frozen_string_literal: true

module MekaV2
  module Pupil
    # First encounters with print. An ink card is an actual catalogue
    # stroke. A printed case keeps its position even if two words match.
    class PrintReadingPage < ReadingPage
      REPRESENTATIONS = { compare: %w[pair] }.freeze
      VIEWS = { base: "Revenir au modèle", compare: "Comparer les mots" }.freeze
      DESCRIPTIONS = { base: "Modèle et ligne de lecture.", compare: "Mots rapprochés du modèle." }.freeze

      def self.matches?(exercise) = ReadingLayout.kind(exercise) == :print_reading
      def letters? = ReadingLayout::BY_UNIT.fetch(@task.exercise.curriculum_unit.code) == :letters
      def print_cards? = true
      def demonstration(support) = PassageDemonstration.new(support)
      def models = @models ||= @task.letter_models
      def cards(field) = (@cards ||= {})[field.fetch("id")] ||= @task.vector_material(field, fields.index(field))
      def ink? = passage.parameters.key?("baseline")

      def valid_material?
        return false unless super && lines.none?(&:blank?)
        return true unless ink?

        valid_ink?(models, lines.size) && fields.all? { |field| valid_ink?(cards(field), field["options"].size) }
      end

      def workspace(view, moves)
        PassageWorkspace.new(self, :print, moves) if view == :compare
      end

      def weight(field, index)
        row = numbered? ? "line#{lines.size}" : field.fetch("id")
        passage.parameters["weight_#{row}_#{index + 1}"]
      end

      def choice_label(value, field = fields.first)
        label = super(value)
        index = field.fetch("options").index(value)
        return label unless index

        case weight(field, index)
        when "bold" then "[gras: #{label}]"
        when "regular" then "[normal: #{label}]"
        else label
        end
      end

      private

      def valid_ink?(ink, count)
        return false unless ink && ink.dig("style", "view_box").present?

        paths = ink.fetch("paths")
        paths.size == count && paths.all? { |path| path.is_a?(String) && path.start_with?("M") }
      end
    end
  end
end
