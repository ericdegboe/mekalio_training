# frozen_string_literal: true

require "test_helper"
require_relative "../support/worksheet_examples"

class PupilReasoningSheetsTest < ActionDispatch::IntegrationTest
  include WorksheetExamples

  BATCHES = {
    documents: [%w[document.evidence document.compare document.links], 300],
    pictures: [%w[picture.scene cards.sort cards.pattern], 138],
    charts: [%w[table.data chart.legend map.plan], 42]
  }.freeze

  BATCHES.each do |batch, (layouts, size)|
    test "#{batch} in all #{size * 4} editions use the live data, alternatives, marks and worked answers" do
      each_sheet(inventory("CT", layouts), size) do |support, row|
        check_content(support, row)
        check_controls(support, row)
        check_explanation(support, row)
      end
    end

    test "#{batch} render the response, alternative pages, partial work, lesson and result" do
      each_sheet(inventory("CT", layouts), size, browser: true) do |support, row|
        check_journey(support, row)
      end
    end
  end

  test "complete scenes place the pencil directly on the visible panels and retain text when needed" do
    scenes = inventory("CT", %w[picture.scene]).reject { |row| row["template"] == "origin" }
    each_sheet(scenes, 66) do |support, row|
      page = support.notebook_page
      assert_equal :scene, page.layout.mode
      marks = support.workspace
      if page.native_scene || page.pictures.complete_rows?
        assert page.picture_rows?(:scene), row["id"]
        if marks
          assert marks.panels?, row["id"]
          assert_equal page.table.rows.map { |line| line.join(" · ") }, marks.rows.flatten(1).map(&:last)
        end
      else
        refute page.picture_rows?(:scene), row["id"]
        refute marks&.panels?, row["id"]
      end
      support.study.phase = "demonstration"
      worked = support.worked_example
      table = page.table
      count = table.rows.each_index.sum do |line|
        table.columns.each_index.count { |col| worked.cell_clue?(table, line, col, 1) }
      end
      assert_operator count, :<=, table.rows.size * table.columns.size * 0.7, row["id"]
    end
  end

  private

  def check_content(support, row)
    page = support.notebook_page
    id = row.fetch("id")
    assert_equal row["template"], page.template, id
    assert_equal row["fields"].pluck("options"), page.fields.pluck("options"), id
    assert_equal row["active_targets"].sort, page.targets.sort, id
    assert_equal row["question"].squish, page.question.squish, id
    assert_equal row["scene"].squish, page.scene.squish, id
    source = row.fetch("support")
    if page.layout.mode == :parcel
      refute_includes page.table.columns, "Ce que je vois"
      assert_includes page.statement, source.fetch("rows").first[1], id
    else
      public_table = MekaV2::Pupil::Evidence.arrange(source)
      assert_equal public_table.fetch("rows"), page.table.rows, id
      assert_equal Array(public_table["context"]), page.table.context, id
      page.table.context.each { |text| assert_includes page.statement, text, id }
    end
    screen = MekaV2::Pupil::PublicScreen.new(support)
    ui = screen.pupil(nil)
    assert_equal support.actions.pluck("description"), ui["available_tools"], id
    refute_match(/revision|blind_id|error_family_id|strategy_id|proof_source/, ui["content"], id)
    right, = answer_options(support.task.exercise)
    event = screen.form_event(form_for(support.task.exercise, right), nil)
    assert_equal right, screen.decode(event.fetch("fields")), id
    assert_raises(MekaV2::Pupil::StudyFlow::Stale) { support.worked_example }
  end

  def check_controls(support, row)
    id = row["id"]
    expected = expected_views(row).map { |v| v["slot"] == "concrete" ? :pictorial : v.fetch("slot").to_sym }
    assert_empty expected - support.alternatives.keys, id
    check_ink(support, id)
    support.alternatives.each_key.with_index do |view, i|
      support.choose!("s#{i + 1}")
      assert_equal view, support.view, id
      assert_equal view, support_for(support.study).view, id
      check_ink(support, id)
      support.choose!("s1")
      assert_equal :base, support.view, id
    end
  end

  def check_explanation(support, row)
    id = row["id"]
    study = support.study
    task = support.task
    flow = MekaV2::Pupil::StudyFlow.new(study)
    right, misses = answer_options(task.exercise)
    assert_equal 3, flow.threshold, id
    hints = misses.cycle.take(3).map.with_index do |answer, i|
      result = flow.assess(task, answer)
      assert_equal i + 1, study.errors_count, id
      assert_includes %w[incorrect partiel], result[:status], id
      support.notebook_page.hint(result[:fields], i + 1)
    end
    assert_not_equal hints[0], hints[1], id
    check_demo(support, row, right)
    assert_equal task.exercise.payload.dig("correction", "steps").map(&:squish).join(" "), support.worked_example.steps.join(" "), id
    study.phase = "exercise"
    assert_equal "juste", flow.assess(task, right)[:status], id
  end

  def check_journey(support, row)
    study = support.study
    id = row["id"]
    check_desk(support, row)
    assert_equal support.notebook_page.table.context.map(&:squish), css_select(".worksheet-context").map { |p| p.text.squish }, id
    flow = MekaV2::Pupil::StudyFlow.new(study)
    right, wrong = answer_options(support.task.exercise)
    wrong.cycle.take(3).each_with_index do |answer, i|
      flow.submit(study.turn_token, answer)
      assert_equal i + 1, study.errors_count, id
      next unless i.zero?

      assert_equal "PARTIEL", study.last_submission.verdict_deterministe, id if right.size > 1
      check_alternatives(study, row, answer)
    end
    check_frames(support_for(study), id)
    check_evidence_progression(id)
    study.update!(phase: "exercise", errors_count: 0, observations: [], focus_field: nil)
    flow.submit(study.turn_token, right)
    assert_equal "summary", study.phase, id
    display(study)
    assert_select "[data-worksheet-result]", count: right.size
  end

  def check_evidence_progression(id)
    positions = css_select("[data-adaptive-frame]").take(2).map do |frame|
      cells = frame.css(".worksheet-cell, tbody th, tbody td")
      (0...cells.length).select { |i| cells[i]["class"].to_s.split.include?("worksheet-clue") }
    end
    assert_not_equal positions.first, positions.last, "#{id} · distinct points of attention"
  end

  def check_alternatives(study, row, answer)
    support = support_for(study)
    assert_equal :base, support.view, row["id"]
    support.alternatives.each_key do |view|
      support.act!(support.action_map.fetch(view).fetch("ref"))
      study.save!
      check_desk(support, row)
      assert_equal form_for(support.task.exercise, answer).values.flatten.sort,
        css_select(".pupil-choice-card input[checked]").map { |input| input["value"] }.sort, row["id"]
      support.act!(support.action_map.fetch(:base).fetch("ref"))
    end
    study.save!
  end
end
