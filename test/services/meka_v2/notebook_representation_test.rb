# frozen_string_literal: true

require "test_helper"
require_relative "../../support/math_examples"

class NotebookRepresentationTest < ActiveSupport::TestCase
  include MathExamples

  PupilEngine = MekaV2::Pupil
  Registry = PupilEngine::NotebookRegistry
  MathTools = PupilEngine::Mathematics
  Example = Data.define(:answers)

  test "an unlisted arithmetic unit uses paper only for visible numeric tables" do
    source = notebook_cards("MATH", %w[M-CE1-C01]).fetch("M-CE1-C01-POSER1")
    card = unlisted_copy(source, "M-CE1-C99")
    task = PupilEngine::Task.new(card)
    assert_equal :math_sheet, Registry.resolve(task)
    page = PupilEngine::MathPage.new(task)
    assert_equal "paper.grid", page.plan[:base].pencil
    assert_equal card.payload.dig("source", "support", "rows"), page.rows
    assert_empty page.alternate_views
    card.payload["source"]["support"]["rows"] = [["?"], [10]]
    assert_nil Registry.resolve(PupilEngine::Task.new(card))
  end

  test "an unlisted independent reading passage keeps its text and cannot replace listening" do
    source = notebook_cards("READ", %w[R-CE2-C01]).fetch("R-CE2-C01-E01")
    card = unlisted_copy(source, "R-CE2-C99")
    task = PupilEngine::Task.new(card)
    assert_equal :text_reading, Registry.resolve(task)
    page = PupilEngine::TextReadingPage.new(task)
    assert_equal :text, page.layout
    assert_equal card.payload.dig("source", "support", "text"), page.passage.text
    assert page.workspace(:base, []).controls.any?
    unit = card.curriculum_unit
    unit.channel_policy = unit.channel_policy.merge("mode" => "listening")
    assert_nil Registry.resolve(PupilEngine::Task.new(card))
  end

  test "column captions do not decide the steps of a division, a part-whole problem or an estimate" do
    cards = notebook_cards("MATH", %w[M-CE1-P06 M-CM1-C02 M-CE2-N03])
    division = MathTools::LongDivision.for(relabelled(cards.fetch("M-CM1-C02-POSER1")))
    assert_equal division.dividend.divmod(division.divisor),
      [division.columns.map(&:digit).join.to_i, division.columns.last.remainder]

    %w[M-CE1-P06-DESSIN1 M-CE1-P06-DESSIN2].each do |code|
      figure = relabelled(cards.fetch(code))
      answers = solution(figure.page.task)
      model = MathTools::WorkedMaterial.new(figure, answers, 3)
      assert_equal model.total, model.parts.sum(&:value)
      assert_equal (figure.values + [answers.fetch("nombre")]).sort, [model.total, *model.parts.map(&:value)].sort
    end
    line = relabelled(cards.fetch("M-CE2-N03-ECART1"))
    assert line.rounding?
    assert_equal [nil, line.values.first, nil], line.landmarks.map { |point| point[1] }
  end

  test "every area comparison starts blank and keeps exact shares even with recurring decimals" do
    rows = math_editions.select { |row| row["template"] == "comparer_parts" }
    each_page("MATH", rows, %w[M-CM2-N03], count: 8) do |page, _, row|
      figure = page.figure(:base)
      assert figure.area_model?, row["id"]
      assert_equal [1, 1], page.workspace(:base, []).pieces
      assert_equal [0, 0], page.workspace(:base, []).painted
      shares = [Rational(figure.values.first), Rational(figure.values.last, 100)]
      scale = 100.lcm(figure.values.first.split("/").last.to_i)
      shares.each_with_index do |share, index|
        first = figure.drawing(index, nil, 1, nil).sole
        final = figure.drawing(index, nil, 2, nil).sole
        assert_equal share, Rational(first.coloured.size, first.widths.size)
        assert_equal share, Rational(final.coloured.size, final.widths.size)
        assert_equal "#{(share * scale).to_i}/#{scale}", final.name.split.last
        assert_equal (100 % share.denominator).zero?, final.widths.size == 100
      end
    end
  end

  test "number line landmarks and decimal walks use the public scale including backwards journeys" do
    rows = math_batch(:number_lines).select { |row| component(row.dig("views", 0, "display")) == "axis.number" }
    each_page("MATH", rows, rows.pluck("unit").uniq, count: 312) do |page, task, row|
      figure = page.figure(:base)
      next if figure.loop? || figure.comparison?
      if figure.landmarks
        assert_equal [figure.values.first], figure.landmarks.filter_map { |point| point[1] }, row["id"]
        next
      end

      assert figure.ticks.any? { |tick| tick.label.present? && tick.label != "?" }, row["id"]
      next unless figure.values[1] == "1/10"

      start, _, direction, distance, left, right = figure.values
      assert_equal (left..right).to_a, figure.ticks.filter_map(&:label), row["id"]
      assert_equal (right - left) * 10 + 1, figure.ticks.size
      assert_equal direction == "gauche", figure.backwards?
      example = Example.new(solution(task))
      span = figure.explanation(2, example).span
      assert_equal start + (figure.backwards? ? -distance : distance) / 10r, MathTools::NumberSpan.decimal(span.point)
    end
  end

  test "silent worksheets never ask the child to play absent media" do
    codes = %w[M-CI-P01 M-CI-G01 M-CI-M05 M-CI-N01 M-CI-N04 M-CI-N05]
    each_page("MATH", math_editions, codes) do |page, task, row|
      task.fields.each do |field|
        verdict = { field.fetch("id") => "incorrect" }
        (1...row.dig("demo", "threshold")).each do |attempt|
          cue = page.hint(verdict, attempt)
          refute_match(/\b(?:ré)?écoute\b|pion/i, cue, row["id"])
        end
      end
    end
  end

  test "public calendar values determine the dates even with renamed headings" do
    cards = notebook_cards("MATH", %w[M-CE1-M06 M-CM2-M02])
    across_months = relabelled(cards.fetch("M-CE1-M06-MOIS2"))
    assert_equal [Date.new(2028, 2, 24), Date.new(2028, 3, 5)], across_months.endpoints
    leap = relabelled(cards.fetch("M-CM2-M02-MOIS2"))
    assert_equal [Date.new(2024, 2, 27), Date.new(2024, 3, 3)], leap.endpoints

    { "DATE1" => Date.new(2026, 12, 29)..Date.new(2027, 1, 4),
      "DATE2" => Date.new(2026, 9, 27)..Date.new(2026, 10, 5) }.each do |name, range|
      figure = relabelled(cards.fetch("M-CM2-M02-#{name}"))
      focus = figure.focus(Example.new(solution(figure.page.task)), 2)
      assert_equal range.to_a, figure.panels.flat_map(&:cells).select { |cell| focus.selected?(cell) }.map(&:date)
    end
  end

  test "printed help distinguishes answer choices from real buttons" do
    %w[Repère Regarde].each do |verb|
      assert_equal "#{verb} les deux sortes de réponses.", PupilEngine::PrintedDirections.choice("#{verb} les deux sortes de boutons.")
    end
    assert_equal "Le bouton de ma chemise", PupilEngine::PrintedDirections.choice("Le bouton de ma chemise")
  end

  test "written directions refer to the available choices without renaming real objects" do
    each_page("READ", document_editions, %w[R-CP2-F03 R-CP2-T02]) do |page, task, row|
      refute_match(/bouton/i, [page.statement, *page.fields.map { |field| page.field_label(field) }].join, row["id"])
      _, wrong = answer_options(task.exercise)
      wrong.each do |answer|
        result = PupilEngine::Grading.grade(task.exercise.payload, answer)
        [true, false].each do |retrying|
          refute_match(/bouton/i, page.hint(answer, result.fetch(:fields), retrying: retrying), row["id"])
        end
      end
    end
    each_page("CT", inventory("CT", %w[document.evidence document.compare document.links]), %w[CT-CM2-A02]) do |page, task, row|
      refute_match(/bouton/i, [page.statement, *task.fields.pluck("label")].join, row["id"])
    end
    ["Quel bouton choisir ?", "Le bouton de ma chemise"].each do |text|
      assert_equal text, PupilEngine::PrintedDirections.choice(text)
    end
  end

  test "old marks keep their meaning when passages or comic panels are regrouped" do
    card = notebook_cards("READ", %w[R-CP2-T03]).fetch("R-CP2-T03-E01")
    page = PupilEngine::IllustratedReadingPage.new(PupilEngine::Task.new(card))
    legacy = page.workspace(:base, ["links:0"])
    refute legacy.illustrated?
    assert legacy.marked?(0)
    panels = page.workspace(:base, legacy.apply(:reset))
    assert panels.illustrated?
    assert_equal 6, panels.controls.size
    assert_match(/Bulle/, panels.controls.first.last)
    paired = page.workspace(:base, panels.apply(0))
    assert paired.marked?(0)
    assert_equal 1, paired.number(0)
  end

  private

  def unlisted_copy(source, unit_code)
    unit = source.curriculum_unit.dup
    unit.code = unit_code
    card = source.dup
    card.curriculum_unit = unit
    card.code = "#{unit_code}-SAMPLE"
    card.payload = card.payload.merge("code" => card.code, "unit" => unit.code)
    card.template_payload = card.template_payload.merge("reference_id" => card.code, "family" => "new_sample")
    card.revision = Meka::Exercise.digest(card.payload)
    card
  end

  def relabelled(card)
    headings = card.payload.dig("source", "support", "columns")
    headings.each_index { |i| headings[i] = "Mesure #{i + 1}" }
    PupilEngine::MathPage.new(PupilEngine::Task.new(card)).figure(:base)
  end

  def each_page(subject, inventory, units, count: units.size * 24)
    rows = inventory.select { |row| units.include?(row.fetch("unit")) }
    assert_equal count, rows.size
    cards = notebook_cards(subject, units)
    rows.each do |row|
      card = cards.fetch(row.fetch("exercise"))
      study = Pupil::Study.new(exercise: card, curriculum_unit: card.curriculum_unit, resolved_variant: edition(card, row))
      task = PupilEngine::Task.new(study.presented_exercise, study: study)
      page = Registry::PAGES.fetch(Registry.resolve(task)).new(task)
      yield page, task, row
    end
  end
end
