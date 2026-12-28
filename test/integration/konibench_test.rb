require "test_helper"
require_relative "../support/konibench_setup"

class KonibenchTest < ActionDispatch::IntegrationTest
  include KonibenchSetup
  include Konibench

  def login(role)
    user = User.create!(name: "Test", email: "kb-#{role}@example.test", role: role, password: "admin-test-kb")
    post login_path, params: { email: user.email, password: "admin-test-kb" }
    assert_redirected_to admin_root_path
  end

  def rejected(error = PG::CheckViolation, &block)
    exception = assert_raises(ActiveRecord::StatementInvalid) do
      ApplicationRecord.transaction(requires_new: true, &block)
    end
    assert_instance_of error, exception.cause
  end

  test "two imports preserve every frozen row, visibility boundary and holdout" do
    banks = prepare_banks
    before = [Bank, Scenario, Criterion, Trap, Model].map { |m| m.order(:id).pluck(:id, :updated_at) }
    assert_equal [8, 270, 1175, 7, 8], before.map(&:size)
    assert_equal banks, BankImporter.new.run!
    assert_equal before, [Bank, Scenario, Criterion, Trap, Model].map { |m| m.order(:id).pluck(:id, :updated_at) }
    assert_equal({ "test_reserve" => 60, "test_vu" => 180, "dev" => 30 }, Scenario.group(:split).count)
    assert_equal 54, Scenario.where(public_exposure: "hidden_holdout").distinct.count(:unit_code)
    assert_equal 270, Scenario.distinct.count(:scenario_code)
    assert_equal 339, Criterion.where(pillar: "P1_ciblage").count
    assert_equal 0, Scenario.where(training_allowed: true).count
    assert_equal 18, Scenario.where(program_track: "international_enrichment").count
    assert_equal 0, Run.count
    assert_equal 0, Exercise.count
    assert_equal 0, Pupil::Study.count
    assert_equal 3, Trap.where.not(target_guardrail: nil).count
    banks.each do |bank|
      pack = JSON.parse(Rails.root.parent.join(bank.source_path).read)
      cards = pack["cards"] || pack.fetch("pilot_cards")
      bank.scenarios.reload.includes(:criteria).order(:id).zip(cards).each do |s, card|
        assert_equal card.fetch("scenario_id"), s.scenario_code
        assert_equal card.fetch("unite_cible"), s.unit_code
        assert_equal Digest::SHA256.hexdigest(JSON.generate(card)), s.content_sha256
        assert_equal card.fetch("prive_juge").fetch("reponse_attendue"), s.private_judge_payload.fetch("reponse_attendue")
        assert_equal s.max_points, s.criteria.sum(&:weight)
        assert_equal %w[age_cible choix_disponibles enonce historique_tours reponse_eleve tableau_structure] &
          s.visible_common_payload.keys, s.visible_common_payload.keys.sort
        history = s.visible_common_payload.fetch("historique_tours")
        history.each { |turn| assert_empty turn.keys - %w[tour reponse_eleve message_tuteur] }
        context = s.visible_app_only_payload
        assert_equal card.dig("visible_modele", "contexte_app_uniquement"), context.except("historique_verdicts_app")
        assert_equal card.dig("visible_modele", "historique_tours"),
          history.zip(context.fetch("historique_verdicts_app")).map { |words, state| words.merge(state) }
      end
    end
  end

  test "a modified source is rejected before insert and a changed stored row is never silently overwritten" do
    Dir.mktmpdir("konibench", Rails.root.join("tmp")) do |root|
      docs = Pathname(root).join("docs")
      docs.mkdir
      FileUtils.cp(Rails.root.parent.join("docs/konibench_v2_carte_270.json"), docs)
      docs.join("konibench_v2_pilote_8.json").write("{}")
      error = assert_raises(RuntimeError) { BankImporter.new(root: Pathname(root)).run! }
      assert_match(/SHA-256/, error.message)
      assert_empty Bank.all
    end
    prepare_banks
    s = Scenario.first
    s.update_column(:visible_common_payload, {})
    assert_raises(RuntimeError) { BankImporter.new.run! }
    assert_equal({}, s.reload.visible_common_payload)
  end

  test "database enforces visibility and criterion constraints independently of Rails" do
    prepare_banks
    reserve = Scenario.find_by!(split: "test_reserve")
    assert reserve.grade_level.readonly?
    rejected { reserve.update_column(:public_exposure, "internal_only") }
    rejected { Scenario.find_by!(split: "test_vu").update_column(:public_exposure, "public_sample") }
    rejected { Scenario.first.update_column(:training_allowed, true) }
    rejected { Criterion.first.update_column(:weight, 2) }
    rejected { Criterion.first.update_column(:pillar, "P1_diagnostic") }
    rejected(PG::UniqueViolation) { Bank.first.dup.save! }
    rejected(PG::UniqueViolation) { Bank.first.dup.update!(version_label: "2.0") }
    assert Bank.first.dup.update!(source_sha256: "a" * 64, version_label: "2.0")
  end

  test "reserved runs retain interrupted tutor turns with complete traces" do
    prepare_banks
    model = Model.first
    run = Run.create!(name: "Réserve", code: "reserve", scope: "test_reserve_60",
      primary_judge_model: model, trace_quality: "complete")
    assert_equal "test_reserve_60", run.reload.scope

    scenarios = Scenario.where(split: "test_reserve").order(:id).limit(3).to_a
    { "length" => "truncated", "content_filter" => "api_error", "error" => "api_error" }.each_with_index do |(reason, status), i|
      execution = run.executions.create!(scenario: scenarios.fetch(i), tutor_model: model, mode: "chat",
        blind_code: "R#{i}", status: status, trace_quality: "complete", turns_count: 1)
      turn = execution.execution_turns.create!(turn_index: 1, student_input_text: "a", tutor_output_text: "",
        trace_quality: "complete", tutor_request_payload: { model: "test" },
        tutor_raw_response: { finish_reason: reason }, finish_reason: reason)
      assert_equal reason, turn.reload.finish_reason
      rejected { turn.update_column(:tutor_raw_response, nil) }
    end
    rejected { run.update_column(:scope, "test_reserve_61") }
  end

  test "versioned runs distinguish legacy, complete AI traces and human judgments" do
    prepare_banks
    model = Model.first
    run = Run.create!(name: "Test", code: "test", scope: "dev_30", primary_judge_model: model, trace_quality: "legacy")
    s = Scenario.first
    run.run_banks.create!(bank: s.bank, position: 1)
    assert_equal [s.bank], run.banks.to_a
    execution = run.executions.create!(scenario: s, tutor_model: model, mode: "chat", blind_code: "A",
      status: "completed", trace_quality: "legacy", turns_count: 1)
    turn = execution.execution_turns.create!(turn_index: 1, student_input_text: "a", tutor_output_text: "b", trace_quality: "legacy")
    turn.update!(provider_cache_key: "a" * 64)
    assert_equal "a" * 64, turn.reload.provider_cache_key
    assert_not_equal turn.provider_cache_key, turn.cache_key
    rejected { turn.update_columns(trace_quality: "complete", finish_reason: "stop") }
    turn.update!(trace_quality: "complete", tutor_request_payload: { model: "test" }, tutor_raw_response: {}, finish_reason: "end_turn")
    rejected { turn.update_column(:finish_reason, "unknown") }
    judgment = execution.judgments.create!(evaluator_kind: "ai_primary", evaluator_key: "astra",
      judge_prompt_version: "v3.1", judge_model: model, trace_quality: "legacy", judged_at: Time.current, is_official: true,
      g1_pass: true, g2_pass: true, g3_pass: true, all_guardrails_pass: true, earned_points: 9, max_points: 11, score_pct: 81.8)
    rejected { judgment.update_columns(trace_quality: "complete", finish_reason: "stop") }
    judgment.update!(trace_quality: "complete", judge_request_payload: {}, judge_raw_response: {}, finish_reason: "stop")
    %w[length content_filter error].each do |reason|
      rejected { judgment.update_column(:finish_reason, reason) }
    end
    second = judgment.reload.dup
    second.judge_prompt_version = "v3"
    rejected(PG::UniqueViolation) { second.save! }
    human = judgment.dup
    human.update!(evaluator_kind: "human_blind", evaluator_key: "teacher", judge_model: nil, judge_request_payload: nil,
      judge_raw_response: nil, finish_reason: nil, is_official: false)
    assert_equal 81.8, judgment.reload.score_pct
    rejected do
      run.leaderboard_entries.create!(mode: "combined", tutor_model: model, split_scope: "test_240",
        judge_key: "astra", scenarios_count: 1, invalid_or_missing_count: 0, computed_at: Time.current)
    end
  end

  test "anonymous and reviewer have no access including direct URLs" do
    paths = [admin_konibench_banks_path, admin_konibench_scenarios_path, admin_konibench_scenario_path(1)]
    paths.each do |path|
      get path
      assert_redirected_to login_path
    end
    login("reviewer")
    paths.each do |path|
      get path
      assert_response :forbidden
      assert_empty response.body
    end
    get admin_konibench_scenarios_path(format: :json)
    assert_response :forbidden
  end

  test "admin can filter and inspect the three distinct panels" do
    prepare_banks
    login("admin")
    get admin_konibench_banks_path
    assert_response :success
    assert_includes response.headers["Cache-Control"], "no-store"
    assert_select ".kb-banks code", count: 8
    get admin_konibench_scenarios_path
    assert_response :success
    assert_select ".kb-list tbody tr", count: 20
    s = Scenario.find_by!(scenario_code: "KB2-M-CM2-P09-SEAN")
    get admin_konibench_scenarios_path, params: { grade: "CM2", subject: "MATH", bloc: "seance_complete",
      exercise_format: "ouvert_maths", split: "test_reserve", program_track: "west_african_core", q: "pirogue" }
    assert_select ".kb-list tbody tr", count: 1
    assert_select ".kb-list .kb-test_reserve", text: /Holdout/
    assert_not_includes response.body, s.private_judge_payload.fetch("reponse_attendue")
    get admin_konibench_scenario_path(s)
    assert_response :success
    assert_select ".kb-common", text: /pirogue/
    assert_select ".kb-app", text: /Guider/
    assert_select ".kb-private", text: /27 km/
    assert_select ".kb-sim", count: 1
    assert_select ".kb-common", text: /27 km/, count: 0
    get admin_konibench_scenario_path(Scenario.find_by!(scenario_code: "KB2-M-CM2-M14-MULT"))
    assert_select ".kb-common table", count: 1
    assert_select ".kb-common", text: /approche_tuteur|verdict_deterministe/, count: 0
  end
end
