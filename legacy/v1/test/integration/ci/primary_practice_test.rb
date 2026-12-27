# frozen_string_literal: true

require "test_helper"

class Ci::PrimaryPracticeTest < ActionDispatch::IntegrationTest
  setup do
    @email = "pratique@example.invalid"
    @unit = "CP2-M01"
  end

  test "authentication, grade and family scope are enforced for reads and answers" do
    get "/app/enfants/1/programme/CP2-M01/pratique", as: :json
    assert_response :unauthorized
    register("CP2")
    ["CE1-M01", "CP2-M99", "CI-M01", "CP2-MATH-01-ASMT-A-01"].each do |unit|
      get path(unit), as: :json
      assert_response :not_found
      post path(unit), params: { command: "skip" }, as: :json
      assert_response :not_found
    end
    other = Ci::Family.create!(email: "famille2@example.invalid", password: "exclusivement-test", consented_at: Time.current)
    id = other.children.create!(nickname: "Deux").id
    get path(@unit, id), as: :json
    assert_response :not_found
    post path(@unit, id), params: { command: "skip" }, as: :json
    assert_response :not_found
    assert_nil @child.reload.progress["practice"]
  end

  test "practice uses the real versioned file and never decides grade access" do
    register("CP2")
    state = current
    assert_equal "meka.exercise/2", state["schema"]
    assert_equal "number", state.dig("interaction", "fields", 0, "kind")
    assert_match(/-PRAC-/, state["code"])
    assert_match(/\A[0-9a-f]{64}\z/, state["revision"])
    assert_equal Meka::Catalogue.nodes[@unit]["effectifs"]["PRAC"], state["total"]
    assert_no_key state
    assert_match(/no-store/, response.headers["Cache-Control"])
    previous = @child.reload.progress["primary"]
    invalid(state, "answer", { text: "13", correct: true })
    invalid(state, "answer", { text: "1/0" })
    invalid(state, "answer", { text: "0 unité inconnue" })
    invalid(state, "answer", { text: "12", step: 0 })
    invalid(state, "answer", { choice: 1 })
    invalid(state, "answer", ["13"])
    invalid(state, "reveal")
    invalid(state, "advance")
    invalid(state, "other")
    assert_equal state, current
    number = state.fetch("scene").scan(/\d+/).sum(&:to_i)
    complete = submit(state, "answer", text: number.to_s)
    assert_equal "correct", complete["status"]
    assert_equal "complete", complete["phase"]
    assert_equal complete, current
    invalid(complete, "skip")
    invalid(complete, "answer", { text: "3" })
    post path, params: { turn: state["turn"], command: "skip" }, as: :json
    assert_response :conflict
    assert_equal complete, current
    following = submit(complete, "advance")
    refute_equal state["code"], following["code"]
    assert_equal previous, @child.reload.progress["primary"]
    assert_no_key following
  end

  test "four real mistakes reveal worked steps and a reload never permits a fifth answer" do
    register("CP2")
    state = current
    first = state["code"]
    4.times do |i|
      state = submit(state, "answer", text: "998877")
      assert_equal i + 1, state["errors"]
      assert_equal state, current
      next if i == 3
      assert_equal "incorrect", state["status"]
      assert_no_key state
    end
    assert_equal "demonstrated", state["status"]
    assert state["steps"].size >= 2
    assert state["solution"].present?
    invalid(state, "answer", { text: "42" })
    following = submit(state, "advance")
    refute_equal first, following["code"]
    assert_equal 0, following["errors"]
    assert_no_key following
  end

  test "calendar practice never rewards a quotient for a date, including after reload" do
    register("CE2")
    @unit = "CE2-M22"
    state = card("CE2-MATH-22-PRAC-07")
    assert_equal "date", state.dig("interaction", "fields", 0, "kind")
    assert_equal "date_calendaire", state.dig("interaction", "fields", 0, "type")
    assert_no_key state
    ["7", "28/04", "14/3"].each_with_index do |wrong, i|
      state = submit(state, "answer", text: wrong)
      assert_equal "incorrect", state["status"]
      assert_equal i + 1, state["errors"]
      assert_no_key state
    end
    assert_equal state, current
    ["31/02", "00/13", "31 / 04"].each { |date| invalid(state, "answer", text: date) }
    assert_equal state, current
    done = submit(state, "answer", text: "14 / 02")
    assert_equal "correct", done["status"]
    assert_equal 3, done["errors"]
    assert_equal done, current
  end

  test "native V2 calendar accepts spaced dates and keeps impossible dates out of the error count" do
    register("CM2")
    @unit = Meka::Examples::UNIT
    state = card("MEKA-V2-05")
    ["31/02", "31 / 02 / 2024", "29/02/2023", "0 3/03/2024"].each do |date|
      invalid(state, "answer", fields: { date: date })
    end
    assert_equal state, current
    done = submit(state, "answer", fields: { date: "03 / 03 / 2024" })
    assert_equal "correct", done["status"]
    assert_equal 0, done["errors"]
    assert_equal done, current
  end

  test "a recognised wrong unit counts once and internal notes do not reach the child" do
    register("CM2")
    state = current
    state = submit(state, "answer", text: "12 m")
    assert_equal "incorrect", state["status"]
    assert_equal 1, state["errors"]
    invalid(state, "answer", { text: "12 m selon moi" })
    assert_equal state, current
    @unit = "CM2-M31"
    state = current
    4.times { state = submit(state, "answer", text: "9999/1") }
    assert_equal "demonstrated", state["status"]
    assert state["steps"].all? { |s| s.match?(/[[:alnum:]]/) }
    refute_match(/Vérifier la cohérence|Accepter toute/i, state.to_json)
    assert_equal state, current
    invalid(state, "answer", { text: "9999/1" })
  end

  test "unspecified reading target lets the pupil point without a false error" do
    register("CP2")
    @unit = "CP2-L01"
    state = card("CP2-READ-01-PRAC-06")
    assert_equal "word", state.dig("interaction", "fields", 0, "selection")
    assert state.dig("interaction", "fields", 0, "manual")
    assert_no_key state
    invalid(state, "answer", { start: 0, end: 12 })
    result = submit(state, "answer", start: 5, end: 12)
    assert_equal "review", result["status"]
    assert_equal 0, result["errors"]
    assert_equal result, current
  end

  test "damaged saved stages cannot crash, reveal a solution or affect another unit" do
    register("CP2")
    submit(current, "answer", text: "99999")
    saved = @child.reload.progress.dig("practice", @unit)
    @unit = "CP2-PC08"
    second = submit(current, "reveal", text: "Je pense que oui.")
    completed = submit(second, "answer", text: "Je compare.")
    assert_equal "complete", completed["phase"]
    [-1, 2, "1", nil].each do |bad|
      progress = @child.reload.progress.deep_dup
      progress["practice"][@unit]["stage"] = bad
      @child.update!(progress: progress)
      state = current
      assert_equal "observe", state["phase"]
      assert_equal 0, state["errors"]
      assert_nil state["initial_text"]
      assert_no_key state
    end
    submit(current, "reveal", text: "Je recommence.")
    assert_equal saved, @child.reload.progress.dig("practice", "CP2-M01")
  end

  test "the second observation requires a real prediction first and is never preloaded" do
    register("CE1")
    @unit = "CP2-PC08"
    state = current
    assert_equal "observe", state["phase"]
    assert_equal({ "kind" => "observe" }, state["interaction"])
    assert_no_key state
    invalid(state, "answer", { text: "Non" })
    invalid(state, "reveal")
    invalid(state, "reveal", { text: "  " })
    invalid(state, "reveal", { text: "OK", expected: true })
    revealed = submit(state, "reveal", text: "Ma prévision")
    refute_equal state["scene"], revealed["scene"]
    assert_equal "Ma prévision", revealed["initial_text"]
    assert_equal revealed, current
    assert_equal "answer", revealed["phase"]
    invalid(revealed, "reveal")
    final = submit(revealed, "answer", text: "Je ne sais pas encore.")
    assert_equal "review", final["status"]
    assert_equal 0, final["errors"]
    assert_equal final, current
  end

  test "masked recall never resends the passage until the answer is committed" do
    register("CP2")
    @unit = "CP2-L10"
    state = current
    state = submit(state, "skip") until state["mask"] || state["index"] == state["total"]
    assert state["mask"]
    assert state["scene"].present?
    hidden = submit(state, "reveal")
    assert_empty hidden["scene"]
    refute_includes current.to_json, state["scene"]
    assert_no_key hidden
    compared = submit(hidden, "answer", text: "Mon idée")
    assert_equal state["scene"], compared["passage"]
    assert_equal "review", compared["status"]
  end

  test "mixed reading needs both a choice and a reason, with no fabricated success" do
    register("CE1")
    @unit = "CE1-L06"
    state = current
    until (state.dig("interaction", "fields", 0, "kind") == "choice" && state.dig("interaction", "fields", 0, "explain")) || state["index"] == state["total"]
      state = submit(state, "skip")
    end
    assert_equal "choice", state.dig("interaction", "fields", 0, "kind")
    invalid(state, "answer", { choice: 0 })
    invalid(state, "answer", { choice: -1, text: "Une raison." })
    assert_equal "review", submit(state, "answer", choice: 0, text: "Une raison.")["status"]
    assert_empty Ci::PrimaryProgramme.new(@child.reload).passed
  end

  test "displayed choice indices survive retry, audio and reload without duplicating the list" do
    register("CP2")
    @unit = "CP2-L01"
    state = current
    choices = state.dig("interaction", "fields", 0, "options")
    assert_equal %w[au on ou], choices.sort
    assert_equal "la p◻le", state["scene"]
    assert submit(state, "listen")["audio"].present?
    assert_equal state, current
    [-1, 3, "0", 0.0, nil].each { |index| invalid(state, "answer", { choice: index }) }
    retry_state = submit(state, "answer", choice: choices.index("on"))
    assert_equal "incorrect", retry_state["status"]
    assert_equal choices, retry_state.dig("interaction", "fields", 0, "options")
    assert_equal retry_state, current
    done = submit(retry_state, "answer", choice: choices.index("ou"))
    assert_equal "correct", done["status"]
    assert_equal "ou", done.dig("interaction", "fields", 0, "options", done.dig("submitted", "choice"))
    assert_equal done, current
  end

  test "a checkable choice gets feedback without grading the child's explanation" do
    register("CM2")
    @unit = "CM2-M09"
    state = card("CM2-MATH-09-PRAC-02")
    wrong = state.dig("interaction", "fields", 0, "options").index("non")
    result = submit(state, "answer", choice: wrong, text: "Mon estimation.")
    assert_equal "review", result["status"]
    assert_match(/Revois ton choix/, result["feedback"])
    assert_equal 0, result["errors"]
    assert_equal result, current
  end

  test "a changed revision clears old solutions and cursors belong to one child" do
    register("CP2")
    state = current
    another = @child.family.children.create!(nickname: "Autre", progress: @child.progress)
    post path(@unit, another.id), params: { command: "skip", turn: state["turn"] }, as: :json
    assert_response :conflict
    changed = @child.reload.progress.merge("practice" => { @unit => {
      "revision" => "old", "status" => "correct", "submitted" => { "text" => "private" }, "stage" => 15 } })
    @child.update!(progress: changed)
    assert_equal state, current
  end

  test "the native CI path has the shared identity and only the browser renderer" do
    register("CI")
    get "/app/enfants/#{@child.id}/maths", as: :json
    assert_response :success
    item = response.parsed_body
    assert_equal "meka.exercise/2", item.dig("exercise", "schema")
    assert_equal item.dig("item", "code"), item.dig("exercise", "code")
    assert_no_key item.fetch("exercise")
    assert_not item.fetch("item").key?("answer")
  end

  test "the browser requests dictation separately and listening does not move the cursor" do
    register("CP2")
    invalid(current, "listen")
    @unit = "CP2-L01"
    state = current
    assert_equal true, state.fetch("audio")
    text = submit(state, "listen").fetch("audio")
    assert text.present?
    refute_includes state.to_json, text
    assert_equal state, current
    submit(state, "skip")
    post path, params: { command: "listen", turn: state["turn"] }, as: :json
    assert_response :conflict
  end

  test "originals use the same session guards, accessible grade and no assessment route" do
    @unit = Meka::Examples::UNIT
    register("CM1")
    get path, as: :json
    assert_response :not_found
    post path, params: {command: "skip",turn: "bogus"}, as: :json
    assert_response :not_found
    @child.update!(progress: {"primary"=>{"unlocked"=>"CM2"}})
    other = Ci::Family.create!(email: "other-v2@example.invalid", password: "exclusivement-test", consented_at: Time.current)
    second = other.children.create!(nickname: "Yao",progress: @child.progress)
    get path(@unit,second.id), as: :json
    assert_response :not_found
    get path.delete_suffix("/pratique"), as: :json
    assert_response :not_found
    post path.delete_suffix("/pratique"), params: {answer:"ok"}, as: :json
    assert_response :not_found
    state = current
    assert_equal "fields",state.dig("interaction","kind")
    assert_no_key state
    invalid(state,"answer",{fields: {remaining:"5,75", correction: "oui"}})
    invalid(state,"answer",{fields: {remaining: {value: "5.75",unit:"m"}}})
    invalid(state,"answer",{fields: {remaining:""}})
    assert_equal state,current
    assert_nil @child.reload.progress["practice"]
  end

  test "V2 multistep practice rejects stale requests and a fifth attempt without certifying anything" do
    @unit = Meka::Examples::UNIT
    register("CM2")
    before = @child.progress.except("practice")
    state = card("MEKA-V2-04")
    invalid(state,"answer",{fields:{calculation:"325 × 7"}})
    invalid(state,"answer",{fields:{calculation:"325 ×",cost:"2275"}})
    assert_equal state,current
    old_turn = state["turn"]
    4.times do |step|
      state = submit(state,"answer",fields:{calculation:"325 + 7",cost:"2275"})
      assert_equal step+1, state["errors"]
      assert_equal state,current
      assert_no_key state if step < 3
    end
    assert_equal "demonstrated",state["status"]
    assert_not_empty state["steps"]
    invalid(state,"answer",{fields:{calculation:"325 × 7",cost:"2275"}})
    post path, params: {turn:old_turn,command:"advance"},as: :json
    assert_response :conflict
    assert_equal state,current
    assert_equal "MEKA-V2-05",submit(state,"advance")["code"]
    assert_equal before,@child.reload.progress.except("practice")
  end

  test "V2 incomplete orders, taken squares, incomplete passages and forged keys are not attempts" do
    @unit = Meka::Examples::UNIT
    register("CM2")
    state = card("MEKA-V2-06")
    [[1],[0,1,2,2],[0,1,2,9]].each { |p| invalid(state,"answer",{fields:{ranking:p}}) }
    assert_equal state,current
    state = card("MEKA-V2-08")
    [[1,0],[9,1],[-1,1],[2.0,1]].each { |p| invalid(state,"answer",{fields:{face:p}}) }
    assert_equal state,current
    state = card("MEKA-V2-10")
    choices = state.dig("interaction","fields",0,"options")
    invalid(state,"answer",{fields:{actions:[choices[2]]}})
    invalid(state,"answer",{fields:{actions:choices.first(3)}})
    assert_equal state,current
    completed = submit(state,"answer",fields:{actions:choices.values_at(2,0)})
    assert_equal "correct",completed["status"]
    assert_equal completed,current
    submit(completed,"advance")
    state = card("MEKA-V2-12")
    assert_equal "review",submit(state,"answer",fields:{cause:"Un seau renversé",evidence:"Le seau est encore là."})["status"]
  end

  test "a corrupted completion cannot expose an answer even with a matching revision" do
    register("CP2")
    state = current
    bad = {"code"=>state["code"],"revision"=>state["revision"],"index"=>0,"status"=>"correct","submitted"=>{}}
    @child.update!(progress: @child.progress.merge("practice"=>{@unit=>bad}))
    assert_equal state,current
    assert_no_key current
  end

  private

  def register(grade)
    post ci_familles_path, params: { email: @email, password: "exclusivement-test", consent: "1" }
    post ci_enfants_path, params: { nickname: "Awa", avatar: 1, grade: grade }
    @child = Ci::Family.find_by!(email: @email).children.sole
  end

  def path(unit = @unit, id = @child.id)
    "/app/enfants/#{id}/programme/#{unit}/pratique"
  end

  def current
    get path, as: :json
    assert_response :success
    response.parsed_body
  end

  def card(code)
    state = current
    state = submit(state, "skip") until state["code"] == code || state["index"] == state["total"]
    assert_equal code, state["code"]
    state
  end

  def submit(state, command, answer = nil)
    post path, params: { command: command, turn: state["turn"], answer: answer }, as: :json
    assert_response :success
    response.parsed_body
  end

  def invalid(state, command, answer = nil)
    post path, params: { command: command, turn: state["turn"], answer: answer }, as: :json
    assert_response :unprocessable_entity
  end

  def assert_no_key(state)
    assert_empty state.keys & %w[solution submitted correction source answer steps explanation hints renderer pedagogy]
  end
end
