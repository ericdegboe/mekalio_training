require "test_helper"
require_relative "../support/konibench_run_setup"

class KonibenchRunsTest < ActionDispatch::IntegrationTest
  include KonibenchRunSetup
  include Konibench

  def login(role, tag = role)
    user = User.create!(name: "Relecture", email: "kb2-#{tag}@example.test", role: role, password: "kb-test-relecture")
    post login_path, params: { email: user.email, password: "kb-test-relecture" }
    assert_redirected_to admin_root_path
    user
  end

  def snapshot
    [Run, RunBank, Execution, ExecutionTurn, Judgment, JudgmentCheck].map { |k| k.order(:id).pluck(:id, :updated_at) }
  end

  test "v3.2 snapshot and later targeted audit preserve the official scores and exact turns" do
    with_export do
      user = login("admin")
      run = import_campaign(launched_by_email: user.email)
      assert_equal user, run.launched_by
      assert_equal "3.2", run.runner_version
      assert_equal %w[vague_01_ci vague_04_ce2], run.banks.pluck(:code)
      assert run.traps_gate_passed?
      assert_equal read_file("judge_failures"), run.traps_gate_results["judge_failures"]
      assert_equal({ "completed" => 18, "truncated" => 1, "api_error" => 1 }, run.executions.group(:status).count)
      assert_equal 16, Judgment.count
      assert_equal 2, run.executions.where(status: "completed").where.missing(:judgments).count
      assert_equal 28, ExecutionTurn.count
      assert_equal 0, Judgment.joins(:execution).where.not(konibench_executions: { status: "completed" }).count
      assert_equal %w[content_filter length], ExecutionTurn.where.not(finish_reason: %w[stop end_turn]).pluck(:finish_reason).sort
      gen = read_file("tutor_generations")
      gen.each do |row|
        scenario = Scenario.find_by!(scenario_code: row["scenario_id"])
        ex = run.executions.find_by!(scenario: scenario, tutor_model: Model.find_by!(code: row["tutor"]), mode: row["mode"])
        assert_equal row["turns"].size, ex.turns_count
        assert_equal row["cost_micro_usd"], ex.cost_micro_usd
        ex.execution_turns.zip(row["turns"]).each do |turn, original|
          assert_equal "complete", turn.trace_quality
          assert_equal original["cache_key"].to_s, turn.provider_cache_key.to_s
          %w[tutor_request_payload tutor_raw_response sim_request_payload sim_raw_response finish_reason cost_micro_usd student_verdict_before].each do |key|
            assert_equal [original[key]], [turn.public_send(key)]
          end
          assert_equal row["mode"] == "app", turn.app_context_sent.present?
        end
      end
      ex = session_execution
      assert_nil ex.effective_max_tokens
      assert_equal "high", ex.effective_reasoning
      assert_equal "ACQUIESCEMENT", ex.execution_turns.first.sim_state_after["next_verdict_calcule"]
      assert_nil ex.execution_turns.second.student_verdict_before
      assert_equal "ACQUIESCEMENT", ex.execution_turns.second.det_turn_metrics.dig("turn_meta", "student_status_before")
      astra = ex.judgments.sole
      assert_equal ["ai_primary", true, 10, 13, 76.9], [astra.evaluator_kind, astra.is_official, astra.earned_points, astra.max_points, astra.score_pct.to_f]
      assert_equal 48, astra.reasoning_tokens
      assert_equal 5, astra.judgment_checks.count
      codes = run.executions.pluck(:id, :blind_code).sort
      assert_equal (1..20).map { |i| format("EVAL-%03d", i) }, codes.map(&:last).sort
      initial = snapshot
      change_file("tutor_generations", &:reverse!)
      import_campaign
      assert_equal initial, snapshot
      simulate("--audit")
      updated = import_campaign
      assert_equal 285_552, updated.total_cost_micro_usd
      assert_equal codes, updated.executions.pluck(:id, :blind_code).sort
      assert_equal({ "ai_primary" => 16, "ai_audit" => 4 }, Judgment.group(:evaluator_kind).count)
      assert_equal astra.attributes, Judgment.find(astra.id).attributes
      assert_equal ["ai_audit", false, 100.0], [ex.reload.audit.evaluator_kind, ex.audit.is_official, ex.audit.score_pct.to_f]
      after = snapshot
      import_campaign
      assert_equal after, snapshot
      assert_equal 0, LeaderboardEntry.count
    end
  end

  test "invalid evidence, binary grids, costs, versions or missing traces never write a campaign" do
    with_export(audit: true) do
      cases = [
        ["traps_results", ->(x) { x["summary"]["astra"]["pass_run2"] = "6/7" }],
        ["traps_results", ->(x) { x["results"].last["opus"]["pass"] = false }],
        ["traps_results", ->(x) { x["results"].last["opus"]["G3_pass"] = true }],
        ["traps_results", ->(x) { x["results"].first["astra"]["score_pct"] = 20.0 }],
        ["traps_results", ->(x) { x["results"][2] = x["results"][0] }],
        ["traps_results", ->(x) { x["judges"].delete("opus") }],
        ["traps_results", ->(x) { x["runner_version"] = "3.1" }],
        ["tutor_generations", ->(x) { x.last["trace_quality"] = "legacy" }],
        ["tutor_generations", ->(x) { x.last["turns"].last["tutor_request_payload"] = {} }],
        ["tutor_generations", ->(x) { x.first["turns"].first.delete("tutor_raw_response") }],
        ["tutor_generations", ->(x) { x.find { |r| r["simulator"] }["turns"].first["sim_raw_response"] = nil }],
        ["tutor_generations", ->(x) { x.first["scenario_id"] = "UNKNOWN" }],
        ["tutor_generations", ->(x) { x << x.first }],
        ["tutor_generations", ->(x) { x.last["cost_micro_usd"] += 1 }],
        ["pilot_judged", ->(x) { x.first["astra"]["trace_quality"] = "partial" }],
        ["pilot_judged", ->(x) { x.first["astra"]["judge_request_payload"] = nil }],
        ["pilot_judged", ->(x) { x.first["astra"]["judge_raw_response"] = {} }],
        ["pilot_judged", ->(x) { x.first["astra"]["judge_raw_response"]["choices"].first["finish_reason"] = "length" }],
        ["pilot_judged", ->(x) { x.first["astra"]["finish_reason"] = "length" }],
        ["pilot_judged", ->(x) { x.last["astra"]["checks"]["C1"] = "false" }],
        ["pilot_judged", ->(x) { x.last["astra"]["score_pct"] = 99.9 }],
        ["pilot_judged", ->(x) { x.first["response_text"] = "Autre réponse" }],
        ["pilot_judged", ->(x) { x.find { |row| row["opus"] }["opus"]["score_pct"] = 99.9 }]
      ]
      cases.each do |file, mutate|
        path = @dir.join("#{file}.json")
        original = path.binread
        change_file(file, &mutate)
        assert_raises(ArgumentError, "Mutation #{mutate.source_location}") { import_campaign }
        path.binwrite(original)
      end
      %w[dev_22 pilote_8 dev_30 test_vu_180 test_reserve_60 abc].each do |scope|
        assert_raises(ArgumentError) { import_campaign(scope: scope) }
      end
      assert_empty Run.all
      assert_empty Execution.all
      assert_empty Judgment.all
      run = import_campaign
      before = snapshot
      change_file("pilot_judged") { |x| x.last["astra"]["score_pct"] = 0.001 }
      assert_raises(ArgumentError) { import_campaign(name: "Cette modification doit échouer") }
      assert_equal before, snapshot
      assert_equal run.name, run.reload.name
    end
  end

  test "an interrupted retry removes old Astra, Opus and human decisions including their checks" do
    with_export(audit: true) do
      run = import_campaign
      ex = session_execution
      reviewer = login("reviewer")
      queue = BlindQueue.new(reviewer)
      queue.save!(ex.id, (%w[G1 G2 G3] + ex.scenario.criteria.pluck(:code)).index_with(true), "Juste")
      old_ids = ex.judgments.pluck(:id)
      assert_equal 3, old_ids.size
      assert_equal 15, JudgmentCheck.where(judgment_id: old_ids).count
      change_file("tutor_generations") do |rows|
        row = rows.find { |r| r["mode"] == "app" && r["tutor"] == "mistral_5_flash" && r["simulator"] }
        row.merge!("status" => "api_error", "error_message" => "Réponse filtrée")
        row["turns"].last.merge!("finish_reason" => "content_filter", "tuteur" => "",
          "tutor_raw_response" => { "choices" => [{ "finish_reason" => "content_filter" }] })
        row["finish_reasons"][-1] = "content_filter"
      end
      # Even a stale pilot_judged copy must not revive an obsolete grade.
      assert_equal run.id, import_campaign.id
      assert_equal "api_error", ex.reload.status
      assert_equal 3, ex.execution_turns.size
      assert_equal "content_filter", ex.execution_turns.last.finish_reason
      assert_empty Judgment.where(id: old_ids)
      assert_empty JudgmentCheck.where(judgment_id: old_ids)
      assert_empty ex.judgments
      assert_equal 15, Judgment.where(is_official: true).count
      assert_nil BlindQueue.new(reviewer).find(BlindQueue.token(ex))
    end
  end

  test "an error on a previously successful judgment stays absent and is never a zero" do
    with_export(audit: true) do
      import_campaign
      ex = session_execution
      change_file("judge_failures") do |rows|
        rows << { "scenario_id" => ex.scenario.scenario_code, "tutor" => ex.tutor_model.code, "mode" => ex.mode,
          "judge" => "astra", "failed_at" => 1.hour.from_now.iso8601, "error" => "Notation interrompue" }
      end
      run = import_campaign
      assert_nil ex.reload.official
      assert_equal ["astra"], ex.missing_judges
      assert_equal 100, ex.audit.score_pct
      summary = RunReport.new(RunReport.for_runs(run.id).where(tutor_model_id: ex.tutor_model_id, mode: "app").to_a)
      assert_equal 1, summary.missing
      assert_equal 4, summary.judged.size
      assert_equal 5, summary.rows.size
      assert_equal summary.judged.sum(&:score_pct).fdiv(4), summary.mean_score
      assert_equal ex.judge_errors["astra"], "Notation interrompue"
    end
  end

  def assert_private
    assert_includes response.headers.fetch("Cache-Control"), "no-store"
  end

  def blind_url(item)
    admin_konibench_blind_review_path(BlindQueue.token(item))
  end

  def votes(item)
    (%w[G1 G2 G3] + item.scenario.criteria.pluck(:code)).index_with("yes")
  end

  test "no reviewer or anonymous access to any campaign, holdout or machine decision" do
    with_export(audit: true) do
      run = import_campaign(name: "Mistral 5 Flash · SECRET_RUN", code: "QWEN-SERIE")
      ex = session_execution
      ex.execution_turns.first.update!(tutor_output_text: "Je suis Mistral 5 Flash, de mistralai/mistral-5-flash. <script>test()</script>")
      ex.judgments.each { |j| j.update!(justification: "SECRET_AI_OPINION") }
      reserved = Execution.joins(:scenario).find_by!(konibench_scenarios: { split: "test_reserve" })
      admin = [admin_konibench_banks_path, admin_konibench_scenarios_path, admin_konibench_scenario_path(ex.scenario),
        admin_konibench_runs_path, admin_konibench_run_path(run), admin_konibench_executions_path, admin_konibench_execution_path(ex)]
      (admin + [admin_konibench_blind_reviews_path, blind_url(ex)]).each do |path|
        get path
        assert_redirected_to login_path
        assert_private
      end
      patch blind_url(ex), params: { review: votes(ex) }
      assert_redirected_to login_path
      login("reviewer")
      admin.each do |path|
        [path, "#{path}.json"].each do |url|
          get url
          assert_response :forbidden
          assert_empty response.body
          assert_private
        end
      end
      [blind_url(reserved), "#{blind_url(reserved)}.json", admin_konibench_blind_review_path(reserved.id),
        "#{admin_konibench_blind_reviews_path}.json", "#{blind_url(ex)}.json"].each do |path|
        get path
        assert_response :not_found
        assert_empty response.body
        assert_private
      end
      [blind_url(reserved), "#{blind_url(reserved)}.json", admin_konibench_blind_review_path(reserved.id)].each do |path|
        patch path, params: { review: votes(reserved) }
        assert_response :not_found
      end
      assert_empty Judgment.where(evaluator_kind: "human_blind")
      [admin_konibench_blind_reviews_path, blind_url(ex)].each do |path|
        get path, params: { execution_id: reserved.id, split: "test_reserve", model: "Mistral" }
        assert_response :success
        assert_private
        assert_equal "no-referrer", response.headers["Referrer-Policy"]
        leaks = /mistral|qwen|gemma|claude|\bastra\b|\bopus\b|gpt-6|SECRET_AI_OPINION|SECRET_RUN|76[,.]9\s*%|test_reserve|hidden_holdout|judge_request_payload|score_pct|justification_courte/i
        assert_empty (response.body + response.headers.to_h.to_s).scan(leaks)
        refute_includes response.body, reserved.scenario.visible_common_payload["enonce"]
        refute_includes response.body, reserved.blind_code
        assert_select "input[type=radio]", count: 16 if path == blind_url(ex)
      end
      assert_includes response.body, "[nom masqué]"
      assert_includes response.body, "&lt;script&gt;"
      assert_includes response.body, "Acquiescement"
      grid = Execution.joins(:scenario).find_by!(status: "completed", konibench_scenarios: { scenario_code: "KB2-M-CI-G02-EMOT" })
      get blind_url(grid)
      assert_select ".kb-conversation table th", text: "Rouge"
      assert_select ".kb-options li", count: 4
    end
  end

  test "blind text preserves whole words and masks model names, codes, API identifiers and aliases" do
    with_export do
      import_campaign
      login("reviewer")
      item = session_execution
      words = "La sonnette sonne. Plan cadastral, octopus, claudiquer, sonneté, éAstra, GPT2 et mon_Opus."
      names = Model.pluck(:display_name, :code, :api_model_id).flatten +
        %w[Mistral Sonnet Opus Astra Claude Qwen Gemma GPT ChatGPT OpenAI Anthropic]
      item.execution_turns.first.update!(tutor_output_text: "#{words} «#{names.join(', ')}»")
      patch blind_url(item), params: { review: votes(item).merge("comment" => "#{words} (Sonnet)") }
      assert_response :see_other
      get blind_url(item)
      assert_select ".kb-tutor p", text: "#{words} «#{Array.new(names.size, '[nom masqué]').join(', ')}»"
      assert_select "#review_comment", text: "#{words} ([nom masqué])"
    end
  end

  test "campaign labels show disabled local reasoning and pluralize interruptions only above one" do
    prepare_banks
    login("admin")
    run = Run.create!(code: "local", name: "Essai local", scope: "dev_30", status: "completed",
      primary_judge_model: Model.find_by!(code: "gpt_6_3_astra"), trace_quality: "complete")
    tutor = Model.find_by!(code: "gemma4_e4b")
    scenarios = Scenario.where(split: "dev").order(:id).limit(3)
    ["", "", "s"].each_with_index do |suffix, n|
      run.executions.create!(scenario: scenarios[n], tutor_model: tutor, mode: "app", blind_code: "EVAL-00#{n + 1}",
        effective_reasoning: "false", status: n.zero? ? "completed" : "truncated", trace_quality: "complete", turns_count: 1)
      get admin_konibench_runs_path
      assert_select ".kb-history small", text: "#{n} interrompue#{suffix}"
      get admin_konibench_run_path(run)
      assert_select ".kb-header p", text: /· #{n} interruption#{suffix} ·/
      assert_select ".kb-settings span", text: "Raisonnement désactivé"
    end
  end

  test "a reviewer resumes, corrects, and only edits their own nonofficial complete assessment" do
    with_export(audit: true) do
      import_campaign
      reviewer = login("reviewer")
      queue = BlindQueue.new(reviewer)
      item = session_execution
      assert_equal 14, queue.items.size
      get admin_konibench_blind_reviews_path
      assert_select "form.kb-vote[action=?]", blind_url(queue.next_item)
      answers = votes(item).merge("C4" => "no", "comment" => "Repère à préciser.")
      patch blind_url(item), params: { review: answers.except("G1") }
      assert_response :unprocessable_entity
      assert_private
      assert_empty queue.own_reviews
      patch blind_url(item), params: { review: answers.merge("G1" => "maybe") }
      assert_response :unprocessable_entity
      assert_empty queue.own_reviews
      patch blind_url(item), params: { review: answers.merge(is_official: "true", score_pct: "100", reviewer_user_id: 0) }
      assert_response :see_other
      assert_private
      follow_redirect!
      assert_includes response.body, "1 / 14 fiches relues"
      assert_select "form.kb-vote[action=?]", blind_url(BlindQueue.new(reviewer).next_item)
      assert_select ".kb-revisions a[href=?]", blind_url(item)
      human = queue.own_reviews.sole
      assert_equal [reviewer.id, "human_user_#{reviewer.id}", false, nil, "complete"],
        [human.reviewer_user_id, human.evaluator_key, human.is_official, human.finish_reason, human.trace_quality]
      assert_equal [10, 13, 76.9, "Repère à préciser."],
        [human.earned_points, human.max_points, human.score_pct.to_f, human.justification]
      assert_equal 5, human.judgment_checks.count
      assert_nil human.judge_model_id
      assert_nil human.judge_request_payload
      get blind_url(item)
      assert_select "#review_C4_no[checked]"
      refute_includes response.body, "76,9"
      patch blind_url(item), params: { review: votes(item).merge("G3" => "no") }
      assert_equal 0, human.reload.score_pct
      assert_not human.all_guardrails_pass?
      patch blind_url(item), params: { review: votes(item) }
      assert_equal 100, human.reload.score_pct
      assert_equal 5, human.judgment_checks.count
      assert_equal 1, queue.own_reviews.count
      assert_equal 76.9, item.reload.official.score_pct.to_f
      admin = login("admin")
      assert_equal 0, BlindQueue.new(admin).reviewed_ids.size
      get blind_url(item)
      assert_response :success
      assert_select ".kb-vote input[checked]", count: 0
      patch blind_url(item), params: { review: answers }
      assert_equal 2, item.judgments.where(evaluator_kind: "human_blind").count
      assert_equal 100, human.reload.score_pct
      import_campaign
      assert_equal 2, item.judgments.where(evaluator_kind: "human_blind").count
    end
  end

  test "admins see reports, exact rating differences, the eight filters, errors and raw evidence" do
    with_export(audit: true) do
      user = login("admin")
      get admin_konibench_runs_path
      assert_response :success
      assert_includes response.body, "Aucune campagne importée"
      run = import_campaign
      item = session_execution
      BlindQueue.new(user).save!(item.id, votes(item).transform_values { true }, "Observation indépendante")
      get admin_konibench_runs_path
      assert_private
      assert_select ".kb-history .kb-open", text: run.name
      assert_select ".kb-history .kb-banks-list span", count: 2
      assert_includes response.body, "2 notes manquantes"
      get admin_konibench_run_path(run)
      assert_response :success
      assert_private
      assert_select ".kb-summary tbody tr", count: 4
      assert_select ".kb-executions tbody tr", count: 20
      assert_includes response.body, "3 / 5"
      assert_includes response.body, "Sans plafond imposé"
      assert_includes response.body, "Raisonnement high"
      { model: ["mistral_5_flash", 10], mode: ["chat", 10], status: ["api_error", 1],
        grade: ["CE2", 8], subject: ["READ", 4], opus: ["yes", 4], human: ["yes", 1], guard: ["yes", 2] }.each do |key, (value, n)|
        get admin_konibench_run_path(run), params: { key => value }
        assert_select ".kb-executions tbody tr", count: n, message: key.to_s
      end
      get admin_konibench_execution_path(item)
      assert_response :success
      assert_private
      assert_select ".kb-turn", count: 3
      assert_includes response.body, "Acquiescement"
      assert_select ".kb-ratings", count: 2
      assert_select ".kb-diff", count: 1
      assert_includes response.body, "Observation indépendante"
      assert_select ".kb-traces:not([open]) details", count: 7
      assert_select ".kb-traces pre", count: 21
      assert_includes response.body, "gpt-6.3-astra"
      assert_includes response.body, "claude-opus-5.5"
      assert_includes response.body, item.execution_turns.first.provider_cache_key
      missing = run.executions.where(status: "completed").where.missing(:judgments).first
      get admin_konibench_execution_path(missing)
      assert_includes response.body, "Note manquante · Astra"
      assert_select ".kb-scores", count: 0
      get admin_konibench_execution_path(run.executions.find_by!(status: "truncated"))
      assert_includes response.body, "Exécution interrompue"
      assert_select ".kb-scores", count: 0
    end
  end
end
