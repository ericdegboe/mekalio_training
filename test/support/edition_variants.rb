# frozen_string_literal: true

# Read the same sealed bank as Pupil::Analogue, including locked audio. Force
# each of the three sealed seeds on a copy, never on the imported exercise.
module EditionVariants
  module_function

  def all(items)
    items = items.to_a
    editions = items.group_by(&:curriculum_unit).flat_map do |unit, exercises|
      folder = MekaV2::Sources.units(unit.subject, unit.grade_level.code).join(unit.code)
      data = MekaV2::Sources.json(folder.join("variants.json"))
      models = (data["models"] || data.fetch("variants")).index_by { |model| model.fetch("reference_id") }
      exercises.map { |ex| [ex, models.fetch(ex.code).fetch("versions")] }
    end.to_h
    variants = {}
    3.times do |index|
      editions.each do |ex, versions|
        raise "Trois variantes distinctes attendues" unless versions.map { |v| v.fetch("seed") }.uniq.size == 3
        row = versions.fetch(index)
        seed = row.fetch("seed")
        raise "Empreinte · #{ex.code}" unless Meka::Exercise.digest(row.fetch("exercise")) == row.fetch("revision")
        variants[[ex.code, seed]] = MekaV2::Pupil::SealedVariant.new(ex).sealed_copy(seed)
      end
      editions.each do |ex, versions|
        record = versions.fetch(index)
        seed = record.fetch("seed")
        variant = variants.fetch([ex.code, seed])
        raise "Variante absente · #{ex.code} · #{seed}" unless variant&.dig("template_defaults", "reference_seed") == seed
        expected = record.fetch("exercise")
        resolved = variant.fetch("payload")
        %w[steps interaction correction pedagogy].each do |field|
          raise "Variante divergente · #{ex.code} · #{seed} · #{field}" unless resolved[field] == expected[field]
        end
        unless resolved.dig("source", "support")&.except("id") == expected.dig("source", "support")&.except("id")
          raise "Support divergent · #{ex.code} · #{seed}"
        end
      end
    end
    variants
  end
end
