# frozen_string_literal: true

module MekaV2
  module Pupil
    # This is the inventory of *implemented* views. A catalogue suggestion
    # alone never enables an action. Their names stay on the Rails side.
    class AdaptiveSupport
      include PilotInstruments
      include PilotPanels

      PILOTS = PilotPanels::PILOTS
      VIEWS = PilotPanels::VIEWS.merge(NotebookRegistry::PAGES.transform_values { |page| page::VIEWS }).freeze
      class Unavailable < StandardError; end

      attr_reader :task, :study, :kind, :view, :step, :theme, :pilot, :notebook_page, :draft

      def self.for(task, study, theme: "light")
        exercise = task.exercise
        kind = NotebookRegistry.resolve(task)
        if study.persisted?
          return unless kind && NotebookRegistry.renderable?(exercise)

          return new(task, study, nil, theme, kind: kind)
        end

        # Only the local lab can replay the historical, signed pilot. Its
        # revision must match even when the live pupil edition has changed.
        return unless Rails.env.local? && !study.resolved_variant

        id = PILOT_IDS[exercise.code]
        return unless id && TrainingPolicy.proposal["exercises"][exercise.code] == exercise.revision

        archived = PILOTS.fetch(id).last
        return if NotebookRegistry::PAGES.key?(archived) && kind != archived

        archived = kind if kind == :decoding && NotebookRegistry.current?(exercise)
        new(task, study, id, theme, kind: archived)
      rescue ReviewEvidence::Invalid
        nil
      end

      def initialize(task, study, pilot, theme, kind: PILOTS.fetch(pilot).last)
        @task, @study, @theme, @pilot = task, study, theme, pilot
        @kind = kind
        @notebook_page = NotebookRegistry::PAGES[kind]&.new(task)
        state = study.observations.grep(Hash).last || {}
        if kind == :bundles || mathematics? && notebook_page.paper?
          @draft = state.key?("paper") ? draft_class.new(state["paper"]) : draft_class.new
        end
        @view = VIEWS.fetch(kind).keys.find { |v| v.to_s == state["vue"] } || :base
        # A saved pupil desk can predate the removal of irrelevant quantity bars.
        @view = :base if mathematics? && view == :bar_model && !notebook_page.alternate_views.include?(view)
        if interactive_page? && view != :base && !notebook_page.alternate_views.include?(view)
          raise Unavailable
        end
        @step = state.fetch("pas", 0)
        @retained_moves = state.fetch("conserves", 0)
      end

      def mathematics? = kind == :math_sheet
      def draft_class = mathematics? ? Mathematics::GridDraft : CalculationDraft
      def printed_reading? = notebook_page.is_a?(PrintedReadingPage)
      def interactive_page? = notebook_page.is_a?(InteractivePage)
      def worksheet? = notebook_page.is_a?(WorksheetPage)
      def worked_example = @worked_example ||= notebook_page.demonstration(self)

      def workspace
        @workspace ||= notebook_page&.workspace(view, moves)
      end

      def mark_instruction
        return unless workspace && study.answering?
        return workspace.instruction if interactive_page?

        workspace.full? ? "Annule un geste ou efface les traits." : notebook_page.mark_instruction
      end

      def fields = notebook_page ? notebook_page.fields : task.fields
      def action_map
        available = controls
        available.map(&:first).zip(actions_for(available)).to_h
      end

      def moves = study.observations.grep(String)
      def numbers = task.support.fetch("rows").first
      def rows = task.support.fetch("rows")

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

      def pointed
        case view
        when :cross
          row, col = cursor
          [("ligne #{rows[row - 1].first}" if row.positive?), ("colonne #{task.support["columns"][col]}" if col.positive?)].compact
        when :strip then ["#{numbers[2] + step} #{numbers[1]}"]
        when :untie then [step.zero? ? "Paquet attaché" : "Paquet délié"]
        else step.positive? ? [targets.fetch(step - 1)] : []
        end
      end

      def observations
        return workspace.observations if workspace
        return notebook_page.stick_observations(moves) if kind == :bundles
        return board.fetch("observed_moves", []) if physical?
        return [] if step.zero?

        case view
        when :slide then [step == 1 ? "Repère placé à gauche" : "Repère déplacé vers la droite"]
        when :cover then [step == 1 ? "Les deux lettres ont été découvertes" : "La lettre de droite a été masquée"]
        when :untie then pointed
        when :fact, :compare then ["Étape #{step} affichée pour la comparaison"]
        else pointed.map { |label| "Repère · #{label}" }
        end
      end

      # Keep the marks on the board across a switch. Only attribute actions
      # carried out on this view to the pupil on this view.
      def gestures
        visible = observations.drop(@retained_moves)
        draft ? draft.observations + visible : visible
      end

      def description
        return "Bilan de l’exercice." if study.phase == "summary"
        notebook_page ? notebook_page.screen_description(self) : pilot_description
      end

      def bundle_actions
        keys = notebook_page.stick_actions(moves.size).keys
        action_map.to_h do |position, action|
          key = position.is_a?(Integer) ? keys.fetch(position) : position
          [key, action]
        end
      end

      def alternatives
        notebook_page ? notebook_page.alternatives(view, study) : pilot_choices(VIEWS.fetch(kind))
      end

      def options
        choices = alternatives
        return [] if choices.empty?

        [{ "ref" => "keep", "description" => "Conserver le support actuel" }] +
          choices.values.map.with_index { |description, i| { "ref" => "s#{i + 1}", "description" => description } }
      end

      def choose!(reference)
        return if reference == "keep"
        i = options.drop(1).index { |option| option["ref"] == reference }
        raise StudyFlow::Stale unless i
        board if physical?
        @view = alternatives.keys.fetch(i)
        @retained_moves = moves.size if physical? || kind == :bundles
        # The same message stays marked when switching between bubbles and rows.
        @step = 0 unless kind == :opinion
        save_state
      end

      # Object returned to the pupil is derived from exactly the same
      # enabled controls as the offline adapter, including undo / restart.
      def controls
        return physical? ? instrument_controls : pilot_controls unless notebook_page

        study.answering? ? notebook_page.controls(self) : []
      end

      def point_controls
        choices_with_reset(targets.map.with_index(1) { |label, n| [n, "Pointer · #{label}"] })
      end

      def tools
        physical? ? instrument_tools : controls.map(&:last)
      end

      def actions = actions_for(controls)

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
          @draft = draft_class.new(values)
          save_state
        else
          raise StudyFlow::Stale unless values == []

          apply_control(position)
        end
      end

      private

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
        if notebook_page && alternatives.key?(position)
          @view = position
          save_state
        elsif kind == :bundles
          save_state(notebook_page.move_sticks(moves, position))
        elsif workspace
          save_state(workspace.apply(position))
        elsif physical?
          updated, @board, = BoardGesture.apply(task.exercise, theme: theme, moves: moves,
            board: board, position: position, values: [])
          save_state(updated)
        else
          @step = position
          save_state
        end
      end

      def targets = kind == :opinion ? rows.map(&:second) : pilot_targets

      def marked(text)
        pointed.empty? ? text : "#{text} Repère sur #{pointed.join(" et ")}."
      end

      def choices_with_reset(choices)
        return [] if choices.empty?
        choices << [0, "Effacer le repère"] if step.positive?
        choices.reject { |n, _| n == step }
      end

      def save_state(positions = moves)
        @workspace = nil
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
