# frozen_string_literal: true

require "date"
require "strscan"
require_relative "units"

module Meka
  module Input
    module_function

    NUMBER = %r{[+−-]?(?:\d{1,3}(?:[ \u00a0\u202f]\d{3})+|\d+)(?:[.,]\d+|/\d+)?}
    NUMERIC_SLASH = %r{(?<=\d)[[:space:]]*/[[:space:]]*(?=\d)}
    UNIT = Units::UNIT
    NUMBER_WITH_UNIT = /\A(#{NUMBER})[[:space:]]*(#{UNIT})?\z/u
    SIGNS = { "+" => "add", "−" => "sub", "-" => "sub", "×" => "mul", "x" => "mul", "*" => "mul", "÷" => "div", ":" => "div", "/" => "div" }.freeze

    def parts(input)
      explicit = nil
      if input.is_a?(Hash)
        return unless input.size == 2 && input.key?("value") && input.key?("unit")
        explicit, input = input.values_at("unit", "value")
        return unless explicit.nil? || (explicit.is_a?(String) && explicit.size <= 96 && explicit.match?(/\A#{UNIT}\z/))
      end
      return [input.to_s, explicit] if input.is_a?(Integer) && input.bit_length <= 320
      return unless input.is_a?(String) && input.size <= 96
      match = NUMBER_WITH_UNIT.match(input.strip.gsub(NUMERIC_SLASH, "/"))
      return unless match && !(explicit && match[2])
      [match[1].delete(" \u00a0\u202f").tr("−,", "-."), match[2] || explicit]
    end

    # Un champ avec unité affichée accepte la valeur nue. Un exercice de
    # conversion peut exiger que l'unité saisie soit celle demandée.
    def read_number(input, field)
      raw, unit = parts(input)
      return [nil, :invalid] unless raw
      unit = Units.canonical(unit)
      target = Units.canonical(field.fetch("unit"))
      value = Units.exact(raw)
      case field["type"]
      when "fraction"
        return [nil, :format] unless raw.include?("/")
        if field["irreducible"] && raw.split("/").map(&:to_i).reduce(:gcd) != 1
          return [nil, :reduce]
        end
      when "entier"
        return [nil, :format] if raw.include?("/") || (raw.include?(".") && (!unit || unit == target))
      when "decimal"
        return [nil, :format] if raw.include?("/")
      end
      if unit && unit != target
        return [nil, :dimension] unless target && Units.spec(unit).last == Units.spec(target).last
        return [nil, :unit] if field["unit_required"]
        value = Units.convert(Units.measure(value, unit), target)
      end
      [value, :ok]
    rescue ArgumentError, ZeroDivisionError
      [nil, :invalid]
    end

    def number(input, field) = read_number(input, field).first

    def calendar(input)
      return unless input.is_a?(String) && input.size <= 32
      match = %r{\A(\d{1,2})/(\d{1,2})(?:/(\d{4}))?\z}.match(input.strip.gsub(NUMERIC_SLASH, "/"))
      return unless match
      day, month = match[1].to_i, match[2].to_i
      year = match[3]&.to_i
      return unless (!year || year.positive?) && Date.valid_date?(year || 2000, month, day, Date::GREGORIAN)
      [day, month, year]
    end

    # Arbre borné. Chaque feuille garde son unité propre, même lorsque
    # le champ final est une surface, une durée, ou une grandeur composée.
    class Parser
      def initialize(text)
        raise ArgumentError unless text.is_a?(String) && text.size.between?(1, 384)
        @scanner = StringScanner.new(text)
        @count = 0
      end

      def take(pattern)
        @scanner.skip(/[[:space:]]*/u)
        @scanner.scan(pattern)
      end

      def atom(depth)
        raise ArgumentError if depth > 12
        if take(/\(/)
          term = sum(depth + 1)
          raise ArgumentError unless take(/\)/)
          return term
        end
        raw = take(NUMBER)
        raise ArgumentError unless raw && raw.size <= 96 && (@count += 1) <= 32
        # "x" isolé ou entre deux chiffres est un opérateur. Le x de
        # « prix » ou de « boîtes » ne sépare jamais deux facteurs.
        unit = take(/(?!x(?=[[:space:]\d+−(-]))#{UNIT}/u)
        if unit && unit.end_with?("x") && unit.size > 1 && @scanner.check(/[\d(]/)
          @scanner.pos -= 1
          unit = unit.chop
        end
        [:value, Units.exact(raw.delete(" \u00a0\u202f")), unit]
      end

      def product(depth)
        current = atom(depth)
        while (symbol = take(%r{[×x*:÷/]}))
          current = [SIGNS.fetch(symbol), current, atom(depth)]
        end
        current
      end

      def sum(depth)
        current = product(depth)
        while (symbol = take(/[+−-]/))
          current = [SIGNS.fetch(symbol), current, product(depth)]
        end
        current
      end

      def parse
        tree = sum(0)
        @scanner.skip(/[[:space:]]*/u)
        result = nil
        if take(/=/)
          @scanner.skip(/[[:space:]]*/u)
          result = atom(0) unless @scanner.eos?
          raise ArgumentError if result && result[0] != :value
        end
        @scanner.skip(/[[:space:]]*/u)
        raise ArgumentError unless @scanner.eos? && tree[0] != :value
        [tree, result]
      end
    end

    def structured(input, remaining, depth = 0)
      raise ArgumentError if depth > 12
      unless input.is_a?(Hash) && input.key?("operator")
        raw, unit = parts(input)
        raise ArgumentError unless raw && (remaining[0] -= 1) >= 0
        return [:value, Units.exact(raw), unit]
      end
      values = input.fetch("operands")
      op = SIGNS.fetch(input["operator"])
      raise ArgumentError unless input.size == 2 && values.is_a?(Array) && values.size.between?(2, 32)
      raise ArgumentError if values.size > 2 && !%w[add mul].include?(op)
      values.map { |v| structured(v, remaining, depth + 1) }.reduce { |l, r| [op, l, r] }
    end

    def parse_input(input)
      return Parser.new(input).parse if input.is_a?(String)
      return unless input.is_a?(Hash) && input.key?("operator")
      [structured(input, [32]), nil]
    rescue ArgumentError, KeyError, ZeroDivisionError
      nil
    end

    def leaves(node)
      node[0] == :value ? [node] : leaves(node[1]) + leaves(node[2])
    end

    # Une unité omise vient d'une donnée connue. Deux mesures équivalentes
    # peuvent avoir des écritures différentes. Réaffecter un terme si le
    # premier choix empêche de satisfaire l'ensemble des correspondances.
    def assign_term(i, candidates, assigned, seen)
      candidates[i].any? do |j|
        next false if seen[j]
        seen[j] = true
        next false if assigned[j] && !assign_term(assigned[j], candidates, assigned, seen)
        assigned[j] = i
        true
      end
    end

    def fill_units(tree, reference)
      given = leaves(tree)
      expected = leaves(reference)
      return false unless given.length == expected.length
      signatures = expected.map { |_, n, u| Units.measure(n, u).signature }
      candidates = given.each_with_index.map do |(_, number, unit), index|
        signature = Units.measure(number, unit).signature if unit
        matches = expected.each_index.select { |j| unit ? signature == signatures[j] : number == expected[j][1] }
        # Deux opérandes de même valeur peuvent représenter des grandeurs
        # distinctes. Préserver leur position lorsque leur unité est omise.
        matches.sort_by { |j| [unit && unit != expected[j][2] ? 1 : 0, (j - index).abs] }
      end
      assigned = {}
      return false unless given.each_index.all? { |i| assign_term(i, candidates, assigned, {}) }
      assigned.each { |j, i| given[i][2] ||= expected[j][2] }
      true
    end

    def evaluate(tree)
      op, left, right = tree
      if op == :value
        q = Units.measure(left, right)
        return [[:number, *q.signature], q]
      end
      a, x = evaluate(left)
      b, y = evaluate(right)
      children = [a, b]
      if %w[add mul].include?(op)
        children = children.flat_map { |t| t[0] == op ? t.drop(1) : [t] }.sort_by(&:inspect)
      end
      [[op, *children], Units.combine(op, x, y)]
    end

    # Dans une opération, « / » peut aussi signifier « ÷ ». Seule la partie
    # gauche est réinterprétée. Le résultat à droite conserve sa forme exacte.
    def expression(input, field, model: nil)
      variants = [input]
      if input.is_a?(String) && input.size <= 384 && input.include?("/")
        lhs, equal, rhs = input.partition("=")
        # Le résultat d'une égalité est une valeur unique, jamais une seconde
        # opération. Y autoriser les espaces de part et d'autre d'une fraction.
        rhs = rhs.gsub(%r{(?<=\d)[[:space:]]*/[[:space:]]*(?=\d)}, "/")
        variants = [lhs + equal + rhs]
        variants << lhs.gsub(%r{(?<=\d)/(?=\d)}, "÷") + equal + rhs
        variants << lhs.gsub(%r{(?<=\d)[[:space:]]*/[[:space:]]*(?=\d)}, "/") + equal + rhs if model
      end
      expected = evaluate(model).first if model
      first = nil
      variants.uniq.each do |variant|
        value = read_expression(variant, field, model)
        return value if value && (!model || value == expected)
        first ||= value
      end
      first
    end

    def read_expression(input, field, model)
      tree, rhs = parse_input(input)
      return unless tree
      return [:different] if model && !fill_units(tree, model)
      key, quantity = evaluate(tree)
      if rhs
        result_unit = rhs[2] || (quantity.last.empty? ? nil : field["unit"])
        return [:false_equality] unless Units.measure(rhs[1], result_unit).signature == quantity.signature
      end
      key
    rescue ArgumentError, ZeroDivisionError
      # L’analyse syntaxique a réussi. Une incompatibilité de dimensions ou
      # un diviseur nul est donc une erreur de calcul.
      [:invalid_operation]
    end
  end
end
