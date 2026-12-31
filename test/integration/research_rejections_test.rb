require "test_helper"

class ResearchRejectionsTest < ActionDispatch::IntegrationTest
  test "the list explains rejections and keeps the original reason on the detail page" do
    user = User.create!(name: "Recherche", email: "lab-rejections@example.test", role: "admin", password: "research-test-pass")
    post login_path, params: { email: user.email, password: "research-test-pass" }
    hypothesis = ResearchHypothesis.create!(code: "H987", title: "Essai", hypothesis: "Guidage", baseline: "V0", success_criteria: "Un gain")
    run = hypothesis.runs.create!(code: "R987", kind: "distillation", status: "completed", title: "Dialogues",
      manifest_path: "hypotheses/H987/runs/R987/manifest.json", manifest_sha256: "a" * 64)
    reasons = ["mistral_failed_after_regens", "voice_rejected_by_astra(score=0.0,guards=['G2_pass'])",
      "voice_rejected_by_astra(score=0.0,guards=['G3_pass'])", "other_reason", nil]
    records = reasons.map.with_index do |reason, i|
      run.conversations.create!(code: "C#{i}", exercise_code: "TEST", grade: "CE2", subject: "lecture",
        mode: "app", exercise_revision: "b" * 64, content_sha256: "c" * 64, turn_count: 1, status: "rejected", rejection_reason: reason)
    end

    get admin_research_conversations_path, params: { status: "rejected" }
    assert_response :success
    assert_select "td:last-child small", count: 5
    ["Échec après plusieurs essais", "Exactitude du contenu", "Ton ou consignes inadaptés", "Autre motif", "Motif non renseigné"].each do |label|
      assert_includes response.body, label
    end
    assert_no_match(/voice_rejected_by_astra|other_reason|mistral_failed_after_regens/, response.body)
    get admin_research_conversation_path(records[1])
    assert_select "details pre", text: /voice_rejected_by_astra.*G2_pass/
  end
end
