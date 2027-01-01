# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Capacity belongs to the layout. It must never be sent to the browser as
      # a revealed total. The first drawing uses only the quantities supplied.
      class Stock
        LIMIT = 24
        attr_reader :units, :groups, :extra, :kind

        def initialize(task, kind)
          @kind = kind
          @support = task.exercise.payload.dig("source", "support")
          @family = task.exercise.template_payload.fetch("family")
          @columns = @support["columns"]
          @row = Array(@support["rows"]).first if @columns.is_a?(Array)
          @parameters = task.data_parameters
          @units, @groups, other = amounts
          @extra = other || 0
        end

        def taken
          case kind
          when "removal" then grid_counts.fetch(1)
          when "operation" then @row[1] == "+" ? 0 : @row[2]
          when "change" then units == @row.first ? @row[1] : 0
          else 0
          end
        end

        def dense? = units + extra > LIMIT
        def long? = groups.to_i > 5
        def array? = %w[plates dots rows trays].include?(kind)
        def squares = @support.fetch("squares", [])

        def grid
          return unless @support["type"] == "grille" && squares.any?

          layout = case kind
          when "displacement" then :movement
          when "parallel" then @family == "digit_match" ? :whole : :parallel
          end
          TokenGrid.new(@support, layout) if layout
        end
        def title = @support["title"]
        def row = @row
        def grid_counts
          return [] unless @support["type"] == "grille"

          totals = squares.map(&:last).tally
          Array.new(@support["rows"]) { |i| totals.fetch(i, 0) }
        end
        def row_sizes = @row.grep(Integer)
        def reserved? = %w[share reserve by_size].include?(kind)

        private

        def increase?
          case @columns.fetch(1)
          when /reçues|arrivées|cueillies/i then true
          when /données|départs|vendues/i then false
          else raise AdaptiveSupport::Unavailable
          end
        end

        def amounts
          return array_dimensions if array?
          return grouped_amounts if %w[split double double_or_half triple].include?(kind)
          return problem_amounts if %w[story basket_story difference].include?(kind)

          case kind
          when "addition" then [@parameters.fetch("first") + @parameters.fetch("second"), 2]
          when "removal" then [grid_counts.first]
          when "two_sides" then [row_sizes.sum, 2]
          when "operation" then [@row.first + (@row[1] == "+" ? @row[2] : 0)]
          when "comparison" then [@row.first + @row[2], 2]
          when "change" then [@row.first + (increase? ? @row[1] : 0)]
          when "parallel" then [squares.size, @family == "digit_match" ? nil : 2]
          when "displacement" then [squares.count { |_x, y| y.zero? }]
          when "share" then @row.first(2)
          when "pairing" then [@row[1]]
          when "by_size" then [@row.first]
          when "reserve" then [@row[0], (@row[1] if %w[Bols Sachets].include?(@columns[1])), @row[2]]
          else raise AdaptiveSupport::Unavailable
          end
        end

        def problem_amounts
          return difference if kind == "difference"
          return story unless kind == "basket_story" && @columns.first == "Paniers"

          [@row[2] || @row[0] * @row[1], @row.first]
        end

        def grouped_amounts
          case kind
          when "split" then [@parameters.fetch("whole") { @row[1] == "=" ? @row.first : @row.last }, 2]
          when "double" then [@parameters.fetch("count") * (@family == "make_double" ? 2 : 1), 2]
          when "double_or_half" then [@row[0] * (@row[1] == "le double" ? 2 : 1), 2]
          when "triple" then [@row[0] * (triple? ? 3 : 1), 3]
          end
        end

        def array_dimensions
          case kind
          when "plates" then [@row.sum, @row.size]
          when "dots" then [@row.first * [@row[1], @row.last].max, @row.first]
          when "rows" then rows
          when "trays" then [@row.first(@family == "trays" ? 3 : 2).reduce(:*), @row.first]
          end
        end

        def rows
          count = @row.first + (@family == "one_more" ? 1 : 0)
          [count * @row[1], count]
        end

        def triple?
          @family == "three_strings" || (@family == "inverse_three" && @columns.first != "Perles de la classe")
        end

        def story
          counts = @row.first(3).compact
          combined = (@row[2].nil? && @columns[1].downcase.include?("reçu")) || (@row[0].nil? && @columns[1] == "Don")
          [combined ? counts.sum : counts.max]
        end

        def difference
          known_larger = (@row[0] == @row[3]) != (@row[4] == "de plus")
          [2 * @row[1] + (known_larger ? -@row[5] : @row[5]), 2]
        end
      end
    end
  end
end
