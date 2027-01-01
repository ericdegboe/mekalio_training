# frozen_string_literal: true

module MekaV2
  module Pupil
    # Select the printed task by its catalogue policy and its public shape.
    # Letter joining and CI spelling retain their more specific renderers.
    class DirectReadingPage < ReadingPage
      UNIT_ARTWORK = { "R-CI-D03" => "book.png" }.freeze
      WORD_BOUNDARIES = %w[space_tokens edge_position adjacent_without_skipping only_full_tokens moved_token adjacent_pair].freeze
      REPRESENTATIONS = { aligned_words: %w[aligned compare side pair], pieces: %w[pieces] }.freeze
      VIEWS = { base: "Revenir au texte", aligned_words: "Comparer les éléments", pieces: "Assembler les morceaux" }.freeze

      def self.matches?(exercise)
        unit = exercise.curriculum_unit
        return false unless unit&.subject == "READ" && exercise.template_payload.is_a?(Hash)
        return false if exercise.template_payload["family"].blank?

        case unit.channel_policy&.dig("mode")
        when "decoding" then true
        when "print_awareness"
          Array(exercise.template_payload&.dig("constraints")).intersect?(WORD_BOUNDARIES)
        else false
        end
      end

      DESCRIPTIONS = { base: "Texte de départ.", aligned_words: "Éléments rapprochés pour les comparer.",
        pieces: "Morceaux à assembler sur le brouillon." }.freeze

      def valid_material? = super && lines.none?(&:blank?)
      def counters? = targets.include?("counters")

      def workspace(view, moves)
        return if view == :base && !counters?

        ReadingWorkspace.new(self, view, moves)
      end
    end
  end
end
