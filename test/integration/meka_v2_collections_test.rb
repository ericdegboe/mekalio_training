require "test_helper"
require_relative "../support/meka_v2_review_scope"

class MekaV2CollectionsTest < ActionDispatch::IntegrationTest
  PILOT = MekaV2::Sources::MATH_PILOT
  SUBJECT = "MATH"
  LOT = "2C-CI-2"

  setup do
    @admin = User.create!(name: "Relecture", email: "collection@example.test", password: "local-test-password")
  end

  test "a first import of the new unit keeps the whole lesson and all six choices reviewable without private fields" do
    import_pilot
    unit = CurriculumUnit.find_by!(code: PILOT)
    lesson = unit.lessons.sole
    assert_equal 5, lesson.progressive_steps["steps"].size
    assert_equal 2, lesson.worked_examples.size
    assert_equal 345, lesson.autonomy_contract.fetch("speech_passages").size
    assert lesson.speech_scripts.any? { |s| s["roles"].include?("course_voice") }
    assert lesson.speech_scripts.all? { |s| !s.fetch("media_available") }
    assert_equal [4], unit.error_families.map { |e| e.strategy.dig("demonstration", "after_errors") }.uniq
    post login_path, params: { email: @admin.email, password: "local-test-password" }
    get admin_record_path("units", unit)
    assert_response :success
    assert_select ".lesson-content .material-preview", count: 8
    assert_select ".unit-task .material-preview", count: 6
    folder = MekaV2::Sources.units(SUBJECT).join(PILOT)
    source = MekaV2::Sources.json(folder.join("validation.json")).fetch("exercises")
    records = MekaV2::Document.compile(MekaV2::Sources.json(folder.join("v2_batch.json")))
    unit.exercises.order(:id).each do |e|
      assert_equal source.fetch(e.code).fetch("revision"), e.provenance.fetch("revision")
      assert_equal records.fetch(e.code), e.payload
      assert_equal Meka::Exercise.digest(e.payload), e.revision
      e.probes.each { |p| assert_equal p.fetch("expected"), MekaV2::Grading.grade(e.payload, p.fetch("fields")).fetch(:status) }
      get admin_record_path("exercises", e)
      assert_response :success
      assert_select ".collection-task .scene", e.payload.dig("steps", 0, "scene")
      assert_select ".collection-task .prompt", e.payload.dig("steps", 0, "prompt")
      assert_equal e.payload.dig("steps", 0, "scene").scan(/\d+ \p{L}+/), css_select(".collection-task .scene .story-group").map(&:text)
      assert_select ".collection-task .material-preview", count: 1
      assert_equal e.template_payload.dig("variables", "item", "choices"), css_select("#edition .collection-inputs li code").map(&:text)
      assert_select "#edition .collection-inputs", /total de 10/
      assert_select ".collection-choices button[aria-pressed=false]", count: 2
      assert_equal e.payload.dig("interaction", "fields", 0, "options"), css_select(".collection-choices button").map(&:text)
      assert_equal [31, 43, 40, 60], css_select(".source-panel > .src-tabs > .src-tab").map { |b| b.text.split.last.to_i }
      raw = css_select(".collection-task script[type='application/json']").sole.text
      refute_match(/"(?:private|correction|reference|speech_passages|course_cards|template_payload|reference_inputs|solution|probes)":/, raw)
      assert_equal e.payload.dig("source","support"), JSON.parse(raw).dig("view","support")
      assert_equal %w[a_preciser incorrect juste manquant], e.probes.pluck("expected").sort
      assert_equal 3, e.speech_specs.size
    end
  end

  test "replaying the current CI originals preserves identifiers, the old receipt and later edits" do
    import_pilot
    unit = CurriculumUnit.find_by!(code: PILOT)
    before = identifiers(unit)
    old = ImportBatch.sole.attributes
    import_pilot
    assert_equal before, identifiers(unit)
    assert_equal old, ImportBatch.find(old.fetch("id")).attributes
    assert_equal [MekaV2::Sources.stamp(SUBJECT, PILOT)], ImportBatch.order(:id).pluck(:manifest_sha256)
    assert_equal [1], unit.exercises.distinct.pluck(:version_number)
    assert_equal 1, unit.lessons.sole.version_number
    assert_equal ["draft"], unit.exercises.distinct.pluck(:status)
    refute unit.exercises.any? { |e| e.training_allowed || e.publication_allowed }
    ex = unit.exercises.find_by!(code: "#{PILOT}-PLUS1")
    MekaV2::Editor.apply!(ex, {"reference_inputs" => {"first" => 5, "item" => "chalk", "second" => 1}})
    assert_equal "Ibrahim pose 5 craies dans son panier. Son frère ajoute 1 craie.", ex.payload.dig("steps", 0, "scene")
    assert_includes ex.speech_specs.first.fetch("text"), "une craie"
    saved = ex.reload.attributes
    assert_no_difference("ImportBatch.count") { import_pilot }
    assert_equal saved, ex.reload.attributes
    assert_equal before, identifiers(unit)
  end

  test "a changed original prevents a partial refresh" do
    import_pilot
    unit = CurriculumUnit.find_by!(code: PILOT)
    last = unit.exercises.order(:id).last
    last.update!(template_defaults: last.template_defaults.merge("reference_seed" => -1))
    snapshot = -> { [Lesson, Exercise, ErrorFamily, ImportBatch].map { |model| model.order(:id).map(&:attributes) } }
    before = snapshot.call
    error = assert_raises(RuntimeError) { import_pilot }
    assert_includes error.message, last.code
    assert_equal before, snapshot.call
  end

  test "the editor refuses forbidden objects, excessive totals and numbers outside the analogue domain" do
    import_pilot
    ex = Exercise.find_by!(code: "#{PILOT}-TAS1")
    before = ex.attributes
    [{"item"=>"notebook"}, {"first"=>0}, {"first"=>7, "second"=>8}, {"first"=>5, "second"=>1}].each do |args|
      assert_raises(ArgumentError) { MekaV2::Editor.apply!(ex, {"reference_inputs"=>args}) }
      assert_equal before, ex.reload.attributes
    end
    MekaV2::Editor.apply!(ex, {"reference_inputs"=>{"item"=>"tomato","actor"=>"komi","first"=>1,"second"=>3}})
    assert_equal "Komi a 1 tomate dans un plat et 3 tomates dans un autre plat. Il met toutes ses tomates ensemble.",
      ex.payload.dig("steps",0,"scene")
    assert_equal "Les tomates", ex.payload.dig("source","support","title")
    assert_equal "Plat A (4 tomates).", ex.payload.dig("correction","answer")
  end

  private

  def identifiers(unit)
    [unit.lessons.ids, unit.error_families.order(:code).ids, unit.exercises.order(:code).pluck(:id,:code,:lineage_group_id)]
  end

  def import_pilot
    MekaV2::Importer.new(subject: SUBJECT, grade: "CI", lot: PILOT).run!
  end
end unless MekaV2ReviewScope::SCOPED
