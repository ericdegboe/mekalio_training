# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Private demonstration layer. Only show days actually counted by the
      # current convention (elapsed days and inclusive stays differ by one).
      class CalendarFocus
        delegate :template, :values, :display, :endpoints, :month_number, :backwards?, to: :@calendar

        def initialize(calendar, answers, stage)
          @calendar, @answers, @stage = calendar, answers, stage
        end

        def selected?(cell)
          case display
          when "calendar.week" then @stage > 1 && @answers.value?(cell.title)
          when "calendar.month_week" then @stage > 1 && in_column?(cell.date)
          when "calendar.year" then month_range.cover?(cell.date.month)
          when "calendar.month", "calendar.months", "axis.days" then day_range&.cover?(cell.date)
          end
        end

        def header?(index)
          display == "calendar.month_week" && @stage >= 2 && index == column
        end

        private

        def column
          endpoints.first&.cwday&.-(1) || Calendar::WEEK.index(values[2])
        end

        def in_column?(date)
          return false unless date.cwday - 1 == column

          @stage == 2 || template == "weekday" || date.day == @answers.values.first
        end

        def month_range
          start = @answers["debut_mois"] || (values[1].is_a?(String) ? month_number(values[1]) : (values[1] - 1) * 6 + 1)
          finish = @answers["fin_mois"] || (values[1].is_a?(String) ? month_number(values[1]) : start + 5)
          (start..(@stage == 1 ? start : finish))
        end

        def day_range
          return proposed_date if @answers.key?("possible")
          return if endpoints.empty?

          span = endpoints.size == 2 ? counted_days : date_search
          return span if @stage > 1

          day = @answers.key?("premier") ? span.begin : endpoints.first
          day..day
        end

        def proposed_date
          return if @stage == 1

          last = @calendar.month_start.end_of_month
          last..last
        end

        def counted_days
          finish = endpoints.last
          (finish - @answers.fetch("jours") + 1)..finish
        end

        def date_search
          start = endpoints.first
          return (start - values[3] + 1)..start if backwards?

          (start + 1)..(start + values[3])
        end
      end
    end
  end
end
