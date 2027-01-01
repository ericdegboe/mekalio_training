# frozen_string_literal: true

module MekaV2
  module Pupil
    class ReasoningPage < WorksheetPage
      VIEWS = { base: "Revenir au document", structured: "Voir en tableau", pictorial: "Voir la scène",
        fact: "Relire les phrases", compare: "Comparer les étapes" }.freeze
      DESCRIPTIONS = { base: "Document de départ.", structured: "Les mêmes données en tableau.",
        pictorial: "Les éléments de la scène.", fact: "Les phrases de départ.", compare: "Étapes en regard." }.freeze

      def self.compatible?(task)
        return false unless task.exercise.curriculum_unit.subject == "CT"

        new(task).valid_material?
      end

      def valid_material?
        layout.mode && title.present? && table.valid? && fields.all? do |field|
          %w[choix selection_multiple].include?(field["type"]) && field["options"].is_a?(Array) && field["options"].many?
        end
      end

      def demonstration(support) = ReasoningExample.new(support)
      def layout = @layout ||= ReasoningLayout.new(template, @task.exercise.curriculum_unit)
      def title = table.title
      def heading
        return "Repère ce qui se répète." if repeating_strip?
        return scene if illustrated_panels && short_instruction?(scene) && !%w[compare odd].include?(template)
        return question if short_instruction?(question)

        title
      end

      def context_line
        return if repeating_strip? || (illustrated_panels && template == "story" && heading == question)

        super
      end

      def question_line
        return if repeating_strip? || (illustrated_panels && heading == scene && %w[twin sort detail window].include?(template))

        super
      end

      def illustration = "book.png"
      def alternate_views = @alternate_views ||= layout.alternatives(targets)
      def table = @table ||= NotebookTable.new(public_material)
      def statement = [super, table.text.delete_prefix(title).strip].join("\n")
      def illustrated?(mode) = %i[scene sort pattern route parcel legend].include?(mode)
      def pictures = @pictures ||= ReasoningPicture.new(self)
      def repeating_strip? = layout.mode == :pattern && table.columns.size == 2 && illustrated_panels.present?

      # Only use a drawing in place of a complete row when it actually
      # conveys every property. A delivery rule or a forecast still needs text.
      def picture_rows?(mode)
        return repeating_strip? if mode == :pattern
        return false unless %i[scene sort].include?(mode)
        return true if native_scene

        pictures.complete_rows?
      end

      def native_scene
        return @native_scene if defined?(@native_scene)

        @native_scene = task.native_board
      end

      def illustrated_panels
        return @illustrated_panels if defined?(@illustrated_panels)

        @illustrated_panels = Illustrations::Reasoning.new.panels(native_scene) if native_scene
      end

      def presentation(view)
        { structured: :table, pictorial: :scene, fact: :evidence }.fetch(view) { view == :base ? layout.mode : view }
      end

      def workspace(view, moves)
        mode = view == :base ? layout.initial_pencil : { structured: :grid, pictorial: :picture }.fetch(view, presentation(view))
        return unless mode

        panels = %i[picture pattern].include?(mode) && picture_rows?(presentation(view))
        ReasoningMarks.new(table, moves, mode, view, panels: panels)
      end

      private

      # The private source table identifies kinds of evidence in its headers.
      # Use the public parcel instead, with its visible colour and spoken claim.
      def public_material
        data = @task.support
        return data unless data["type"] == "livraison"

        { "title" => "Une livraison avec #{data.fetch('speaker')}", "columns" => ["Source", "Information"],
          "rows" => [["Dessin", "Le #{data.fetch('object')} est #{data.fetch('colour')}"],
            [data.fetch("speaker"), "« #{data.fetch('quote')} »"], ["Règle", data.fetch("rule")]] }
      end
    end
  end
end
