# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # A date is a position on a calendar, not just a day number. Keep the
      # month and year in the action label even for a strip across New Year.
      class Calendar < Figure
        MONTHS = %w[janvier février mars avril mai juin juillet août septembre octobre novembre décembre].freeze
        WEEK = %w[lundi mardi mercredi jeudi vendredi samedi dimanche].freeze
        Cell = Data.define(:index, :title, :note, :date)
        Panel = Data.define(:heading, :columns, :cells, :offset)

        def partial = "calendar"
        def label = "Regarder le calendrier"
        def description
          return "Les sept jours de la semaine en cercle, dans le sens des aiguilles d’une montre." if cycle?

          strip? ? "Bande des jours successifs." : "Calendrier · #{panels.map(&:heading).join(', ')}."
        end
        def strip? = display == "axis.days"
        def cycle? = display == "calendar.cycle"
        def weekly? = cycle? || display == "calendar.week"
        def yearly? = display == "calendar.year"
        def month_number(name) = name.is_a?(Integer) ? name : MONTHS.index(name.downcase) + 1

        def panels(marks = nil, stage: 0)
          return [linear(marks&.window || day_window)] if use_strip?(stage)

          @panels ||= if weekly?
            [week]
          elsif yearly?
            [year]
          else
            months.map.with_index { |date, index| month(date, index) }
          end
        end

        def use_strip?(stage)
          strip? || (stage == 2 && display == "calendar.month")
        end

        def marks(history)
          return DayMarks.new(history, days, day_window) if strip?
          return DayMarks.new(history, days, 0..(days.size - 1)) if display == "calendar.month"

          labels = panels.flat_map do |panel|
            panel.cells.map { |cell| "#{cell.title} #{panel.heading}".squish }
          end
          verb = yearly? ? "mois" : "jours"
          # Both arrangements show exactly the same seven days in the same order.
          return Marks.new(:base, history, labels, cue: "Suis la flèche et touche les jours.", mode: :route) if cycle?

          markings(history, labels, cue: "Touche les #{verb} pour les marquer.", mode: :route)
        end

        # Some tables put the year first, others put the day first.
        # A second explicit year means the other date is for the pupil to find.
        def endpoints
          @endpoints ||= case display
          when "calendar.month_week"
            values[2].is_a?(Integer) ? [month_start + values[2] - 1] : []
          when "calendar.month", "calendar.months", "axis.days"
            boundaries
          else []
          end
        end

        def month_start = Date.new(year_first? ? values.first : values[2], month_number(values[1]))
        def backwards? = months.first < month_start

        def focus(example, stage)
          CalendarFocus.new(self, example.answers, stage) if example
        end

        private

        def year_first? = year?(values.first)
        def second_year? = values.size == 6 && year?(values.last)
        def year?(value) = value.is_a?(Integer) && (1000..9999).cover?(value)

        def last_month
          return if display == "calendar.month_week"

          name = values[year_first? ? 3 : 4]
          return unless name

          year = second_year? ? values.last : month_start.year
          Date.new(year, month_number(name))
        end

        def months = @months ||= [month_start, last_month].compact.uniq.sort

        def boundaries
          start = date_in(month_start, year_first? ? values[2] : values.first)
          finish = date_in(last_month, year_first? ? values[4] : values[3]) if last_month && !second_year?
          [start, finish].compact
        end

        def date_in(month, day)
          month + day - 1 if day.between?(1, month.end_of_month.day)
        end

        def week
          items = rows.map.with_index { |(day, activity), i| Cell.new(i, day.capitalize, activity, nil) }
          Panel.new("La semaine", [], items, 0)
        end

        def year
          items = MONTHS.map.with_index(1) do |name, n|
            date = Date.new(values.first, n)
            Cell.new(n - 1, name.capitalize, "#{date.end_of_month.day} jours", date)
          end
          Panel.new(values.first.to_s, [], items, 0)
        end

        def month(date, index)
          start = index.zero? ? 0 : months.first.end_of_month.day
          items = (date..date.end_of_month).map do |day|
            Cell.new(start + day.day - 1, day.day, nil, day)
          end
          Panel.new("#{MONTHS[date.month - 1].capitalize} #{date.year}", WEEK, items, date.cwday - 1)
        end

        def days
          @days ||= (months.first..months.last.end_of_month).to_a
        end

        def day_window
          first, last = endpoints.map { |date| (date - days.first).to_i }
          [first - 1, 0].max..[last + 1, days.size - 1].min
        end

        def linear(window)
          first, last = endpoints
          cells = window.map do |index|
            day = days.fetch(index)
            Cell.new(index, day.day, MONTHS[day.month - 1].first(3), day)
          end
          Panel.new("Du #{first.day} #{MONTHS[first.month - 1]} au #{last.day} #{MONTHS[last.month - 1]}", [], cells, 0)
        end
      end
    end
  end
end
