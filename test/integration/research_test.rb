require "test_helper"

class ResearchTest < ActionDispatch::IntegrationTest
  PROTOCOL = { code: "H999", title: "Tester le guidage", hypothesis: "Une consigne plus courte aide.",
               baseline: "Tuteur témoin", success_criteria: "Un tour de moins." }.freeze

  def login(role = "admin")
    user = User.create!(name: "Recherche", email: "lab-#{role}@example.test", role: role, password: "research-test-pass")
    post login_path, params: { email: user.email, password: "research-test-pass" }
    assert_redirected_to admin_root_path
    user
  end

  def distill(hypothesis)
    hypothesis.runs.create!(code: "lab-run", title: "Essai", kind: "distillation", status: "completed",
      manifest_path: "hypotheses/H999/runs/lab-run/manifest.json", manifest_sha256: "a" * 64)
  end

  test "reviewers have neither access to the private traces nor write permissions" do
    login("reviewer")
    [admin_research_root_path, admin_research_runs_path, admin_research_conversations_path, admin_research_datasets_path].each do |path|
      get path
      assert_response :forbidden
    end
    assert_no_difference "ResearchHypothesis.count" do
      post admin_research_hypotheses_path, params: { research_hypothesis: PROTOCOL }
      assert_response :forbidden
    end
  end

  test "an admin can record a protocol, edit before the first run and conclude exactly once" do
    user = login
    get new_admin_research_hypothesis_path
    assert_response :success
    assert_select "input[name='research_hypothesis[code]']"
    post admin_research_hypotheses_path, params: { research_hypothesis: PROTOCOL.merge(budget_usd: "2,50", colab_budget: "1,5") }
    hypothesis = ResearchHypothesis.find_by!(code: "H999")
    assert_redirected_to admin_research_hypothesis_path(hypothesis)
    assert_equal user, hypothesis.created_by
    assert_equal 2_500_000, hypothesis.budget_micro_usd
    assert_equal 1.5, hypothesis.colab_budget
    get edit_admin_research_hypothesis_path(hypothesis)
    assert_select "textarea[name='research_hypothesis[success_criteria]']"
    patch admin_research_hypothesis_path(hypothesis), params: {
      research_hypothesis: { lock_version: hypothesis.lock_version, title: "Mesurer le guidage" }
    }
    assert_equal "Mesurer le guidage", hypothesis.reload.title
    assert_equal 2_500_000, hypothesis.budget_micro_usd
    distill(hypothesis)
    get edit_admin_research_hypothesis_path(hypothesis)
    assert_select "textarea[name='research_hypothesis[success_criteria]']", count: 0
    assert_select "select[name='research_hypothesis[verdict]']"
    patch admin_research_hypothesis_path(hypothesis), params: {
      research_hypothesis: { lock_version: hypothesis.reload.lock_version, verdict: "inconclusive",
        success_criteria: "Remplacement", findings: "Écart faible", decision: "Ne rien changer" }
    }
    assert_redirected_to admin_research_hypothesis_path(hypothesis)
    follow_redirect!
    assert_match "Écart faible", response.body
    assert_equal PROTOCOL[:success_criteria], hypothesis.reload.success_criteria
    assert_equal "completed", hypothesis.status
    patch admin_research_hypothesis_path(hypothesis), params: { research_hypothesis: { verdict: "supported" } }
    assert_response :forbidden
    assert_equal "inconclusive", hypothesis.reload.verdict
  end

  test "paired plans count both pupils without predicting the outcome of an exercise" do
    login
    hypothesis = ResearchHypothesis.create!(PROTOCOL.merge(code: "H998"))
    items = [2, 4].map do |threshold|
      { pilot_id: "P0#{threshold}", exercise_code: "EX-#{threshold}", mode: "chat", format: "B", split: "train",
        demonstration_threshold: threshold, dialogue_ids: { sol: "S-#{threshold}", luna: "L-#{threshold}" } }
    end
    plan = { hypothesis_code: hypothesis.code, simulators: %w[sol luna], items: items }
    archive = Research::Archive.new(Research::Registry.root)
    archive.transaction do
      archive.write("hypotheses/#{hypothesis.code}/plan.json", plan.to_json)
      Research::Registry.write_hypothesis(archive, hypothesis)
    end
    get admin_research_hypothesis_path(hypothesis)
    assert_response :success
    assert_select "#dialogue-plan summary", text: /2 exercices · 4 dialogues prévus/
    assert_select "#dialogue-plan tbody tr", count: 2
    assert_select "#dialogue-plan td", text: "2 erreurs"
    assert_select "#dialogue-plan td", text: "4 erreurs"
    assert_select "#dialogue-plan td", text: /Réussite/, count: 0
  end

  test "linked pages distinguish source conversations from the examples actually used" do
    login
    run = distill(ResearchHypothesis.create!(PROTOCOL))
    context = { enonce: "Combien ?", reponse_eleve: "Six", contexte_app: { mode_attendu: "GUIDER", verdict_deterministe: "PARTIEL" } }
    messages = [{ role: "system", content: "Instruction" }, { role: "user", content: context.to_json },
      { role: "assistant", content: "Quel est le total ? <script>test()</script>" }]
    source = run.conversations.create!(code: "C999", exercise_code: "M-TEST", exercise_revision: "b" * 64, content_sha256: "c" * 64,
      grade: "CE2", subject: "maths", mode: "app", status: "admitted", turn_count: 1, messages: messages, score_pct: 95)
    dataset = SftDataset.create!(code: "lot", name: "Petit lot", manifest_path: "datasets/lot/manifest.json", manifest_sha256: "d" * 64)
    item = dataset.items.create!(conversation: source, code: "EX999", split: "validation", item_kind: "voice", format: "B",
      messages: messages, turn_count: 1, token_count: 42, assistant_token_count: 10, content_sha256: "e" * 64, trajectory: "GUIDER")
    dataset.seal!
    [admin_research_root_path, admin_research_runs_path, admin_research_run_path(run), admin_research_datasets_path].each do |path|
      get path
      assert_response :success
    end
    get admin_research_conversations_path, params: { q: "m-test", grade: "CE2", status: "admitted" }
    assert_select "a[href=?]", admin_research_conversation_path(source)
    get admin_research_conversation_path(source)
    assert_select ".lab-stream", text: /Quel est le total/
    assert_select ".lab-stream script", count: 0
    assert_select "a[href=?]", admin_research_dataset_item_path(dataset, item)
    get admin_research_dataset_path(dataset), params: { split: "train" }
    assert_select "a[href=?]", admin_research_dataset_item_path(dataset, item), count: 0
    get admin_research_dataset_path(dataset), params: { q: "m-test", split: "validation" }
    assert_match "Guidages après une réussite partielle", response.body
    assert_select "a[href=?]", admin_research_dataset_item_path(dataset, item)
    get admin_research_dataset_item_path(dataset, item)
    assert_select ".lab-stream", text: /Quel est le total/
    assert_select "a[href=?]", admin_research_conversation_path(source)
  end

  test "chat history filters distinguish single turns, embedded history and separate messages" do
    login
    run = distill(ResearchHypothesis.create!(PROTOCOL))
    dataset = SftDataset.create!(code: "formats", name: "Formats", manifest_path: "datasets/formats/manifest.json", manifest_sha256: "d" * 64)
    messages = %w[system user assistant].map { |role| { "role" => role, "content" => "Texte" } }
    source = run.conversations.create!(code: "C1", exercise_code: "M-TEST", exercise_revision: "b" * 64, content_sha256: "c" * 64,
      grade: "CE2", subject: "maths", mode: "chat", status: "admitted", turn_count: 1, messages: messages)
    items = %w[A A B C single_turn].map.with_index do |format, i|
      rendered = messages.deep_dup
      rendered[1]["content"] = "Historique des échanges précédents : Tour 1" if i == 1
      rendered += messages.drop(1) if %w[B C].include?(format)
      dataset.items.create!(conversation: source, code: "F#{i}", split: "train", item_kind: "voice", format: format,
        messages: rendered, turn_count: rendered.size / 2, token_count: 11, assistant_token_count: 4,
        content_sha256: "e" * 64, trajectory: "non renseigné")
    end
    %w[single_turn A B C].zip([[0, 4], [1], [2], [3]]).each do |format, ids|
      get admin_research_dataset_path(dataset), params: { history_format: format, q: "M-test", split: "train" }
      assert_response :success
      assert_equal ids.map { |i| items[i].code }, css_select("td .kb-open").map(&:text)
    end
    assert_not items[1].dup.tap { |row| row.format = "single_turn" }.valid?
    assert_not items[2].dup.tap { |row| row.format = "single_turn" }.valid?
  end
end
