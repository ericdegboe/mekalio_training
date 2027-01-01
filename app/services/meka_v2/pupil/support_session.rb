# frozen_string_literal: true

module MekaV2
  module Pupil
    # A single action protocol and observation log for pupil pages and signed
    # replays. Implementations supply the visible controls and how they move.
    class SupportSession
      attr_reader :task, :study, :kind, :view, :step, :theme, :notebook_page, :draft

      def initialize(task, study, kind:, theme:, views:, page: nil)
        @task, @study, @kind, @theme = task, study, kind, theme
        @notebook_page = page
        state = study.observations.grep(Hash).last || {}
        if (type = page&.draft_class)
          @draft = state.key?("paper") ? type.new(state["paper"]) : type.new
        end
        @view = views.keys.find { |v| v.to_s == state["vue"] } || :base
        @step = state.fetch("pas", 0)
        @retained_moves = state.fetch("conserves", 0)
      end

      def board = ReaderBoard::EMPTY
      def mathematics? = kind == :math_sheet
      def interactive_page? = notebook_page.is_a?(InteractivePage)
      def printed_reading? = notebook_page.is_a?(PrintedReadingPage)
      def worksheet? = notebook_page.is_a?(WorksheetPage)
      def tools = controls.map(&:last)
      def actions = actions_for(controls)

      def action_map
        available = controls
        available.map(&:first).zip(actions_for(available)).to_h
      end

      def moves = study.observations.grep(String)
      def numbers = task.support.fetch("rows").first
      def rows = task.support.fetch("rows")

      def pointed
        step.positive? ? [targets.fetch(step - 1)] : []
      end

      def observations
        pointed.map { |label| "Repère · #{label}" }
      end

      # Keep the marks on the board across a switch. Only attribute actions
      # carried out on this view to the pupil on this view.
      def gestures
        visible = observations.drop(@retained_moves)
        draft ? draft.observations + visible : visible
      end

      def description
        return "Bilan de l’exercice." if study.phase == "summary"
        screen_description
      end

      def options
        choices = view_choices
        return [] if choices.empty?

        [{ "ref" => "keep", "description" => "Conserver le support actuel" }] + choices.values
      end

      def choose!(reference)
        return if reference == "keep"

        target, = view_choices.find { |_, option| option.fetch("ref") == reference }
        raise StudyFlow::Stale unless target

        switch_to(target)
        save_state
      end

      def point_controls
        choices_with_reset(targets.map.with_index(1) { |label, n| [n, "Pointer · #{label}"] })
      end

      # The pupil form and the signed workshop use the very same action
      # as the JSONL replay. A view switch never submits a graded answer.
      def draft_event(lines)
        return if lines.nil?
        action = action_map[:write]
        raise StudyFlow::Stale unless draft && action
        return if lines == draft.lines

        { "type" => "gesture", "action" => action.fetch("ref"), "values" => lines }
      end

      def write_draft!(lines)
        event = draft_event(lines)
        act!(event["action"], values: event["values"]) if event
      end

      def act!(reference, values: [])
        raise StudyFlow::Stale unless study.answering?

        position = resolve_action(reference)
        if position == :write
          raise StudyFlow::Stale unless draft

          @draft = draft.class.new(values)
          save_state
        else
          raise StudyFlow::Stale unless values == []

          apply_control(position)
        end
      end

      private

      def view_choices
        alternatives.each_with_index.to_h do |(target, description), index|
          [target, { "ref" => "s#{index + 1}", "description" => description }]
        end
      end

      def resolve_action(reference)
        available = controls
        index = actions_for(available).index { |action| action.fetch("ref") == reference }
        raise StudyFlow::Stale unless index

        available.fetch(index).first
      end

      def actions_for(available)
        stamp = Meka::Exercise.digest([task.exercise.revision, study.phase, study.errors_count, view.to_s, step, moves, available])[0, 12]
        available.map.with_index do |(position, label), i|
          { "ref" => "a#{i + 1}-#{stamp}", "description" => label,
            "parameters" => position == :write ? CalculationDraft::PARAMETERS : [] }
        end
      end

      def apply_control(position)
        @step = position
        save_state
      end

      def choices_with_reset(choices)
        return [] if choices.empty?
        choices << [0, "Effacer le repère"] if step.positive?
        choices.reject { |n, _| n == step }
      end

      def save_state(positions = moves)
        # A view is not a gesture. Keep it out of the signed reader's move log.
        @retained_moves = [@retained_moves, positions.size].min
        state = {}
        unless view == :base && step.zero? && @retained_moves.zero?
          state.merge!("vue" => view.to_s, "pas" => step, "conserves" => @retained_moves)
        end
        state["paper"] = draft.lines if draft && !draft.empty?
        study.observations = state.empty? ? positions : positions + [state]
      end
    end
  end
end
