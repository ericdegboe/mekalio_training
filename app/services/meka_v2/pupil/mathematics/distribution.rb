# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # The reserve and the lots are conserved across the two representations.
      # Replay uses the same small integers in both views. Only positions offered
      # by the active material can be submitted by a pupil.
      class Distribution < Marks
        attr_reader :remaining, :amounts

        def initialize(view, history, total, groups, shared: false)
          @remaining, @total = total, total
          @amounts = Array.new(groups, 0)
          @show_boundaries = view == :partition
          labels = (1..groups).flat_map { |n| ["Déposer dans le lot #{n}", "Reprendre dans le lot #{n}"] }
          labels.concat(boundary_labels) if shared
          super(shared ? :piles : view, history, labels, cue: nil)
          @cue = instruction_text
        end

        def controls
          super.select do |position, _|
            next true if position.is_a?(Symbol)
            next false if boundary?(position) && !@show_boundaries

            possible?(position)
          end
        end

        def observations
          amounts.each_with_index.filter_map { |count, i| "Lot #{i + 1} · #{count}" if count.positive? }
        end

        def boundary_index(pair, amount) = amounts.size * 2 + pair * (@total + 1) + amount
        def pair_size(pair) = amounts.fetch(pair) + amounts.fetch(pair + 1)

        private

        def instruction_text
          unless @show_boundaries
            return "Touche un lot pour y poser un objet. Touche un objet pour le reprendre."
          end

          remaining == @total ? "Dépose des objets dans les lots." : "Fais glisser un trait pour déplacer des objets entre deux lots."
        end

        def boundary_labels
          (0...amounts.size - 1).flat_map do |pair|
            (0..@total).map { |n| "Trait entre les lots #{pair + 1} et #{pair + 2}, laisser #{n} dans le premier" }
          end
        end

        def verb(index) = boundary?(index) ? "Ajuster" : (index.even? ? "Ajouter" : "Reprendre")
        def boundary?(index) = index >= amounts.size * 2
        def boundary(index) = (index - amounts.size * 2).divmod(@total + 1)

        def possible?(index)
          return index.even? ? remaining.positive? : amounts.fetch(index / 2).positive? unless boundary?(index)

          pair, value = boundary(index)
          value <= pair_size(pair) && amounts[pair] != value
        end

        def toggle(index)
          raise AdaptiveSupport::Unavailable unless possible?(index)

          if boundary?(index)
            pair, value = boundary(index)
            @amounts[pair, 2] = [value, pair_size(pair) - value]
          else
            change = index.even? ? 1 : -1
            @amounts[index / 2] += change
            @remaining -= change
          end
        end
      end
    end
  end
end
