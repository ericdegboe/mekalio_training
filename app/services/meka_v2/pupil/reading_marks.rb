# frozen_string_literal: true

module MekaV2
  module Pupil
    class ReadingMarks < PencilLayer
      def initialize(page, history)
        build(page.mark_rows, history, "mark") do |text, line, n|
          prefix = page.pair? ? "ligne #{line}, " : ""
          "#{prefix}#{page.layout == 'peer' ? 'lettre' : 'mot'} #{n} « #{text} »"
        end
      end
    end
  end
end
