# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Only constructed from a graded example. Reuse the same scale for
      # neighbouring strips, including decimal quantities and unequal shares.
      class WorkedBands
        MODELS = FamilyIndex.build(
          change: %w[end_value change_value start_value],
          pair: %w[direct_compare reverse_compare compare_first],
          gap: "ribbon_gap", box: "missing_part",
          blocks: %w[share_blocks share_many share_first],
          weights: %w[repartir_selon_poids repartir_entre_trois],
          fraction: %w[prelever mesurer portion retrouver totaliser retablir],
          balance: %w[comparer repartir egaliser isoler_supplement]
        )

        def initialize(figure, example, stage)
          @figure, @example, @stage = figure, example, stage
        end

        def model = MODELS.fetch(template)

        def strips = send(model)

        private

        delegate :values, :columns, :template, to: :@figure
        delegate :answers, to: :@example

        def change
          before, _, after = values.first(3).map { |n| n || answers.fetch("nombre") }
          compare(["Départ", "Fin"], [before, after], reveal: 2)
        end

        def pair
          compare(values.values_at(0, 2), [values.second, answers.fetch("nombre")])
        end

        def gap
          green, given = values
          missing_length = columns.last.start_with?("Écart")
          yellow = missing_length ? answers.fetch("nombre") : given
          location = missing_length ? { 1 => 1 } : { 0 => 2 }
          compare(%w[Vert Jaune], [green, yellow], reveal: 2, unknown: @stage == 1 ? location : {})
        end

        def box
          white = values.second
          yellow = answers.fetch("nombre")
          [Strip.new("Boîte", [white, yellow], colours: [1], symbols: @stage == 1 ? { 2 => "?" } : {})]
        end

        def balance
          keys = answers.key?("premier") ? %w[premier second] : %w[groupe_a groupe_b]
          # A positive correction adds a provisional segment to the shorter
          # strip. Restore the initial quantities in the final frame.
          extend_short = @stage < 3 && answers.key?("premier") && @example.operations(2).any? { |op| op.include?("+") }
          compare(keys.map { |key| field_name(key) }, answers.values_at(*keys), extend_short: extend_short)
        end

        def compare(names, amounts, reveal: 3, extend_short: false, unknown: {})
          lengths = amounts.map { |v| NumberSpan.decimal(v) }
          low, high = lengths.minmax
          names.map.with_index do |name, i|
            title = @stage >= reveal ? "#{name} · #{amounts[i]}" : name
            show_extra = high > low && (extend_short ? lengths[i] == low : lengths[i] == high)
            sizes = show_extra ? [low.to_f, (high - low).to_f] : [lengths[i].to_f]
            length = extend_short ? 1 : lengths[i].fdiv(high)
            symbol = unknown.key?(i) ? { unknown.fetch(i) => "?" } : {}
            Strip.new(title, sizes, colours: 1, length: length, symbols: symbol)
          end
        end

        def blocks
          keys = answers.keys.excluding("parts")
          amounts = keys.map { |key| answers.fetch(key).to_i }
          grouped(keys, amounts.map { |amount| amount / amounts.min })
        end

        def weights
          keys = columns.filter_map { |text| "groupe_#{text.last.downcase}" if text.start_with?("Parts pour ") }
          grouped(keys, values.drop(1).take(keys.size))
        end

        def grouped(keys, counts)
          keys.map.with_index do |key, i|
            name = field_name(key)
            name = "#{name} · #{answers.fetch(key)}" if @stage == 3
            lit = [0, 1, counts[i]].fetch(@stage - 1)
            Strip.new(name, counts[i], colours: lit, length: counts[i].fdiv(counts.max))
          end
        end

        def field_name(key)
          label = @figure.page.fields.find { |field| field.fetch("id") == key }.fetch("label")
          label.partition(" · ").first.split(" pour ").last
        end

        def fraction
          numerator, denominator = values.second.split("/").map(&:to_i)
          selected = answers.key?("tout") && @stage == 3 ? denominator : numerator
          lit = @stage == 2 ? 1 : selected
          [Strip.new("#{lit}/#{denominator}", denominator, colours: lit)]
        end
      end
    end
  end
end
