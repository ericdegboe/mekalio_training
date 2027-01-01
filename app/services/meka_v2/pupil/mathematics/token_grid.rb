# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Keep the authored spacing of a scattered set. Repacking it as a
      # regular row would change the comparison the pupil is asked to make.
      class TokenGrid
        attr_reader :columns

        def initialize(source, kind)
          @columns = source.fetch("columns")
          @kind = kind
          @rows = source.fetch("squares").group_by(&:last).sort.to_h.transform_values do |cells|
            cells.map(&:first).sort.map(&:succ)
          end
          @height = source.fetch("rows")
        end

        def rows(group)
          case @kind
          when :movement then group.zero? ? @rows.slice(0).values : @rows.except(0).values
          when :whole then @rows.values
          when :parallel then @rows.slice(group).values
          end
        end

        def description(first_row: false)
          lines = first_row ? @rows.take(1) : @rows
          occupied = lines.map { |row, cells| "ligne #{row + 1} · cases #{cells.join(', ')}" }
          ["Grille de #{columns} colonnes et #{@height} lignes",
            occupied.empty? ? "Aucune case occupée" : occupied.join(" ; ")].join(". ")
        end
      end
    end
  end
end
