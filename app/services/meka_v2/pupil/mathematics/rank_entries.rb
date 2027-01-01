# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # A pencil digit is never copied to an answer. Pick any compartment,
      # then write one digit. Tapping it again overwrites the same compartment.
      class RankEntries < Marks
        attr_reader :digits, :cursor

        def initialize(view, history, columns, interval: nil)
          @cursor = 0
          @digits = Array.new(columns.size)
          keys = (0..9).map { |digit| "Écrire #{digit}" }
          labels = columns.map { |name| "Choisir la case #{name}" } + keys
          @axis_start = labels.length
          labels.concat(interval.labels) if interval
          super(view, history, labels, cue: "Touche une case, puis un chiffre.")
        end

        def controls
          super.map { |index, text| [index, index.is_a?(Integer) ? @labels.fetch(index) : text] }
        end

        def observations
          data = digits.each_with_index.filter_map { |value, i| "#{@labels[i].delete_prefix('Choisir la case ')} · #{value}" if value }
          data << @labels[cursor] if @wrote
          data << @labels.fetch(selected.first) if selected.any?
          data
        end

        private

        def toggle(index)
          if index >= @axis_start
            @selected = marked?(index) ? [] : [index]
            return
          end

          @wrote = true
          if index < digits.length
            @cursor = index
          else
            @digits[cursor] = index - digits.length
            @cursor += 1 if cursor < digits.length - 1
          end
        end
      end
    end
  end
end
