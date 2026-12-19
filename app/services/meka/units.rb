# frozen_string_literal: true

module Meka
  # Quantities use exact multiples of mm, mg, and s. Counting labels and
  # currencies stay distinct, with no exchange rate or inferred equivalence.
  module Units
    module_function

    PREFIX = { "m" => 1, "c" => 10, "d" => 100, "" => 1_000, "da" => 10_000,
               "h" => 100_000, "k" => 1_000_000 }.freeze
    BASE = begin
      table = {
        "t" => [1_000_000_000, { "mass" => 1 }], "q" => [100_000_000, { "mass" => 1 }],
        "ha" => [10_000_000_000, { "length" => 2 }], "a" => [100_000_000, { "length" => 2 }],
        "ca" => [1_000_000, { "length" => 2 }],
        "s" => [1, { "time" => 1 }], "min" => [60, { "time" => 1 }], "h" => [3600, { "time" => 1 }],
        "%" => [Rational(1, 100), {}]
      }
      PREFIX.each do |prefix, scale|
        { "m" => 1, "m²" => 2, "m³" => 3 }.each do |unit, power|
          table[prefix + unit] = [scale**power, { "length" => power }]
        end
        table[prefix + "g"] = [scale, { "mass" => 1 }]
        # 1 mL = 1 cm³ = 1000 mm³.
        table[prefix + "L"] = [scale * 1000, { "length" => 3 }]
      end
      table.each_value { |pair| pair.last.freeze; pair.freeze }
      table.freeze
    end

    LABEL = /(?:F[[:blank:]]+CFA|[[:alpha:]€$%]+[²³]?)/u
    UNIT = %r{#{LABEL}(?:[[:blank:]]*/[[:blank:]]*#{LABEL})?}u

    # Keep the scale for Euclidean division, but compare physical quantities
    # independently of the spelling and scale of the original unit.
    Quantity = Struct.new(:amount, :dimension, :scale) do
      def initialize(amount, dimension, scale)
        super(amount, dimension.freeze, scale)
        freeze
      end

      def to_ary = [amount, dimension]
      def first = amount
      def last = dimension
      def signature = [amount, dimension.sort]
    end

    def combine_dimension(left, right, power)
      left.merge(right.transform_values { |v| power * v }) { |_, a, b| a + b }.reject { |_, v| v.zero? }
    end

    def canonical(unit)
      return if unit.nil?
      raise ArgumentError, "Unité invalide" unless unit.is_a?(String) && unit.match?(/\A#{UNIT}\z/u)

      unit.split(%r{[[:blank:]]*/[[:blank:]]*}).map do |part|
        case part
        when /\AF[[:blank:]]+CFA\z/ then "FCFA"
        when /\A(?:[mcdhk]|da)?[lℓ]\z/ then part.tr("lℓ", "LL")
        else part
        end
      end.join("/")
    end

    def spec(unit)
      unit = canonical(unit)
      return [1, {}] if unit.nil?

      if unit.include?("/")
        left, right = unit.split("/").map { |u| spec(u) }
        return [left.first.to_r / right.first, combine_dimension(left.last, right.last, -1)]
      end
      BASE.fetch(unit) { [1, { "label:" + unit => 1 }] }
    end

    def exact(value)
      return value.to_r if value.is_a?(Integer) || value.is_a?(Rational)
      raise ArgumentError, "Nombre exact requis" unless value.is_a?(String) && value.length <= 96

      text = value.strip.tr("−,", "-.")
      raise ArgumentError, "Nombre invalide" unless text.match?(%r{\A[+-]?\d+(?:\.\d+|/[1-9]\d*)?\z})
      Rational(text)
    end

    def measure(value, unit)
      factor, dimensions = spec(unit)
      Quantity.new(exact(value) * factor, dimensions, factor)
    end

    def convert(quantity, unit)
      factor, dimension = spec(unit)
      raise ArgumentError, "Unité incompatible" unless quantity.last == dimension
      value = quantity.first.to_r / factor
      value.denominator == 1 ? value.numerator : value
    end

    def combine(op, a, b)
      n, dim = a
      m, other = b
      left_scale = a.respond_to?(:scale) ? a.scale : 1
      right_scale = b.respond_to?(:scale) ? b.scale : 1
      case op
      when "add", "sub"
        raise ArgumentError, "Dimensions différentes" unless dim == other
        Quantity.new(op == "add" ? n + m : n - m, dim, [left_scale, right_scale].min)
      when "mul", "div"
        raise ArgumentError, "Diviseur nul dans la source" if op == "div" && m.zero?
        power = op == "mul" ? 1 : -1
        Quantity.new(op == "mul" ? n * m : n.to_r / m, combine_dimension(dim, other, power),
                     left_scale * right_scale.to_r**power)
      when "quo", "mod"
        # A dimensionless divisor partitions an amount. Grouping counts whole
        # groups in the finer of the two units, keeping the remainder in kind.
        partition = other.empty?
        raise ArgumentError, "Division non définie" unless (partition || dim == other) && n >= 0 && m > 0
        scale = partition ? left_scale : [left_scale, right_scale].min
        dividend = n.to_r / scale
        divisor = partition ? m : m.to_r / scale
        raise ArgumentError, "Division entière requise" unless dividend.denominator == 1 && divisor.denominator == 1
        quotient, remainder = dividend.numerator.divmod(divisor.numerator)
        return measure(quotient, nil) if op == "quo" && !partition
        Quantity.new((op == "quo" ? quotient : remainder).to_r * scale, dim, scale)
      else
        raise ArgumentError, "Opérateur inconnu"
      end
    end
  end
end
