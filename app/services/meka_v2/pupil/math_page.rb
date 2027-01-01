# frozen_string_literal: true

module MekaV2
  module Pupil
    # One desk, one answer form. The active support is free to change, but
    # the exercise, the calculation and each layer of marks keep their identity.
    class MathPage < WorksheetPage
      VIEWS = { base: "Revenir à l’exercice", concrete: "Voir le matériel", bar_model: "Dessiner en barres",
        pictorial: "Voir le dessin", strip: "Suivre les jours", untie: "Délier un paquet",
        partition: "Déplacer les séparations", week_cycle: "Voir la roue des jours",
        units: "Comparer par carreaux", profile: "Comparer sur un quadrillage",
        pattern: "Recomposer le motif" }.freeze

      def self.compatible?(task)
        Mathematics::Catalogue.for(task.exercise).present? && task.fields.any? && task.steps.present?
      end

      def plan = @plan ||= Mathematics::Plan.new(task, targets)
      def title = table["title"].presence || task.exercise.curriculum_unit.title

      # Keep scales and rules. A bare object name already in the story can
      # give way to the action, or to the story itself for a direct problem.
      def heading
        objects = counted_objects
        return title unless objects || table["title"].blank?
        return scene if short_instruction?(scene)
        return question if short_instruction?(question)
        return title unless objects
        return "Compare les quantités." if %w[comparison two_sides].include?(stock&.kind)

        return "Compte #{objects}." if task.counting_bowl? || %w[change rows addition removal].include?(stock&.kind)

        # A story may ask what to look for without doing any arithmetic.
        # In that case the story can stand on its own.
        title if scene.blank?
      end

      # Keep the Rails form and its public tutor projection in the same order.
      # Only change the displayed labels, never the stored fields or values.
      def fields
        return super unless (prompts = change_questions)

        @fields ||= super.zip(prompts).map { |field, prompt| field.merge("label" => prompt) }
      end

      def question_line = (super unless change_questions)

      def illustration = "pencil.png"
      def table = @table ||= task.support || {}
      def rows = table.fetch("rows", [])
      def columns = table.fetch("columns", [])
      def parameters = task.data_parameters
      def stock = plan.stock
      def paper? = plan.paper?
      def draft_class = (Mathematics::GridDraft if paper?)
      def alternate_views = plan.alternate_views
      def workspace(view, moves) = figure(view).marks(moves)
      def presentation(view) = plan[view].display
      def demonstration(support) = Mathematics::WorkedExample.new(support)

      def figure(view)
        @figures ||= {}
        @figures[view] ||= Mathematics::Figure.for(self, view)
      end

      def support_label(view, marks) = figure(view).state(marks)

      def statement
        [super, *task.estimation&.observations].join("\n")
      end

      def alternatives(view, study)
        super.to_h do |slot, title|
          [slot, slot == :concrete ? figure(slot).label : title]
        end
      end

      def controls(support)
        view = support.view
        picks = alternatives(view, support.study)
        picks = picks.slice(:concrete) if view == :base && support.study.errors_count.zero?
        writing = plan[view].paper? ? [[:write, CalculationDraft::LABEL]] : []
        (support.workspace&.controls || []) + writing + picks.to_a
      end

      private

      def counted_objects
        label = (stock&.title.presence || title).to_s.delete_suffix(".").downcase
        noun = label[/\Ales (\p{L}+)(?: du \p{L}+)?\z/, 1]
        return unless Mathematics::Objects::FORMS.key?(noun)

        label if [scene, question].any? { |line| line.downcase.split(/\P{L}+/).include?(noun) }
      end

      def change_questions
        return unless stock&.kind == "change" && task.fields.many?

        parts = question.split(/(?<=\?)\s+/)
        parts if parts.size == task.fields.size && parts.uniq == parts && parts.all? { |text| text.end_with?("?") }
      end
    end
  end
end
