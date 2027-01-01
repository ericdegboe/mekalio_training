# frozen_string_literal: true

require "test_helper"
require_relative "../support/math_examples"
require_relative "../support/math_demonstration_checks"
require_relative "../support/worksheet_examples"

class PupilMathSheetsTest < ActionDispatch::IntegrationTest
  SavedSubmission = Data.define(:submitted_answer, :field_verdicts)

  include WorksheetExamples
  include MathExamples
  include MathDemonstrationChecks

  BATCHES.each_key do |batch|
    test "#{batch} materials, actions, answers and explanations use each edition" do
      each_math_sheet(batch) do |support, row|
        check_content(support, row)
        check_tools(support, row)
        check_threshold(support, row)
      end
    end

    test "#{batch} render all views, answers and visual stages" do
      each_math_sheet(batch, browser: true) { |support, row| check_journey(support, row) }
    end
  end

  test "contextual comparisons keep the right tools through an error and demonstration" do
    rows = math_editions.select do |row|
      row["views"].any? { |view| view["slot"] == "bar_model" && component(view["display"]) != "bars.model" }
    end
    each_sheet(rows, 62, browser: true) do |support, row|
      assert_not_includes support.alternatives, :bar_model, row["id"]
      check_content(support, row)
      check_tools(support, row)
      check_journey(support, row)
    end
  end

  test "a saved week returns from retired bars to the calendar with the child's marks intact" do
    rows = math_editions.select { |row| row["exercise"] == "M-CI-M05-FINDWEEKDAY1" }
    each_sheet(rows, 1) do |support, row|
      study = support.study
      study.observations = support.workspace.apply(1) + [{ "vue" => "bar_model" }]
      resumed = support_for(study)
      assert_equal :base, resumed.view, row["id"]
      assert_equal [1], resumed.workspace.selected
      assert_not_includes resumed.alternatives, :bar_model
      resumed.choose!("s1")
      assert_equal :week_cycle, resumed.view
      assert_equal [1], support_for(study).workspace.selected
      assert_equal 0, study.errors_count
    end
  end

  private

  def each_math_sheet(batch, browser: false)
    # The original carry_sum notebook has its own full integration matrix.
    rows = math_batch(batch).reject { |row| row["template"] == MekaV2::Pupil::BundlePage::TEMPLATE }
    size = BATCHES.fetch(batch).first - (batch == :calculation ? 2 : 0)
    each_sheet(rows, size, browser: browser) do |support, row|
      if support.task.estimation
        display(support.study) if browser
        assert_nil support.task.estimation.measurement
        result = flow(support).assess(support.task, { "idee" => "A" })
        assert_equal "estime", result[:status]
        support.study.save! if browser
        support = support_for(support.study)
        assert support.task.estimation.measurement
      end
      yield support, row
    rescue StandardError => e
      raise e.class, "#{row['id']} · #{e.message}", e.backtrace
    end
  end

  def flow(support) = MekaV2::Pupil::StudyFlow.new(support.study)

  def check_content(support, row)
    id = row["id"]
    page = support.notebook_page
    task = support.task
    assert support.mathematics?, id
    assert page.title.present? && page.question.present?, id
    assert_empty requested_materials(row) - page.plan.materials.values.map { |m| [m.display, m.pencil] }, id
    screen = MekaV2::Pupil::PublicScreen.new(support)
    assert_equal support.actions.pluck("description"), screen.pupil(nil)["available_tools"], id
    assert_raises(MekaV2::Pupil::StudyFlow::Stale) { support.worked_example }
    event = screen.form_event(input(task, solution(task)), nil)
    decoded = screen.decode(event.fetch("fields"))
    if task.fields.any? { |field| field["options"].any? }
      saved = SavedSubmission.new(decoded, {})
      assert_equal event.fetch("fields").values, screen.pupil(saved).fetch("fields").pluck("selection"), id
    end
    grade = MekaV2::Pupil::Grading
    assert_equal "juste", grade.grade(task.exercise.payload, decoded)[:status], id
    task.fields.select { |field| task.whole_number_fraction?(field) }.each do |field|
      key = field["id"]
      next unless solution(task)[key].is_a?(Integer)

      raw = input(task, solution(task))
      number = raw.fetch(key)
      typed = task.decode(raw.merge(key => { "numerator" => number, "denominator" => "" }))
      assert_equal "juste", grade.grade(task.exercise.payload, typed)[:status], id
      assert_equal "incorrect", grade.grade(task.exercise.payload, decoded.merge(key => "1/31"))[:fields][key], id
      assert_equal :reduce, grade.grade(task.exercise.payload, decoded.merge(key => "#{number.to_i * 2}/2"))[:reasons][key], id
    end
  end

  def check_tools(support, row)
    id = row["id"]
    page = support.notebook_page
    views = support.alternatives.keys
    assert_equal page.plan.materials.keys, [:base, *views], id
    ([:base] + views).each do |view|
      if view != :base
        support = support_for(support.study)
        index = support.alternatives.keys.index(view)
        support.choose!("s#{index + 1}")
      end
      assert_equal view, support_for(support.study).view, id
      check_workspace(support, view, id)
      if page.plan[view].paper?
        support.write_draft!(["1,5+2", "", "", ""])
        assert_equal "1,5+2", support_for(support.study).draft.lines.first, id
      end
      check_labels(support, id) if support.workspace.is_a?(MekaV2::Pupil::Mathematics::BandNotes)
      check_ink(support, id)
      next if view == :base

      support.choose!("s1")
      assert_equal :base, support.view, id
    end
  end

  def check_workspace(support, view, id)
    page = support.notebook_page
    material = page.plan[view]
    case material.pencil
    when nil then assert_nil support.workspace, id
    when "paper.grid", "paper.decomposition" then assert support.action_map.key?(:write), id
    when "paper.calculator" then assert_equal :calculator, support.task.local_tool&.fetch(:kind), id
    else
      assert support.workspace, "#{id} · #{material.pencil}"
      assert_not_empty support.workspace.controls, id
    end
    if material.display == "geometry.hundred"
      assert_equal 100, page.figure(view).initial.targets.size, id
    end
    check_shared_dates(page, id) if view == :strip
    check_partition(page, id) if view == :partition
    check_cutting(page.figure(view), id) if support.workspace.is_a?(MekaV2::Pupil::Mathematics::CuttingDesk)
  end

  def check_labels(support, id)
    figure = support.notebook_page.figure(support.view)
    assert figure.labels.excluding("?").all? { |text| figure.scene.include?(text) }, id
    tag, value = support.workspace.tags.first
    selected = support.workspace.apply(tag)
    assert_equal tag, figure.marks(selected).picked, id
    placed = figure.marks(selected).apply(0)
    desk = figure.marks(placed)
    assert_equal({ 0 => value }, desk.notes, id)
    assert_includes desk.observations.join, value, id
    assert_nil desk.picked, id
    assert_empty figure.marks(desk.apply(0)).notes, id
    assert_equal selected, desk.apply(:undo), id
    assert_empty desk.apply(:reset), id
  end

  def check_cutting(figure, id)
    source = figure.marks([])
    assert source.samples.all? { |strip| strip.parts == 1 && strip.ink.empty? }, id
    history = []
    [[0, :cut, 7], [0, :mark, 5], [0, :move, 2]].each do |step|
      desk = figure.marks(history)
      action = desk.index(*step)
      assert desk.controls.assoc(action), id
      history = desk.apply(action)
    end
    sample = figure.marks(history).samples.first
    assert_equal [7, [5], 2], [sample.parts, sample.ink, sample.position], id
    desk = figure.marks(history)
    assert_equal 14, figure.marks(desk.apply(:undo)).samples.first.position, id
    assert_empty desk.apply(:reset), id
    assert_equal sample.parts, desk.samples.first.parts, id
    assert_nil desk.controls.assoc(desk.index(0, :mark, 7)), id
    assert_nil desk.controls.assoc(desk.index(0, :move, sample.limit + 1)), id
  end

  def check_shared_dates(page, id)
    calendar = page.workspace(:base, [])
    strip = page.workspace(:strip, [])
    first = strip.window.begin
    history = calendar.apply(first)
    assert_equal calendar.controls.assoc(first), strip.controls.assoc(first), id
    strip = page.workspace(:strip, history)
    assert strip.marked?(first), id
    back = page.workspace(:base, strip.apply(first + 1))
    assert_equal [first, first + 1], back.selected, id
    assert_equal history, back.apply(:undo), id
  end

  def check_partition(page, id)
    history = page.workspace(:base, []).apply(0)
    bar = page.workspace(:partition, history)
    assert_equal 1, bar.amounts.first, id
    assert_equal page.stock.units - 1, bar.remaining, id
    position = bar.boundary_index(0, 0)
    assert bar.controls.assoc(position), id
    moved = page.workspace(:base, bar.apply(position))
    assert_equal [0, 1], moved.amounts.first(2), id
    assert_equal bar.remaining, moved.remaining, id
    assert_nil moved.controls.assoc(position), id
    assert_equal history, moved.apply(:undo), id
    assert_raises(MekaV2::Pupil::AdaptiveSupport::Unavailable) do
      page.workspace(:base, bar.apply(bar.boundary_index(0, 2)))
    end
  end

  def check_threshold(support, row)
    id = row["id"]
    task = support.task
    runner = flow(support)
    right = solution(task)
    assert_equal "juste", runner.assess(task, right)[:status], id
    support.study.phase = "exercise"
    limit = runner.threshold
    attempts(task).cycle.take(limit).each_with_index do |wrong, i|
      result = runner.assess(task, wrong, repere: "support")
      assert_includes %w[incorrect partiel], result[:status], "#{id} #{wrong.inspect}"
      assert_equal i + 1, support.study.errors_count, id
      next if i + 1 == limit

      refute_equal "demonstration", support.study.phase, id
      assert support.notebook_page.hint(result[:fields], i + 1).present?, id
    end
    check_demo(support, row, right)
    check_illustration(support, id)
  end

  def check_journey(support, row)
    id = row["id"]
    study = support.study
    verify_material(support, id)
    runner = flow(support)
    attempts(support.task).cycle.take(runner.threshold).each_with_index do |answer, i|
      runner.submit(study.turn_token, answer, repere: "support")
      assert_equal i + 1, study.errors_count, id
      check_alternatives(study, id) if i.zero?
    end
    desk = support_for(study)
    check_frames(desk, id)
    check_bar_frames(desk, id) if desk.notebook_page.figure(:base).partial == "bars"
    check_instruments(row)
    study.update!(phase: "exercise", errors_count: 0, observations: study.observations.grep(/\Aestimation:/), focus_field: nil)
    runner.submit(study.turn_token, solution(support.task))
    assert_equal "summary", study.phase, id
    display(study)
    assert_select "[data-worksheet-result]", count: support.fields.size
  end

  def check_instruments(row)
    expected = row.dig("demo", "demo_only")
    return if expected.empty?

    used = css_select("[data-adaptive-frame] [data-demonstration-tool]").map { |el| el["data-demonstration-tool"] }
    assert_empty expected - used, row["id"]
  end

  def check_alternatives(study, id)
    active = support_for(study)
    views = active.alternatives.keys
    assert_equal active.notebook_page.plan.materials.keys.sort, [active.view, *views].sort, id
    verify_material(active, id) if active.view != :base || study.phase == "proof"
    return verify_proof_switches(active, views, id) if study.phase == "proof"

    start = study.observations
    views.each_with_index do |view, i|
      desk = support_for(study)
      desk.choose!("s#{i + 1}")
      study.save!
      assert_equal view, desk.view, id
      verify_material(desk, id)
      study.update!(observations: start)
    end
  end

  def verify_proof_switches(active, views, id)
    study = active.study
    views.each do |view|
      [view, active.view].each do |target|
        action = support_for(study).action_map.fetch(target)
        post gesture_eleve_unit_path(study.curriculum_unit),
          params: { turn: study.turn_token, support_action: action.fetch("ref") }
        assert_response :redirect
        desk = support_for(study.reload)
        assert_equal [target, "proof", 1], [desk.view, study.phase, study.errors_count], id
        verify_material(desk, id)
      end
    end
  end

  def check_bands(figure, id)
    assert_select ".math-bar", count: figure.names.size
    assert_select ".math-bar .math-stroke.is-marked, .math-note", count: 0
    if figure.view == :base && figure.question.include?("case vide")
      assert_equal ["?"], css_select("button.math-tag").map(&:text), id
    end
    if figure.original
      source = css_select("[data-bar-source]").sole
      assert_equal figure.original.display, source["data-bar-source"], id
      assert_empty source.css("button, select, input, [data-worksheet-result]"), id
    elsif figure.view != :base
      assert_select "[data-bar-source]", count: 0
      assert_equal figure.labels, css_select("button.math-tag").map(&:text), id
      assert_operator figure.labels.size, :>, 1, id
    end
  end

  def verify_material(support, id)
    display(support.study)
    assert_select ".math-sheet[data-worksheet-stage='0']", { count: 1 }, id
    assert_select "[data-adaptive-frame], [data-worksheet-result]", count: 0
    assert_select "[data-grading-form] [type=submit]", count: 1
    if support.study.phase == "proof"
      assert_select "input[name=repere][required]", count: 2
      assert_select "[data-grading-form] input[name^='answer'][checked]", count: 1
      assert_select "[data-speak], [data-verdict]", count: 0
    end
    figure = support.notebook_page.figure(support.view)
    assert_select ".worked-bands, .math-join", count: 0
    check_bands(figure, id) if figure.is_a?(MekaV2::Pupil::Mathematics::Bars)
    if %w[unit_fraction pick_fraction].include?(figure.template) && figure.partial == "ribbons"
      expected = figure.rows.pluck(-1)
      actual = css_select(".math-strip").map do |strip|
        strip.css(".math-part").index { |part| part.text.strip == "★" }&.next
      end
      assert_equal expected, actual, id
    end
    if figure.display == "ribbons.length"
      assert_select ".strip-graduations", count: figure.rows.size
      assert_equal ["--divisions: #{figure.rows.map(&:last).max}"], css_select(".strip-graduations").map { |node| node["style"] }.uniq
    end
    assert_select "[data-local-tool]", count: 1 if support.notebook_page.plan[support.view].pencil == "paper.calculator"
    css_select(".math-sketch svg[role=img]").each do |drawing|
      assert drawing["aria-label"].present?, id
      assert_not_equal "Figure de l’exercice", drawing["aria-label"], id
    end
    rendered = css_select("input[name=support_action], select[name=support_action] option").map { |el| el["value"] }
    rendered.concat(css_select("[data-write-action]").map { |el| el["data-write-action"] })
    assert_equal support.actions.pluck("ref").sort, rendered.sort, id
  end
end
