# frozen_string_literal: true

module MekaV2
  module Pupil
    module Workshop
      # Only the signed workshop reads controls from the old interactive
      # drawing. New notebook instruments own their state in Mathematics.
      module Instruments
        def physical? = %i[triangle ribbons].include?(kind)
        def board
          return ReaderBoard::EMPTY unless physical?
          @board ||= task.board(theme: theme, moves: moves)
          raise AdaptiveSupport::Unavailable, "La planche est indisponible." if @board.fetch("drawings").empty?
          @board
        end

        # The signed ribbon board has one cut control per ribbon, A then B.
        # Cutting disables its control. Undo restores it, even if the UI is renamed.
        def cut?(label)
          cuts = board.fetch("controls").each_index.reject { |i| board.dig("controls", i, "history") }
          raise AdaptiveSupport::Unavailable unless cuts.size == 2

          board.fetch("moves").fetch(cuts.fetch(%w[A B].index(label))).nil?
        end

        def compass_labels = board.fetch("visual_data").first.fetch("labels").map(&:last)

        def aperture
          # The first length label is AB. The second, when present, is the
          # actual opening shown on the reader, even if the two happen to match.
          compass_labels.grep(/\A\d+ cm\z/)[1]
        end

        def arcs
          compass_labels.filter_map do |label|
            match = /\A([AB]) · (\d+ cm)\z/.match(label)
            [match[1], match[2]] if match
          end.to_h
        end

        def graduation(index)
          board.dig("controls", index, "short").to_s[/\A(\d+) cm\z/, 1] if kind == :triangle
        end

        def linked?
          compass_labels.include?("C") && controls.none? { |position, _| graduation(position) }
        end

        def compass_state
          marks = arcs.map { |point, radius| "Arc de rayon #{radius} depuis #{point}" }
          marks << "Aucun arc tracé" if marks.empty?
          marks << "Sommet C placé" if compass_labels.include?("C")
          marks << "Côtés reliés" if linked?
          tool = aperture ? "Compas ouvert à #{aperture}" : "Compas fermé"
          (["Base AB de #{numbers[0]} cm", tool] + marks).join(". ") + "."
        end

        def compass_steps
          active = if arcs["A"] != "#{numbers[1]} cm"
            0
          elsif arcs["B"] != "#{numbers[2]} cm"
            1
          else
            2
          end
          last = linked? ? "Compare les trois côtés" : "Relie les points"
          ["Reporte AC depuis A", "Reporte BC depuis B", last].map.with_index { |name, i| [name, i == active] }
        end

        # Short labels and the current, non-clickable mark are rendered only
        # in the UI. A disabled graduation must never be offered as an action.
        def action_groups
          scale, rest = [], []
          controls.zip(actions).each do |(position, _), action|
            if (cm = graduation(position))
              scale << action.merge("cm" => cm)
            else
              rest << action
            end
          end
          if scale.any? && aperture
            scale << { "cm" => aperture.to_i.to_s }
            scale.sort_by! { |item| item["cm"].to_i }
          end
          { true => scale, false => rest }.reject { |_, group| group.empty? }
        end

        def instrument_tools
          scale, rest = action_groups.values_at(true, false)
          labels = Array(rest).pluck("description")
          if scale
            values = scale.pluck("cm").map(&:to_i)
            if values == (values.first..values.last).to_a
              labels.unshift("Ouvrir le compas de #{values.first} à #{values.last} cm")
            else
              labels = scale.filter_map { |item| item["description"] } + labels
            end
          end
          labels << "Observer la planche" if physical?
          labels
        end

        private

        def instrument_controls
          board.fetch("moves").each_with_index.filter_map do |label, i|
            detail = board.dig("controls", i) || {}
            next if label.blank? || detail["current"]
            next if moves.size >= ReaderBoard::MAX_MOVES && !%w[undo restart].include?(detail["history"])
            raise AdaptiveSupport::Unavailable if detail["inputs"].present?
            [i, label]
          end
        end

        def ribbon_state(text)
          cut = %w[A B].select { |label| cut?(label) }
          cut.empty? ? "#{text} Aucune découpe." : "#{text} Découpe effectuée sur #{cut.join(" et ")}."
        end
      end
    end
  end
end
