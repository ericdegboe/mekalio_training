# frozen_string_literal: true

module MekaV2
  module Pupil
    class TextReadingPage < ReadingPage
      UNIT_ARTWORK = ReadingLayout::BY_UNIT.transform_values { "book.png" }.freeze
      REPRESENTATIONS = { cross_table: %w[cross], compare: %w[compare pair pairs together sides],
        sequence: %w[parts steps path], speech: %w[roles] }.freeze
      VIEWS = { base: "Revenir au texte", compare: "Rapprocher des passages", sequence: "Ordonner les cartes",
        cross_table: "Croiser les indices", speech: "Distinguer les paroles", profiles: "Séparer les portraits" }.freeze
      DESCRIPTIONS = { base: "Texte de départ.", compare: "Passages à rapprocher pour les comparer.",
        sequence: "Cartes à ordonner sur le brouillon.", cross_table: "Tableau des propositions et des phrases numérotées.",
        speech: "Répliques à relier aux indices.", profiles: "Portraits séparés, avec la note à relire." }.freeze
      LINK_CUES = %w[author link match names back action links join].freeze
      PENCIL_CUES = %w[bounds edges lines chunks pause].freeze
      COMPACT_LAYOUTS = %i[text words phrasing links].freeze

      def self.matches?(exercise) = ReadingLayout.kind(exercise) == :text_reading
      def layout = ReadingLayout.layout(@task.exercise)
      def demonstration(support) = PassageDemonstration.new(support)
      def passage = @passage ||= ReadingPassage.new(@task, text: source_text)
      def show_original? = numbered? || passage.framed? || passage.parameters.key?("underlined_word")

      def worked_steps(steps)
        return steps unless passage.parameters.key?("cover_0")

        ReadingDocument.book_steps(steps, @task.exercise.payload.dig("steps", 0, "data"))
      end

      def alternate_views
        return super | [:profiles] if passage.object_profiles?
        return super | [:compare] if layout == :steps && targets.include?("path")

        super
      end

      def workspace(view, moves)
        mode = view == :base ? initial_workspace : view
        return unless mode
        return EvidenceTable.new(self, moves) if mode == :cross_table

        PassageWorkspace.new(self, mode, moves)
      end

      def initial_workspace
        return :timeline if layout == :steps
        return :links if %i[linked_text speech].include?(layout) || targets.intersect?(LINK_CUES)
        return :mark if targets.intersect?(PENCIL_CUES)
        return if COMPACT_LAYOUTS.include?(layout) && !pair? && !multiple? && compact_family?

        layout == :links ? :links : :mark
      end

      private

      def source_text
        exercise = @task.exercise
        source = exercise.payload.dig("source", "support", "text")
        document = ReaderBoard.document(exercise)&.fetch("document")
        return source unless document

        cards = document.fetch("cards").map { |card| card.join("\n") }
        [source, document["title"], *cards].compact_blank.join("\n\n")
      end

      def compact_family?
        return @compact if defined?(@compact)

        @compact = ReadingLayout.short_family?(@task.exercise, passage.text)
      end
    end
  end
end
