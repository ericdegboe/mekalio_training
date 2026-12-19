# frozen_string_literal: true

require "date"

module Meka
  class Interaction
    # A single answer, never an expression. Only the public question can ask
    # for a particular notation. The teacher's chosen notation isn't a rule.
    class Quantity
      attr_reader :unit

      SPACE = /[ \u00a0\u202f]/
      GROUPED = /(?:\d{1,3}(?:#{SPACE}\d{3})+|\d+)/
      VALUE = /[+\-−]?#{GROUPED}(?:[,.]\d+|#{SPACE}*\/#{SPACE}*#{GROUPED})?/
      SYMBOL = /(?:[cdmk]?m[²³23]?|[kdcm]?g|[cmdh]?[Ll]|min|h|s|ha|a|t|F|%|km\/h|[Ll]\/min|g\/cm[³3])/
      NAMES = { "mètre" => "m", "minute" => "min", "heure" => "h", "litre" => "L",
                "kilomètre" => "km", "pourcentage" => "%", "gramme" => "g", "kilogramme" => "kg" }.freeze
      MEASURE = /(?:#{SYMBOL}|(?i:(?:#{Regexp.union(NAMES.keys).source})s?))/
      INPUT = /\A(#{VALUE})(?:#{SPACE}*(#{SYMBOL})|#{SPACE}+(\p{L}+))?\z/
      # Do not infer a compound unit or an area from a component (km/h, cm²).
      VISIBLE = /(?<![\p{L}\/’'])#{MEASURE}(?![[:alnum:]²³\/’'])/
      REQUESTED = /\b(?i:en)\s+(#{MEASURE})(?![[:alnum:]²³\/-])/

      # Day and month are independent fields. A yearless date may be a leap
      # day. No conversion to Rational is allowed, even for a wrong answer.
      class CalendarDate
        FORMAT = /\A(\d{2})\/(\d{2})\z/
        REQUEST = /\b(?:date|jj\s*\/\s*mm)\b/i
        CONTEXT = /\b(?:date|calendrier|(?:le|du|au)\s+\d{1,2}\/\d{1,2})\b/i
        WHEN = /\b(?:quel jour|quand)\b/i

        def self.build(expected)
          parts = FORMAT.match(expected)
          new(expected) if parts && Date.valid_date?(2000, parts[2].to_i, parts[1].to_i)
        end

        def initialize(expected)
          @expected = expected
        end

        def kind = "date"
        def unit = nil

        def matches?(text)
          answer = text.strip
          # A bare number is a wrong answer. An invalid day/month needs clarification.
          return false if !answer.include?("/") && answer.match?(/\A#{VALUE}\z/)
          date = Meka::Input.calendar(answer)
          raise ArgumentError unless date && date.last.nil?
          date == Meka::Input.calendar(@expected)
        end
      end

      def self.build(expected, scene, question)
        return if expected.size > 80
        return CalendarDate.build(expected) if question.match?(CalendarDate::REQUEST)

        match = INPUT.match(expected)
        return unless match
        # A slash with calendar cues but no explicit task is ambiguous. Keep
        # regular fractions (including 11/10) when there are no date cues.
        if match[1].include?("/") && !question.match?(/fraction/i)
          return CalendarDate.build(expected) if question.match?(CalendarDate::WHEN)
          return if scene.match?(CalendarDate::CONTEXT) || question.match?(CalendarDate::CONTEXT)
          return if match[1].match?(/(?:\A|\/\s*)0\d/)
        end

        label = match[2] || match[3]
        requested = question[REQUESTED, 1]
        return if requested && measure(requested) != measure(label)
        unit = visible_unit(label, "#{question} #{scene}") if label
        return if label && !unit
        quantity = new(match[1], unit, question, scene)
        quantity if quantity.matches?(expected)
      rescue ZeroDivisionError, ArgumentError
        nil
      end

      def self.measure(label)
        return unless label&.match?(/\A#{MEASURE}\z/)
        NAMES.fetch(label.downcase.delete_suffix("s")) { label.tr("23l", "²³L") }
      end

      def self.visible_unit(label, visible)
        symbol = measure(label)
        if symbol
          # “a” by itself is usually a verb. An are needs a quantity or
          # an explicit request for this unit.
          return if symbol == "a" && !visible.match?(/(?:\d\s*|\ben\s+)a\b/)
          return symbol if visible.scan(VISIBLE).any? { |word| measure(word) == symbol }
        else
          # Display the counted noun as given to the child, without revealing
          # its singular/plural agreement with the private target.
          noun = Regexp.escape(label.delete_suffix("s"))
          return visible[/(?:\d+|\bdes|\bcombien de)\s+(#{noun}s?)\b/i, 1]
        end
        nil
      end

      def initialize(number, unit, question, scene)
        @representation = normalize(number)
        @value = Rational(@representation)
        @unit = unit
        @form = requested_form(question, scene)
      end

      def kind = "number"

      def matches?(text)
        match = INPUT.match(text.strip)
        raise ArgumentError unless match
        supplied = match[2] || match[3]
        number = normalize(match[1])
        value = Rational(number)
        return false if supplied && !unit_matches?(supplied)
        value == @value && valid_form?(number)
      rescue ZeroDivisionError
        raise ArgumentError
      end

      private

      def normalize(number)
        number.delete(" \u00a0\u202f").tr(",−", ".-")
      end

      def unit_matches?(supplied)
        symbol = self.class.measure(supplied)
        return symbol == unit if symbol
        # A recognised but incorrect unit is a mathematical error. Arbitrary
        # prose or unrecognised suffixes are invalid submissions.
        return true if unit && !self.class.measure(unit) &&
          unit.downcase.delete_suffix("s") == supplied.downcase.delete_suffix("s")
        raise ArgumentError
      end

      def requested_form(question, scene)
        return :digits if question.match?(/\ben chiffres\b|\bvaleur\b.*\bchiffre\b/i)
        return :digit if question.match?(/\b(?:quel(?: est le)?|le) chiffre\b/i)
        return :decimal if question.match?(/avec (?:une |la )?virgule|\b(?:écriture|nombre|forme|en|format) décimale?\b/i)
        return :unit_fraction if question.match?(/\bforme 1\/n\b/i)
        if question.match?(/\b(?:autre fraction|fraction (?:équivalente )?(?:différente|distincte))\b/i)
          fraction = /[+\-−]?\d+\s*\/\s*\d+/
          sources = question.scan(fraction)
          sources = scene.scan(fraction) if sources.empty?
          raise ArgumentError unless sources.one? && Rational(normalize(sources.first)) == @value
          @original = parts(normalize(sources.first))
          return :alternative
        end
        if question.match?(/fraction/i) && question.match?(/nouve(?:aux|lles)|dénominateur|sans simplifier/i)
          return :exact
        end
        if question.match?(/\b(?:simplifi|rédui|irréductible)/i) &&
            (question.match?(/fraction|\d\s*\//i) || scene.match?(/\d\s*\//))
          return :reduced
        end
        return :fraction if question.match?(/\b(?:(?:quelle|la|une|forme de|en) fraction|fractionnaire)\b/i)
      end

      def parts(number)
        number.split("/").map(&:to_i)
      end

      def valid_form?(number)
        case @form
        when :digit then number.match?(/\A\d\z/)
        when :digits
          return false if @value.denominator == 1 && number.include?(".")
          number.match?(/\A-?(?:0|[1-9]\d*)(?:\.\d+)?\z/)
        when :decimal then number.include?(".")
        when :exact then number == @representation
        when :unit_fraction then number.start_with?("1/")
        when :fraction then number.include?("/")
        when :alternative then number.include?("/") && parts(number) != @original
        when :reduced then number == (@value.denominator == 1 ? @value.numerator.to_s : @value.to_s)
        else true
        end
      end
    end
  end
end
