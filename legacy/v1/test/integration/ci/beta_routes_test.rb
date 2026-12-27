# frozen_string_literal: true

require "test_helper"
require "active_support/testing/constant_stubbing"

class Ci::BetaRoutesTest < ActionDispatch::IntegrationTest
  include ActiveSupport::Testing::ConstantStubbing

  PASSWORD = "seulement-en-test"
  EMAIL = "parent-01@example.invalid"
  RESPONSE = Data.define(:body, :code)

  setup do
    raise "Tests CI réservés à la base de test" unless Rails.env.test?
  end

  test "anonymous routes only expose sign in and registration" do
    get ci_root_path
    assert_response :success
    assert_select "form[action=?]", ci_connexion_path
    get ci_inscription_path
    assert_response :success
    assert_select "form[action=?]", ci_familles_path
    [ci_parent_path, ci_journal_path, ci_child_path(42)].each do |path|
      get path
      assert_redirected_to ci_root_path
    end
    get "/app/enfants/42/lecture", as: :json
    assert_response :unauthorized
    get admin_ci_journal_path
    assert_redirected_to login_path
    assert_no_difference "Ci::Child.count" do
      post ci_enfants_path, params: { nickname: "Profil", avatar: 1 }
      assert_redirected_to ci_root_path
    end
  end

  test "registration requires consent and a valid password and permits several independent children" do
    assert_no_difference "Ci::Family.count" do
      [{ consent: "0" }, { password: "abc" }, { email: "sans-adresse" }].each do |changes|
        post ci_familles_path, params: credentials.merge(changes)
        assert_response :unprocessable_entity
        refute_includes response.body, PASSWORD
      end
    end
    register
    assert_no_difference "Ci::Family.count" do
      post ci_familles_path, params: credentials.merge(email: EMAIL.upcase)
      assert_response :unprocessable_entity
    end
    assert_difference "@family.children.count", 3 do
      %w[Zara Kofi Awa].each_with_index do |name, index|
        post ci_enfants_path, params: { nickname: name, avatar: index, family_id: -1, progress: { maths: true } }
        assert_redirected_to ci_root_path
      end
    end
    assert @family.children.all? { |child| child.progress.empty? }
    assert_no_difference "Ci::Child.count" do
      [["  ZARA  ", 0], ["", 1], ["T" * 25, 2], ["Yao", -1], ["Léo", 6]].each do |name, avatar|
        post ci_enfants_path, params: { nickname: name, avatar: avatar }
        assert_redirected_to ci_root_path
      end
    end
    get ci_parent_path
    assert_response :success
    @family.children.each { |child| assert_select "a[href=?]", ci_journal_path(child_id: child.id) }
    post ci_deconnexion_path
    assert_redirected_to ci_root_path
    get ci_journal_path
    assert_redirected_to ci_root_path
    post ci_connexion_path, params: credentials.merge(password: "incorrect")
    get ci_parent_path
    assert_redirected_to ci_root_path
    post ci_connexion_path, params: credentials.merge(email: " #{EMAIL.upcase} ")
    assert_redirected_to ci_root_path
    get ci_parent_path
    assert_select "a[href=?]", ci_journal_path
  end

  test "the primary programme exposes only lesson notes to the child's family" do
    get "/app/enfants/42/programme", as: :json
    assert_response :unauthorized
    register
    post ci_enfants_path, params: { nickname: "Zara", avatar: 1, grade: "CM2" }
    child = @family.children.last
    get "/app/enfants/#{child.id}/programme", as: :json
    assert_response :success
    grades = response.parsed_body.fetch("grades")
    assert_equal %w[CI CP CE1 CE2 CM1 CM2], grades.pluck("label")
    assert_equal ["5 à 6 ans", "6 à 8 ans", "7 à 9 ans", "8 à 10 ans", "9 à 11 ans", "10 à 12 ans"], grades.pluck("ages")
    assert_equal [22, 27, 29, 31, 35, 40], grades.map { |grade| grade.dig("subjects", "maths").size }
    grades.each do |grade|
      assert_equal %w[lecture maths pensee], grade.fetch("subjects").keys.sort
      %w[lecture pensee].each { |key| assert_equal 12, grade.dig("subjects", key).size }
    end
    lessons = grades.flat_map { |grade| grade.fetch("subjects").values.flatten }
    assert_equal 328, lessons.pluck("id").uniq.size
    assert_equal [], lessons.pluck("prerequis").flatten - lessons.pluck("id")
    assert_equal [%w[id institutionnalisation methode prerequis title]], lessons.map { |unit| unit.keys.sort }.uniq
    Ci::Catalog::SUBJECTS.each_key do |key|
      assert_equal Ci::Catalog.units(key).map { |unit| "CI-#{unit[:code]}" }, grades.first.dig("subjects", key).pluck("id")
    end
    assert_empty Ci::PrimaryProgramme.new(child.reload).passed
    assert_equal lessons.pluck("id").reject { |id| id.start_with?("CI-") }.sort, Ci::PrimaryProgramme.checks.keys.sort
  end

  test "only the parent sets a starting grade and future lessons stay on the server" do
    register
    get ci_root_path
    assert_select "select[name=grade] option:not([value=''])", count: 6
    assert_no_difference "@family.children.count" do
      post ci_enfants_path, params: { nickname: "Awa", avatar: 2, grade: "college" }
    end
    post ci_enfants_path, params: { nickname: "Awa", avatar: 2, grade: "CP2" }
    child = @family.children.last
    assert_equal "CP2", Ci::PrimaryProgramme.new(child).highest
    patch ci_grade_path(child), params: { grade: "CE1" }
    assert_equal "CP2", Ci::PrimaryProgramme.new(child.reload).highest
    child = @family.children.create!(nickname: "Idris")
    get ci_parent_path
    assert_select "select#grade_#{child.id} option", count: 6
    patch ci_grade_path(child), params: { grade: "CE1" }
    assert_equal "CE1", Ci::PrimaryProgramme.new(child.reload).highest
    get ci_parent_path
    assert_select "select#grade_#{child.id}", count: 0
    get ci_child_path(child)
    patch ci_grade_path(child), params: { grade: "CM2" }
    assert_redirected_to ci_parent_path
    get "#{ci_child_path(child)}/programme", as: :json
    grades = response.parsed_body["grades"]
    assert_equal %w[CI CP2 CE1], grades.select { |year| year["subjects"] }.pluck("key")
    assert_equal ["CE1"], grades.select { |year| year["current"] }.pluck("key")
    assert grades.last["locked"]
    url = "#{ci_child_path(child)}/programme"
    get "#{url}/CP2-M01", as: :json
    assert_response :success
    assert_equal %w[choices question], response.parsed_body.keys.sort
    get "#{url}/CE2-M01", as: :json
    assert_response :not_found
    post "#{url}/CE2-M01", params: { answer: "1" }, as: :json
    assert_response :not_found
    post "#{url}/CE1-M01", params: { answer: "100" }, as: :json
    assert_equal false, response.parsed_body["correct"]
    assert_empty Ci::PrimaryProgramme.new(child.reload).passed
    2.times do
      post "#{url}/CE1-M01", params: { answer: "1 000" }, as: :json
      assert_equal true, response.parsed_body["correct"]
    end
    assert_equal ["CE1-M01"], Ci::PrimaryProgramme.new(child.reload).passed
  end

  test "a lesson locks the parent area and the next unlock expires after thirty minutes" do
    register
    child = @family.children.create!(nickname: "Zara")
    get ci_child_path(child)
    assert_response :success
    assert_select "#lesson[data-base=?]", ci_child_path(child)
    assert_select "template#icon-maths svg.study.geometry", count: 1
    assert_select "template#icon-lecture svg.study.reading", count: 1
    assert_select "template#icon-pensee svg.study.reasoning", count: 1
    assert_select "#lesson + #coach img#seed[src=?]", "/ci/portraits/graine-calm.png", count: 1
    assert_select "#coach-copy[aria-live=polite]", count: 1
    assert_parent_locked
    assert_no_difference "Ci::Child.count" do
      post ci_enfants_path, params: { nickname: "Autre", avatar: 2 }
      assert_redirected_to ci_parent_path
    end
    post ci_parent_path, params: { password: "incorrect" }
    assert_parent_locked
    post ci_parent_path, params: { password: PASSWORD }
    get ci_journal_path
    assert_response :success
    assert_equal "same-origin", response.headers["Referrer-Policy"]
    assert_includes response.headers["Cache-Control"], "no-store"
    travel 31.minutes do
      assert_parent_locked
    end
  end

  test "a link to an exercise survives parental unlock and can only return to the family journal" do
    register
    child = @family.children.create!(nickname: "Lino")
    get ci_child_path(child)
    filters = { campaign: "replay", child_id: child.id.to_s, item_code: "M15.1-PRAC-1" }
    get ci_journal_path, params: filters.merge(return_to: "//example.org")
    assert_redirected_to ci_parent_path
    post ci_parent_path, params: { password: PASSWORD }
    assert_redirected_to ci_journal_path(filters)
    follow_redirect!
    assert_response :success
    assert_select "input[name=item_code][value=?]", filters[:item_code]
  end

  test "logout from the journal works with an authentic same-origin form" do
    register
    prior = Ci::BaseController.allow_forgery_protection
    Ci::BaseController.allow_forgery_protection = true
    get ci_journal_path
    assert_response :success
    assert_equal "same-origin", response.headers["Referrer-Policy"]
    token = css_select("form[action='#{ci_deconnexion_path}'] input[name=authenticity_token]").first["value"]
    assert token.present?
    post ci_deconnexion_path, params: { authenticity_token: token }, headers: { "Origin" => request.base_url }
    assert_redirected_to ci_root_path
    get ci_journal_path
    assert_redirected_to ci_root_path
  ensure
    Ci::BaseController.allow_forgery_protection = prior
  end

  test "a different family cannot read, answer or review a child even with the right turn" do
    child = other_family_child
    turn = Ci::Path.new(child, "lecture").current[:turn]
    register
    get ci_child_path(child)
    assert_response :not_found
    ["parcours", "programme", "lecture", "maths", "pensee"].each do |suffix|
      get "#{ci_child_path(child)}/#{suffix}", as: :json
      assert_response :not_found
    end
    assert_no_difference ["Ci::Attempt.count", "Ci::Exchange.count"] do
      submit(child, turn: turn, answer: "x")
      assert_response :not_found
      post "#{ci_child_path(child)}/lecture/reviser", params: { unit: "L01" }, as: :json
      assert_response :not_found
    end
    assert_empty child.reload.progress
  end

  test "the three subjects begin at the first unit and expose no correction in advance" do
    register
    child = @family.children.create!(nickname: "Awa")
    get "#{ci_child_path(child)}/parcours", as: :json
    assert_response :success
    summary = response.parsed_body
    assert_equal %w[lecture maths pensee], summary["subjects"].pluck("key").sort
    assert_includes Ci::Catalog::SUBJECTS.keys, summary["recommended"]
    summary["subjects"].each do |subject|
      refute subject["levels"].first["locked"]
      assert subject["levels"].drop(1).all? { |level| level["locked"] }
      path = "#{ci_child_path(child)}/#{subject.fetch('key')}"
      get path, as: :json
      assert_response :success
      data = response.parsed_body
      assert_equal "PRAC", data["role"]
      assert_equal subject["levels"].first["code"], data["unit"]
      assert_empty data.fetch("item").keys & %w[answer expected source hint principle solution]
      post "#{path}/reviser", params: { unit: subject["levels"].last["code"] }, as: :json
      assert_response :conflict
    end
    get "#{ci_child_path(child)}/autre", as: :json
    assert_response :not_found
    assert_empty child.reload.progress
  end

  test "invalid answers, untrusted fields and duplicated turns cannot advance or alter a sibling" do
    register
    child = @family.children.create!(nickname: "Awa")
    sibling = @family.children.create!(nickname: "Kofi")
    task = Ci::Path.new(child, "lecture").current
    valid = { turn: task[:turn], answer: task.dig(:item, :answer) }
    assert_no_difference ["Ci::Attempt.count", "Ci::Exchange.count"] do
      submit(sibling, **valid)
      assert_response :conflict
      [{ answer: "<script>" }, { answer: [valid[:answer]] }, { gestures: [] }, { gestures: { a: "x" * 8193 } }].each do |changes|
        submit(child, **valid.merge(changes))
        assert_response :unprocessable_entity
      end
    end
    assert_empty child.reload.progress
    assert_empty sibling.reload.progress
    assert_difference ["Ci::Attempt.count", "Ci::Exchange.count"], 1 do
      submit(child, **valid, correct: false, unit: "PC12", child_id: sibling.id, kind: "ASMT", expected: "x")
      assert_response :success
      assert_equal true, response.parsed_body["correct"]
      assert_equal "IND", response.parsed_body.dig("next", "role")
      assert_empty response.parsed_body.keys & %w[answer expected request_body response_body]
      submit(child, **valid)
      assert_response :conflict
    end
    record = child.attempts.sole
    assert_equal "PRAC", record.kind
    assert_equal task[:unit][:code], record.unit
    assert_equal valid[:answer], record.expected
    assert_empty sibling.reload.progress
  end

  test "only instructional data leave the server and the parent sees the raw reply and retained feedback separately" do
    register
    child = @family.children.create!(nickname: "ProfilConfidentiel")
    task = Ci::Path.new(child, "lecture").current
    malicious = "</pre><script>alert(9)</script>"
    raw = JSON.generate(message: { content: malicious }, done_reason: "stop")
    gestures = { "gestes" => [{ "action" => "toucher", "value" => malicious }] }
    submit(child, reply: raw, turn: task[:turn], help: true, gestures: gestures)
    assert_response :success
    attempt = child.attempts.sole
    assert_empty attempt.exchanges
    voice = Class.new(Ci::Speech) do
      define_method(:transmit) { |_request| RESPONSE.new(raw, "200") }
    end
    stub_const(Ci, :Speech, voice) do
      post "#{ci_child_path(child)}/lecture/atelier", params: {
        attempt_id: attempt.id, tool: "frise_recit", event: "affiche", position: 0
      }, as: :json
      assert_response :success
    end
    call = attempt.reload.exchanges.sole
    assert_equal gestures, attempt.gestures
    assert_equal raw, call.response_body
    assert_equal "rejected", call.status
    assert_equal "fallback", attempt.guidance
    assert_not_nil call.rejection
    refute_includes response.body, malicious
    payload = JSON.parse(call.request_body)
    assert_equal "meka-primary2-3:latest", payload.fetch("model")
    [child.nickname, EMAIL, PASSWORD, malicious, "family_id", "child_id"].each do |secret|
      refute_includes call.request_body, secret
    end
    get ci_journal_path
    assert_response :success
    assert_select ".cj-call pre", count: 2
    assert_equal [call.request_body, raw], css_select(".cj-call pre").map(&:text)
    assert_select ".cj-warning", /#{Regexp.escape(call.rejection)}/
    assert_select ".cj-quote", text: attempt.feedback
    assert_select ".cj-quote", text: malicious
    refute_includes response.body, malicious
    refute_includes response.body, EMAIL
  end

  test "ordinary lesson presentation adds only the seed state and previous number to a retry" do
    register
    child = @family.children.create!(nickname: "Profil", progress: { maths: { active: { unit: "M20", index: 1, role: "FREE" } } })
    url = "#{ci_child_path(child)}/maths"
    turn = Ci::Path.new(child, "maths").current[:turn]
    post "#{url}/reponse", params: { turn: turn, answer: "74" }, as: :json
    assert_response :success
    data = response.parsed_body.fetch("next")
    assert_equal ["retry", "74"], data.values_at("retry_state", "previous_number")
    attempt = child.attempts.sole
    attempt.update!(intervention: attempt.intervention.merge("partial" => { "part" => "order" }))
    get url, as: :json
    body = response.parsed_body
    assert_equal "partial", body["retry_state"]
    assert_equal Ci::Path.new(child.reload, "maths").payload.as_json, body.except("retry_state", "previous_number")
    assert_empty body.keys & %w[expected intervention partial]
  end

  test "child workshops are scoped and the parent can inspect decisions and gesture receipts" do
    register
    child = @family.children.create!(nickname: "Démonstrateur")
    other = other_family_child
    sibling = @family.children.create!(nickname: "Joueuse")
    task = Ci::Path.new(child, "lecture").current
    reply = JSON.generate(message: { content: "", tool_calls: [{ function: { name: "frise_recit", arguments: {} } }] })
    submit(child, turn: task[:turn], answer: "Jo", reply: reply)
    assert_response :success
    receipt = { attempt_id: response.parsed_body["id"], tool: "frise_recit", event: "affiche", position: 0 }
    [sibling, other].each do |someone|
      post "#{ci_child_path(someone)}/lecture/atelier", params: receipt, as: :json
      assert_response :not_found
    end
    voice = Class.new(Ci::Speech) do
      define_method(:transmit) { |_raw| RESPONSE.new(JSON.generate(message: {content: "Quel prénom as-tu entendu ?"}), "200") }
      private :transmit
    end
    stub_const(Ci, :Speech, voice) do
      post "#{ci_child_path(child)}/lecture/atelier", params: receipt, as: :json
      assert_response :success
      assert_equal "meka", response.parsed_body.dig("speech", "source")
      post "#{ci_child_path(child)}/lecture/atelier", params: receipt.merge(position: 1, event: "reecouter_etape", value: 1), as: :json
      assert_response :success
      assert_equal 1, response.parsed_body.dig("speech", "position")
    end
    get ci_parent_path
    assert_response :success
    assert_select "section.memories", count: 1
    get ci_journal_path, params: { child_id: child.id, tool: "frise_recit", origin: "rails", campaign: "course", errors: "1" }
    assert_response :success
    assert_select ".cj-attempt", count: 1
    assert_includes response.body, "Choisi par l’application"
    assert_includes response.body, "reecouter_etape"
    get ci_journal_path, params: { campaign: "replay" }
    assert_select ".cj-attempt", count: 0
    get "#{ci_child_path(child)}/lecture", params: { replay: "1" }, as: :json
    assert_response :not_found
  end

  test "journal filters combine without changing family boundaries or counts" do
    register
    one = @family.children.create!(nickname: "Zara")
    two = @family.children.create!(nickname: "Sali")
    outsider = other_family_child
    first = logged(one, "maths", "M01", true)
    second = logged(one, "lecture", "L02", nil)
    third = logged(two, "pensee", "PC02", false)
    foreign = logged(outsider, "pensee", "PC12", false)
    first.exchanges.create!(model: "Double", endpoint: "test", request_body: "text", response_body: "{}", status: "accepted")
    third.exchanges.create!(model: "Double", endpoint: "test", request_body: "text", response_body: "malformed", status: "error", error: "Hors ligne")
    assert_journal [third, second, first]
    assert_equal %w[1 1 1 2], css_select(".cj-counts strong").map(&:text)
    refute_includes response.body, outsider.nickname
    assert_select "#tentative-#{foreign.id}", count: 0
    refute_includes response.body, "PC12"
    assert_journal [third], subject: "pensee", child_id: two.id, unit: "PC02", kind: "IND", result: "wrong", exchange: "error"
    assert_journal [first], exchange: "accepted", result: "correct"
    assert_journal [third, first], exchange: "yes"
    assert_journal [second], exchange: "no", result: "help"
    assert_journal [], child_id: outsider.id
    assert_equal %w[0 0 0 0], css_select(".cj-counts strong").map(&:text)
    assert_journal [], subject: "' OR 1=1 --"
    assert_journal [], unit: "<script>alert(9)</script>"
    refute_includes response.body, "<script>alert(9)</script>"
  end

  test "pilot filters separate a reminder from keeping the workshop and never include another family" do
    register
    child = @family.children.create!(nickname: "Profil")
    first = logged(child, "maths", "M15", true)
    second = logged(child, "maths", "M16", false)
    other = logged(other_family_child, "maths", "M16", false)
    memory = { source_id: first.id, exercice: "9 + 5", lien: "Dix sert de repère." }
    [first, other].each { |row| row.update!(campaign: Ci::PilotReplay::CAMPAIGN, intervention: { origin: "text", recall: memory }) }
    second.update!(campaign: Ci::PilotReplay::CAMPAIGN, intervention: { origin: "rails", carry: first.id, decision: "Indice sur place" })
    assert_journal [first], campaign: "pilot", recall: "yes"
    assert_includes response.body, "Dix sert de repère."
    assert_journal [second], campaign: "pilot", recall: "carry"
    assert_includes response.body, "Indice sur place"
    assert_journal [], campaign: "course"
  end

  test "the dialogue journal shows the two independent campaign filters and scopes comparisons" do
    register
    @family.update!(demonstration: true)
    child = @family.children.create!(nickname: "Test")
    original = logged(child, "lecture", "L01", false)
    original.update!(campaign: Ci::DialogueReplay::CAMPAIGN, observations: [{action:"affiche"}])
    other = logged(child, "lecture", "L01", false)
    other.update!(campaign: Ci::CombinedReplay::CAMPAIGN, observations: [{action:"affiche"}])
    [original, other].each do |attempt|
      attempt.exchanges.create!(model: "Test", status: "accepted", request_body: "{}", endpoint: "test",
        delivered_text: (attempt == other ? "Regarde le portrait." : nil), duration_ms: 430)
    end
    original.exchanges.create!(model: "Test", stage: "speech", position: 0, status: "accepted", request_body: "{}",
      endpoint: "test", duration_ms: 150, delivered_text: "Écoute ce prénom.")
    %w[dialogue combined].each do |mode|
      get ci_journal_path, params: { campaign: mode }
      assert_response :success
      assert_includes response.body, "1 réponse appariée"
      assert_includes response.body, "580 ms"
      assert_includes response.body, "430 ms"
      assert_includes response.body, "Écoute ce prénom."
      assert_includes response.body, "Regarde le portrait."
      assert_select "#tentative-#{mode == 'dialogue' ? original.id : other.id}", count: 1
    end
  end

  test "pagination retains filters and clamps page numbers" do
    register
    child = @family.children.create!(nickname: "Yao")
    items = Array.new(16) { logged(child, "pensee", "PC01", true) }
    logged(child, "lecture", "L01", false)
    assert_journal items.reverse.take(15), page: -1, unit: "PC01"
    next_url = css_select("a[rel=next]").first["href"]
    assert_includes next_url, "unit=PC01"
    get next_url
    assert_select ".cj-attempt", count: 1
    assert_select "#tentative-#{items.first.id}"
    assert_journal [items.first], unit: "PC01", page: 99
  end

  test "administrative history is reserved to an administrator and covers both families" do
    register
    one = logged(@family.children.create!(nickname: "Yao"), "maths", "M01", true)
    two = logged(other_family_child, "lecture", "L01", false)
    get admin_ci_journal_path
    assert_redirected_to login_path
    login_as("teacher")
    get admin_ci_journal_path
    assert_redirected_to expert_root_path
    login_as("viewer")
    get admin_ci_journal_path
    assert_response :forbidden
    login_as("admin")
    get admin_ci_journal_path
    assert_response :success
    assert_select "#tentative-#{one.id}"
    assert_select "#tentative-#{two.id}"
    get admin_ci_journal_path, params: { child_id: two.child_id, result: "wrong" }
    assert_select ".cj-attempt", count: 1
    assert_select "#tentative-#{two.id}"
    refute_includes response.body, two.child.family.email
    get ci_journal_path
    assert_redirected_to ci_root_path
  end

  private

  def credentials
    { email: EMAIL, password: PASSWORD, consent: "1" }
  end

  def register
    post ci_familles_path, params: credentials
    assert_redirected_to ci_root_path
    @family = Ci::Family.find_by!(email: EMAIL)
  end

  def other_family_child
    family = Ci::Family.create!(email: "second@example.invalid", password: PASSWORD, consented_at: Time.current)
    family.children.create!(nickname: "AutreFamille")
  end

  def assert_parent_locked
    get ci_journal_path
    assert_redirected_to ci_parent_path
    get ci_parent_path
    assert_select "input[type=password]"
    assert_select "a[href=?]", ci_journal_path, count: 0
  end

  def login_as(role)
    user = User.create!(name: "Test #{role}", email: "test-#{role}@example.invalid", role: role, password: PASSWORD)
    post login_path, params: { email: user.email, password: PASSWORD }
    assert_response :redirect
  end

  def logged(child, subject, unit, correct)
    child.attempts.create!(subject: subject, unit: unit, skill: "#{unit}.1", item_code: "#{unit}.1-IND-1",
      number: 1, turn: SecureRandom.hex(24), kind: "IND", guidance: "app", outcome: correct ? "correct" : "revisit",
      correct: correct, answer: ("X" unless correct.nil?), expected: "Y", feedback: "Message de test")
  end

  def assert_journal(expected, **filters)
    get ci_journal_path, params: filters
    assert_response :success
    assert_equal expected.map { |attempt| "tentative-#{attempt.id}" }, css_select(".cj-attempt").map { |node| node["id"] }
  end

  # Never open a socket. Keep MEKA's request construction, logging and validation.
  def submit(child, reply: JSON.generate(message: { content: "Bravo, tu as bien observé." }), **answers)
    double = Class.new(Ci::Tutor) do
      define_method(:transmit) { |_raw| RESPONSE.new(reply, "200") }
      private :transmit
    end
    stub_const(Ci, :Tutor, double) do
      post "#{ci_child_path(child)}/lecture/reponse", params: answers, as: :json
    end
  end
end
