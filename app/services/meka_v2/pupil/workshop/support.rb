# frozen_string_literal: true

module MekaV2
  module Pupil
    module Workshop
      # Instruments and panel steps only exist for the historical signed boards.
      class Support < SupportSession
        include Instruments
        include Panels

        def initialize(task, study, kind:, theme:)
          super(task, study, kind: kind, theme: theme, views: VIEWS.fetch(kind))
        end

        def tutor = Guidance.new(self)
        def visual_steps = Demonstration.new(self).steps
        def fields = task.fields
        def controls = physical? ? instrument_controls : panel_controls
        def alternatives = panel_choices(VIEWS.fetch(kind))
        def tools = physical? ? instrument_tools : super

        def statement
          text = task.steps_for(board).flat_map { |s| s.values_at("scene", "prompt") }.compact_blank
          text << visible_letters.join(" → ") if kind == :letters
          text << task.support.fetch("text") if %i[directions portraits].include?(kind)
          text.join("\n")
        end

        def pointed
          case view
          when :cross
            row, col = cursor
            [("ligne #{rows[row - 1].first}" if row.positive?), ("colonne #{task.support["columns"][col]}" if col.positive?)].compact
          when :strip then ["#{numbers[2] + step} #{numbers[1]}"]
          when :untie then [step.zero? ? "Paquet attaché" : "Paquet délié"]
          else super
          end
        end

        def observations
          return board.fetch("observed_moves", []) if physical?
          return [] if step.zero?

          case view
          when :slide then [step == 1 ? "Repère placé à gauche" : "Repère déplacé vers la droite"]
          when :cover then [step == 1 ? "Les deux lettres ont été découvertes" : "La lettre de droite a été masquée"]
          when :untie then pointed
          when :fact, :compare then ["Étape #{step} affichée pour la comparaison"]
          else super
          end
        end

        private

        def switch_to(target)
          if physical?
            board
            @retained_moves = moves.size
          end
          @view = target
          @step = 0
        end

        def apply_control(position)
          return super unless physical?

          updated, @board, = BoardGesture.apply(task.exercise, theme: theme, moves: moves,
            board: board, position: position, values: [])
          save_state(updated)
        end
      end
    end
  end
end
