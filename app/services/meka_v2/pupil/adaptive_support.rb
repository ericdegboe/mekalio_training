# frozen_string_literal: true

module MekaV2
  module Pupil
    # Pupil sessions resolve solely from the active exercise and its template.
    class AdaptiveSupport < SupportSession
      class Unavailable < StandardError; end

      def self.for(task, study, theme: "light")
        return unless study.persisted?

        kind = NotebookRegistry.resolve(task)
        return unless kind && NotebookRegistry.renderable?(task.exercise)

        new(task, study, kind: kind, theme: theme)
      rescue ReviewEvidence::Invalid
        nil
      end

      def initialize(task, study, kind:, theme: "light")
        page = NotebookRegistry::PAGES.fetch(kind)
        super(task, study, kind: kind, theme: theme, views: page::VIEWS, page: page.new(task))
        validate_view!
      end

      def tutor = PracticeTutor.new(self)
      def visual_steps = VisualDemonstration.new(self).steps
      def fields = notebook_page.fields
      def controls = study.answering? ? notebook_page.controls(self) : []
      def alternatives = notebook_page.alternatives(view, study)

      def worked_example = @worked_example ||= notebook_page.demonstration(self)

      def workspace
        @workspace ||= notebook_page.workspace(view, moves)
      end

      def statement
        page = notebook_page
        return [page.statement, mark_instruction].compact.join("\n") if worksheet? || printed_reading?
        if draft
          text = [page.heading, page.context_line, page.question_line]
          text << page.instruction(observations.size) if study.phase == "exercise" && view == :split
          return text.compact.join("\n")
        end
        return page.title unless study.phase == "exercise"

        [page.title, page.instruction(view, step.positive?)].join("\n")
      end

      def mark_instruction
        return unless workspace && study.answering?
        return workspace.instruction if interactive_page?

        workspace.full? ? "Annule un geste ou efface les traits." : notebook_page.mark_instruction
      end

      # These lookups are only for the solved frames. None depends
      # on the order of the options or the location of a cell in the grid.
      def opinion_messages
        raise Unavailable unless study.phase == "demonstration"
        controls = task.exercise.payload.dig("correction", "controls")
        event = controls.find { |control| control["field"] == "event" }&.fetch("reference")
        report, opinion = rows.partition { |row| row.first == event }
        raise Unavailable unless report.one? && opinion.one?
        [report.first, opinion.first]
      end

      def opinion_cue
        words = opinion_messages.last.last
        words[/\b(?:Pour moi|Je trouve|J’ai adoré|J’aime|Je n’aime pas|ne me plaît pas)\b/i] || words.delete_suffix(".")
      end

      def observations
        return workspace.observations if workspace
        return notebook_page.stick_observations(moves) if kind == :bundles

        super
      end

      def bundle_actions
        keys = notebook_page.stick_actions(moves.size).keys
        action_map.to_h do |position, action|
          key = position.is_a?(Integer) ? keys.fetch(position) : position
          [key, action]
        end
      end

      private

      def screen_description = notebook_page.screen_description(self)
      def targets = rows.map(&:second)

      def validate_view!
        return unless interactive_page? && view != :base && !notebook_page.alternate_views.include?(view)

        # A saved quantity bar may cease to apply when the quantities change.
        raise Unavailable unless mathematics? && view == :bar_model

        @view = :base
      end

      def switch_to(target)
        @view = target
        @retained_moves = moves.size if kind == :bundles
        # The same message stays marked when switching between bubbles and rows.
        @step = 0 unless kind == :opinion
      end

      def apply_control(position)
        if alternatives.key?(position)
          @view = position
          save_state
        elsif kind == :bundles
          save_state(notebook_page.move_sticks(moves, position))
        elsif workspace
          save_state(workspace.apply(position))
        else
          super
        end
      end

      def save_state(positions = moves)
        @workspace = nil
        super
      end
    end
  end
end
