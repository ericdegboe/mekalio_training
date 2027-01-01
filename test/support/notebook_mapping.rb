# frozen_string_literal: true

# The cartography is a test oracle. The pupil app only needs the current
# signed material and must not load the full design file on every request.
module NotebookMapping
  def each_mapped_page(template, layouts, threshold, units: nil)
    path = Rails.root.join("../docs/cartographie_cahier_v2_2/CARTOGRAPHIE.jsonl")
    filter = /"template"\s*:\s*"#{Regexp.union(Array(template))}"/
    cards = path.each_line.filter_map { |line| JSON.parse(line) if line.match?(filter) }
    cards.select! { |row| units.include?(row.fetch("unit")) } if units
    assert_not_empty cards
    cards.group_by { |row| row.fetch("exercise") }.each do |code, versions|
      exercise = Exercise.find_by!(code: code)
      versions.each do |row|
        views = row.fetch("views").select { |view| %w[initial alternative].include?(view["role"]) }
        assert_equal layouts, views.map { |view|
          %w[display scratchpad].map { |key| view.fetch(key)&.values_at("component", "mode")&.join(".") }
        }, row["id"]
        assert_equal threshold, row.dig("demo", "threshold")
        seed = row["kind"] == "variant" ? row.fetch("seed") : nil
        yield exercise, seed, row
      end
      refute exercise.reload.training_allowed?
      adapter = MekaV2::Pupil::ContractAdapter
      assert_equal "blocked", adapter.call(adapter.request_for(exercise))["state"]
    end
  end
end
