# frozen_string_literal: true

require "test_helper"
require_relative "../support/worksheet_examples"
require_relative "../support/math_examples"

class PupilIllustrationsTest < ActionDispatch::IntegrationTest
  include WorksheetExamples
  include MathExamples

  Drawing = MekaV2::Pupil::Illustrations::Drawing

  test "local picture layers resolve a single file per key across both formats" do
    files = Rails.root.join("app/assets/images/pupil/illustrations").glob("*.{svg,png}")
    assert_equal files.size, Drawing::LOCAL_ASSETS.size
    files.each do |file|
      key = file.basename(".*").to_s.tr("-", "_").to_sym
      assert Drawing.available?(key)
      assert_equal "pupil/illustrations/#{file.basename}", Drawing.local_path(key)
      assert_includes ApplicationController.helpers.pupil_illustration_path(key), "pupil/illustrations/"
    end
    assert_not Drawing.available?(:missing_artwork)
    assert_equal "pupil/illustrations/rice.png", Drawing.local_path(:rice)
    assert_equal "pupil/illustrations/spoon-handle.svg", Drawing.local_path(:spoon_handle)
  end

  test "the task leads the picture and each optional hint follows it in each edition" do
    headings = {
      "CI-CT-TWOSHAPES" => "Observe les deux côtés.", "CI-CT-SINGLESHAPE" => "Trouve l’intrus.",
      "CI-CT-EXPLAIN" => "Retrouve le modèle.", "CI-CT-RETURN" => "Repère ce qui se répète."
    }
    rows = inventory("CT", %w[picture.scene cards.sort cards.pattern]).select { |row| headings.key?(row["exercise"]) }
    each_sheet(rows, headings.size, browser: true) do |support, row|
      check_desk(support, row)
      heading = headings.fetch(row["exercise"])
      assert_select ".notebook-heading", text: heading
      assert_select ".worksheet-question, .worksheet-lines, .notebook-table", count: 0
      assert_select ".illustrated-strip", count: 1
      assert_select ".illustrated-strip ~ .reading-pencil-tools", count: support.workspace ? 1 : 0
      assert_select ".worksheet-scene", text: row["scene"] if row["template"] == "compare"
      statement = MekaV2::Pupil::PublicScreen.new(support).problem_statement
      assert_equal heading, statement.lines.first.strip
      assert_not_includes statement, "Compare ta copie"
      next unless row["template"] == "rhythm"

      labels = row.dig("support", "rows").map { |line| line.join(" · ") }
      assert_equal labels, css_select(".illustrated-slot .pupil-visually-hidden").map { |el| el.text.squish }
      assert_equal labels.size, css_select(".illustrated-slot button").size
      check_ink(support, row["id"])
      support.study.update!(observations: ["notes_base:1"])
      display(support.study)
      assert_select ".worksheet-lines .material-target[aria-pressed=true]", text: /#{labels.first.split(" · ").last}/
    end
  end

  test "the CI picture strips follow the public rows of all 240 editions" do
    rows = inventory("CT", %w[picture.scene cards.sort cards.pattern]).select { |row| row["grade"] == "CI" }
    each_sheet(rows, 60) do |support, row|
      page = support.notebook_page
      panels = page.illustrated_panels
      assert_equal page.table.rows.size, panels&.size, row["id"]
      panels.each do |panel|
        assert Drawing.available?(panel.portrait), row["id"] if panel.portrait
        assert panel.picture.layers.all? { |part| Drawing.available?(part.key) }, row["id"]
      end
      support.study.phase = "demonstration"
      demo = support_for(support.study)
      assert_equal panels, demo.notebook_page.illustrated_panels, row["id"]
      first, second = [1, 2].map do |stage|
        panels.each_index.map { |index| demo.worked_example.panel_focus(page.table, index, stage) }
      end
      assert_not_equal first, second, row["id"]
      if %w[belongings window].include?(page.template)
        assert_equal [:caption], first.compact, row["id"]
        assert_equal [:image], second.compact, row["id"]
        assert_equal first.index(:caption), second.index(:image), row["id"]
      end
    end
  end

  test "bead patterns keep their empty position and parcels display only the closed object" do
    groups = %w[CT-CP2-L01 CT-CM1-O01]
    rows = inventory("CT", %w[picture.scene cards.pattern]).select { |row| groups.include?(row["unit"]) }
    each_sheet(rows, 12) do |support, row|
      page = support.notebook_page
      if page.template == "repair"
        support.study.phase = "demonstration"
        example = support_for(support.study).worked_example
        highlighted = page.table.rows.each_index.filter_map do |line|
          cells = page.table.columns.each_index.select { |col| example.cell_clue?(page.table, line, col, 2) }
          cells unless cells.empty?
        end
        pair = highlighted.sole
        assert_equal 2, pair.size, row["id"]
        assert_equal (page.table.columns.size - 1) / 2, pair.last - pair.first, row["id"]
        page.table.rows.each do |line|
          tokens = page.pictures.items(line)
          assert_equal line.size - 1, tokens.size
          line.drop(1).zip(tokens) do |word, key|
            assert_equal :blank, key if word == "Vide"
            assert_equal "perle-dore-ronde", key if word == "Perle dorée"
            assert Drawing.available?(key), row["id"] unless word == "Vide"
          end
        end
      else
        drawing, *statements = page.table.rows
        assert Drawing.available?(page.pictures.items(drawing).sole), row["id"]
        assert_empty statements.flat_map { |line| page.pictures.items(line) }
      end
    end
  end

  test "the bird and walnut counters stay on their own actions and in the three frames" do
    codes = %w[M-CI-P03-BIRD1 M-CI-P03-BIRD2 M-CI-N03-BOL]
    rows = inventory("MATH", %w[tokens.objects]).select { |row| codes.include?(row["exercise"]) }
    each_sheet(rows, codes.size, browser: true) do |support, row|
      study = support.study
      display(study)
      assert_select ".math-material + .reading-pencil-tools", count: 1
      unless support.task.counting_bowl?
        assert_select ".notebook-heading", text: "Compte les oiseaux."
        assert_select ".worksheet-question", count: 0
        prompts = css_select(".notebook-answers legend").map { |legend| legend.text.squish }
        assert_equal row["question"].squish, prompts.join(" ")
        public_screen = MekaV2::Pupil::PublicScreen.new(support)
        assert_equal prompts, public_screen.pupil(nil)["fields"].pluck("label")
        prompts.each { |prompt| assert_equal 1, public_screen.problem_statement.scan(prompt).size }
      end
      count = support.notebook_page.figure(:base).groups.sum(&:count)
      if support.task.empty_bowl?
        assert_select ".pupil-empty-bowl", count: 1
        assert_select ".math-object", count: 0
        next
      end

      key = support.task.counting_bowl? ? "walnut" : "oiseau-bleu"
      assert_operator count, :>, 0
      assert_select ".material-target img.math-object[src*='#{key}']", count: count
      flow = MekaV2::Pupil::StudyFlow.new(study)
      attempts(support.task).cycle.take(flow.threshold).each do |answer|
        flow.submit(study.turn_token, answer, repere: "support")
      end
      assert_equal "demonstration", study.phase, row["id"]
      display(study)
      frames = css_select("[data-adaptive-frame]")
      assert_equal 3, frames.size, row["id"]
      frames.each { |frame| assert_equal count, frame.css("img.math-object[src*='#{key}']").size, row["id"] }
    end
  end

  test "an object name never becomes a counting instruction in a story about identifying the goal" do
    rows = inventory("MATH", %w[direct.story]).select { |row| row["exercise"] == "M-CI-P01-SEEK1" }
    each_sheet(rows, 1, browser: true) do |support, row|
      display(support.study)
      assert_select ".worksheet-question", text: row["question"]
      assert_select ".worksheet-scene", text: row["scene"]
      assert_select ".notebook-heading", count: 0
      assert_not_includes MekaV2::Pupil::PublicScreen.new(support).problem_statement, "Compte les"
    end
  end

  test "models and distractors share one accessory wherever the same trait is shown" do
    parts = { ["Chat", "Avec un collier"] => :collar, ["Sac", "Avec une poignée"] => :handle,
      ["Chapeau", "Avec une ficelle"] => :chin_strap, ["Tasse", "Avec une cuillère"] => :spoon_handle,
      ["Panier", "Avec un ruban"] => :ribbon }
    samples = Hash.new { |hash, key| hash[key] = [] }
    rows = inventory("CT", %w[picture.scene cards.sort]).select { |row| row["unit"] == "CT-CI-A02" || row["exercise"] == "CI-CT-REMOVE" }
    each_sheet(rows, 7) do |support, row|
      page = support.notebook_page
      panels = page.illustrated_panels
      assert_equal page.table.rows.size, panels.size, row["id"]
      page.table.rows.zip(panels) do |words, panel|
        layers = panel.picture.layers
        if words.include?("Un arbre sur l’ardoise")
          tree = layers.find { |layer| layer.key == :chalk_tree }
          assert_operator tree.box[1], :>=, 72
          assert_operator tree.box[1] + tree.box[3], :<=, 118
        end
        next unless page.template == "twin"

        expected = words.drop(2).filter_map { |trait| parts[[words[1], trait]] }
        accessories = layers.select { |layer| layer.key.is_a?(Symbol) }
        assert_equal expected, accessories.map(&:key), row["id"]
        accessories.each { |layer| samples[layer.key] << layer }
      end
      support.study.phase = "demonstration"
      assert_equal panels, support_for(support.study).notebook_page.illustrated_panels, row["id"]
    end
    assert_equal parts.values.sort, samples.keys.sort
    samples.each_value { |layers| assert_equal 1, layers.uniq.size }
  end

  test "new row order and unseen properties never substitute a neighbouring illustration" do
    engine = MekaV2::Pupil::Illustrations::Reasoning.new
    rows = [["Crayon 2", "Long", "Sans gomme"], ["Crayon 1", "Court", "Avec une gomme"]]
    board = { "family" => "detail", "support" => { "rows" => rows } }
    panels = engine.panels(board)
    assert_equal %w[crayon-long-sans-gomme crayon-court-avec-gomme], panels.map { |p| p.picture.layers.sole.key }
    rows.last[2] = "Avec deux pointes"
    assert_nil engine.panels(board)
  end

  test "a new strip is composed in order or left to the native reader as a whole" do
    tiles = [%w[tomate seau mangue], %w[seau tomate mangue]].map { |items| { "kind" => "strip", "items" => items } }
    data = { "bank" => "READ-CI-7-RENDERING", "tiles" => tiles }
    reader = MekaV2::Pupil::Illustrations::Reading.new
    assert_equal tiles.pluck("items"), reader.choices(data).map { |frame| frame.layers.map(&:key) }
    tiles.last["items"] = tiles.first["items"].dup
    assert_nil reader.choices(data)
    tiles.last["items"][0] = "objet sans image"
    assert_nil reader.choices(data)
  end
end
