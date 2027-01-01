# frozen_string_literal: true

require "test_helper"
require_relative "../../support/adaptive_support_examples"

class AppSftContractTest < ActiveSupport::TestCase
  include AdaptiveSupportExamples
  INVALID = [ADAPTER::Invalid, MekaV2::Pupil::StudyFlow::Stale].freeze
  WORDS = "Relis la consigne. Quel indice peux-tu utiliser ?"

  test "voice keys and standalone commands stay out of spoken French" do
    ADAPTER::VOICE_KEYS.each do |key|
      assert_match ADAPTER::TECHNICAL, "Observe #{key}."
      assert_match ADAPTER::TECHNICAL, "Observe #{key.upcase}."
    end
    ["[APP]", "{}", "Garder !", "Garder\u00a0!", "keep", "s1.", "a2-ab12", "app_sft/2"].each do |text|
      assert_match ADAPTER::TECHNICAL, text
    end
    ["Tu peux garder ta réponse.", "Observe le tableau.", "La consigne donne un indice."].each do |text|
      refute_match ADAPTER::TECHNICAL, text
    end
  end

  test "signed revisions, public fields, immediate successes and isolated memory" do
    correct = { "P03" => %w[c1o2 12], "P06" => %w[c1o2], "P11" => %w[64], "P18" => [%w[c1o1 c1o2]],
      "P22" => %w[6 8], "P29" => %w[c1o1 c2o2 c3o2], "P35" => %w[c1o1], "P38" => %w[c1o1],
      "P44" => %w[c1o2], "P50" => %w[c1o2 c2o1], "P57" => %w[c1o3], "P60" => %w[c1o2 c2o2 c3o2] }
    assert_equal UNITS.keys, MekaV2::Pupil::AdaptiveSupport::PILOTS.keys
    cards = UNITS.keys.to_h { |id| [id, pilot_exercise(id)] }
    request = ADAPTER.request_for(cards["P06"])
    assert_blocked request
    with_pilot_release(*cards.values) do
      assert_no_difference ["Pupil::Turn.count", "Pupil::Study.count", "Pupil::Profile.count"] do
        cards.each do |id, ex|
          r = ADAPTER.request_for(ex)
          initial = ADAPTER.call(r)
          assert_equal "app_sft/2", initial.fetch("version")
          assert_equal "student", initial["state"]
          assert_blocked r.merge("classe" => r.fetch("grade"))
          assert_blocked r.merge("events" => [{ "type" => "soumission", "champs" => {} }])
          assert_blocked r.merge("events" => [submission(*correct.fetch(id)).merge("champs" => {})])
          refute_match(/correction|prive_|reference_id|exercise_code|previous_approaches|student_memory/, initial.to_json)
          assert_blocked r.merge("version" => "app_sft/1")
          assert_blocked r.merge("revision" => "1" * 64)
          assert_blocked r.merge("exercise_code" => "R-CP2-F04")
          assert_blocked r.merge("target_age" => "6–7 ans")
          assert_blocked r.merge("events" => [submission(*correct.fetch(id)).merge("verdict" => "correct")])
          assert_blocked r.merge("events" => [{ "type" => "gesture", "action" => "absent", "values" => [] }])
          r["events"] << submission(*correct.fetch(id))
          state = ADAPTER.call(r)
          assert_equal "tutor", state["state"]
          assert_equal "consolidate", state.dig("turn", "app_context", "expected_mode")
          assert_equal "correct", state.dig("turn", "app_context", "deterministic_verdict")
          assert_equal [], state.dig("turn", "turn_history")
          assert_closed state
          r["events"] << voice("Bravo, tu as trouvé !")
          assert_equal "finished", ADAPTER.call(r)["state"]
          assert_equal initial, ADAPTER.call(ADAPTER.request_for(ex))
          assert_blocked r.merge("events" => r["events"] + [submission(*correct.fetch(id))])
        end
        memory = { "current_unit" => { "recent_progress" => "A déjà trouvé un indice." } }
        assert_blocked request.merge("student_memory" => memory)
        remembered = request.merge("mode" => "app_memory", "student_memory" => memory)
        assert_blocked remembered.merge("student_memory" => { "current_unit" => { "autonomy_status" => "reussi_seul" } })
        assert_blocked remembered.merge("student_memory" => { "observed_methods" => [{ "effect" => "efficace" }] })
        assert_equal ADAPTER.call(request), ADAPTER.call(remembered)
        assert_equal memory, ADAPTER.call(remembered.merge("events" => [submission("c1o3")])).dig("turn", "student_memory")
        assert_blocked remembered.merge("student_memory" => { "prenom" => "Nom" })
        assert_blocked remembered.merge("student_memory" => { "observed_methods" => [] })
        exclusions = POLICY.exclusions.to_a + POLICY.proposal["memory_probe"].keys
        assert_equal 73, exclusions.uniq.size
        exclusions.each do |code|
          assert_blocked remembered.merge("student_memory" => { "current_unit" => { "recent_progress" => code } })
          assert_blocked remembered.merge("student_memory" => { "previous_observations" => [{ "concept" => "Revoir #{code.downcase}." }] })
        end
        assert_blocked remembered.merge("student_memory" => { "current_unit" => { "recent_progress" => "Revoir r-Cp2-f04." } })
        path = { "student_grade" => "CM1", "activity_grade" => "CI", "activity_type" => "prerequisite_review" }
        moved = remembered.merge("grade" => "CM1", "target_age" => "10-11 ans", "events" => [submission("c1o3")])
        assert_blocked moved
        moved["student_memory"] = memory.merge("learning_path" => path)
        assert_equal "CM1", ADAPTER.call(moved).dig("turn", "grade")
      end
    end
  end

  test "P06 the two aids respect visible letters, choice identity, and a consumed decision" do
    ex = pilot_exercise("P06")
    with_pilot_release(ex) do
      r = ADAPTER.request_for(ex)
      r["events"] << submission("c1o4")
      decision = ADAPTER.call(r)
      assert_equal decision, ADAPTER.call(r.deep_dup)
      assert_equal %w[keep s1 s2], decision["options"].pluck("ref")
      assert_equal "li", decision.dig("turn", "student_answer")
      assert_empty decision.dig("turn", "app_context", "previous_approaches")
      choose = choice(decision, "s2")
      [voice, choose.merge("choice" => "inventé"), choose.merge("decision_ref" => "avant")].each do |bad|
        assert_blocked r.merge("events" => r["events"] + [bad])
      end
      assert_blocked r.merge("events" => [submission("c1o3"), choose])
      r["events"] << choose
      spoken = ADAPTER.call(r)
      assert_equal "tutor", spoken["state"]
      assert_includes spoken["turn"]["problem_statement"], "□ → A"
      assert spoken.dig("turn", "app_context", "previous_support")
      refute_match(/L → A|decision_ref|"options"|decision_support/, spoken.to_json)
      [choose, submission("c1o3"), voice("current_support"), voice("s2")].each do |bad|
        assert_blocked r.merge("events" => r["events"] + [bad])
      end
      r["events"] << voice
      state = ADAPTER.call(r)
      assert_equal "student", state["state"]
      refute_includes state.to_json, "L → A"
      action = state["screen"]["actions"].sole
      r["events"] << gesture(action)
      assert_includes ADAPTER.call(r).dig("screen", "content"), "L → A"
      assert_blocked r.merge("events" => r["events"] + [gesture(action)])
      r["events"] << submission("c1o3")
      updated = ADAPTER.call(r)
      assert_equal 2, updated.dig("turn", "app_context", "error_number")
      assert_equal [WORDS], updated.dig("turn", "app_context", "previous_approaches")
      assert_equal 1, updated.dig("turn", "turn_history").size
      assert_blocked r.merge("events" => r["events"] + [choose])
      r["events"] << choice(updated, "keep")
      assert_not ADAPTER.call(r).dig("turn", "app_context").key?("previous_support")
      r["events"] << voice << submission("c1o3")
      check_demo ADAPTER.call(r), 3, "« la »"
      assert_blocked r.merge("events" => r["events"] + [voice("Une seule phrase.")])
    end
  end

  test "P06 the cover hides either letter only during guidance, never in the final turn" do
    item = pilot_exercise("P06")
    ["□ → A", "L → □"].product(%w[demonstrate consolidate]).each do |masked, mode|
      a = fresh(item)
      decision = a.advance(submission("c1o4"))
      a.advance(choice(decision, "s2"))
      a.advance(voice)
      if masked == "L → □"
        move(a, /Découvrir la première/)
        move(a, /Cacher la deuxième/)
      end
      assert_includes a.response.dig("screen", "content"), masked
      decision = a.advance(submission("c1o3"))
      guided = a.advance(choice(decision, "keep")).fetch("turn")
      assert_equal "guide", guided.dig("app_context", "expected_mode")
      assert_includes guided["problem_statement"], masked
      assert_includes guided.dig("app_context", "current_support"), "cachée"
      a.advance(voice)

      final = a.advance(submission(mode == "demonstrate" ? "c1o3" : "c1o2"))
      assert_equal mode, final.dig("turn", "app_context", "expected_mode")
      assert_includes final.dig("turn", "problem_statement"), "L → A"
      refute_includes final.dig("turn", "problem_statement"), "□"
      refute_match(/cachée|masquée/, final.dig("turn", "app_context", "current_support"))
      check_demo final, 3, "« la »" if mode == "demonstrate"
    end
  end

  test "P11 malformed input gives the integer instruction without using an attempt" do
    a = fresh(pilot_exercise("P11"))
    ["soixante", "64.5", "64 bâtonnets"].each do |value|
      state = a.advance(submission(value))
      assert_equal "student", state["state"]
      assert_equal "Écris le nombre en chiffres, sans virgule.", state["alert"], value
    end
    assert_empty a.history
    assert_equal 0, a.support.study.errors_count
    assert_equal "consolidate", a.advance(submission("64")).dig("turn", "app_context", "expected_mode")
  end

  test "P11 keeps the paper on a first error and offers real reversible materials" do
    item = pilot_exercise("P11")
    plain = fresh(item)
    built = fresh(item)
    move(built, /Bâtonnets/)
    move(built, /réunis/)
    move(built, /attache/)
    assert_equal 0, built.support.study.errors_count
    assert_equal 2, built.support.gestures.size
    move(built, /Annuler/)
    assert_equal 1, built.support.gestures.size
    move(built, /Recommencer/)
    assert_empty built.support.gestures
    move(built, /réunis/)
    move(built, /attache/)
    [plain, built].each do |a|
      d = a.advance(submission("54"))
      assert_equal "decision_support", d["state"]
      assert_equal 1, d.dig("turn", "app_context", "error_number")
      rule = MekaV2::Pupil::PracticeTutor.new(a.support)
      ref = rule.choose(a.submission.submitted_answer, { fields: a.submission.field_verdicts }, nil)
      assert_equal "keep", ref
      next_turn = a.advance(choice(d, ref))
      assert_equal 1, next_turn.dig("turn", "app_context", "error_number")
      refute next_turn.dig("turn", "app_context").key?("previous_support")
      assert_equal a == built, next_turn.dig("turn", "app_context").key?("observed_actions")
    end
    built.advance(voice)
    assert_match(/déjà essayé/, built.advance(submission("54")).fetch("alert"))
    d = built.advance(submission("53"))
    after = built.advance(choice(d, "s1"))
    assert_empty built.support.gestures
    assert_equal 2, built.support.observations.size
    assert_includes after.dig("turn", "app_context", "current_support"), "Feuille"
    assert_includes after.dig("turn", "app_context", "previous_support"), "nouveau paquet"
    assert_equal 2, after.dig("turn", "turn_history", 0, "observed_actions").size
    built.advance(voice)
    move(built, /Bâtonnets/)
    move(built, /Annuler/)
    assert_empty built.support.gestures
    move(built, /attache/)
    assert_equal 1, built.support.gestures.size
    d = built.advance(submission("54"))
    built.advance(choice(d, "keep"))
    built.advance(voice)
    check_demo built.advance(submission("55")), 4, "64 bâtonnets"
  end

  test "P11 paper is a bounded public gesture separate from the one graded field" do
    ex = pilot_exercise("P11")
    a = fresh(ex)
    screen = a.response.fetch("screen")
    assert_equal ["c1"], screen.fetch("fields").pluck("ref")
    assert_nil screen["structured_table"]
    action = screen.fetch("actions").find { |item| item["parameters"].any? }
    assert_equal 4, action["parameters"].length
    write = gesture(action).merge("values" => ["48+10=58", "58+6=63", "", ""])
    [[], ["64"], ["x", "", "", ""], ["2" * 15, "", "", ""], [1, 2, 3, 4], {}].each do |values|
      assert_raises(*INVALID) { fresh(ex).advance(write.merge("values" => values)) }
    end
    state = a.advance(write)
    assert_includes state.dig("screen", "content"), "58+6=63"
    assert_equal 0, a.support.study.errors_count
    move(a, /Bâtonnets/)
    assert_raises(*INVALID) { a.advance(write) }
    move(a, /^Calcul$/)
    d = a.advance(submission("63"))
    assert_equal ["Brouillon · ligne 1 · 48+10=58", "Brouillon · ligne 2 · 58+6=63"], d.dig("turn", "app_context", "observed_actions")
    assert_equal "incorrect", d.dig("turn", "app_context", "deterministic_verdict")
    assert_equal "63", d.dig("turn", "student_answer")
    a.advance(choice(d, "keep"))
    a.advance(voice)
    assert_match(/déjà essayé/, a.advance(submission("063")).fetch("alert"))
    a.advance(a.support.draft_event(["48", "+16", "=", "63"]))
    extra = a.advance(submission("63"))
    assert_equal "tutor", extra["state"]
    assert_equal 1, extra.dig("turn", "app_context", "error_number")
    a.advance(voice)
    a.advance(a.support.draft_event(["48+16=63", "", "", ""]))
    assert_equal "tutor", a.advance(submission("63"))["state"]
    a.advance(voice)
    a.advance(a.support.draft_event(["48", "+16", "63", ""]))
    assert_match(/brouillon est gardé/, a.advance(submission("63")).fetch("alert"))
    assert_equal 1, a.support.study.errors_count
    assert_equal "consolidate", a.advance(submission("64")).dig("turn", "app_context", "expected_mode")
  end

  test "P11 retains operations, checks a linked step and stays neutral about uncertain marks" do
    hint = ->(lines, value) {
      MekaV2::Pupil::CalculationDraft.new(lines + [""] * (4 - lines.size)).hint([48, 16], value)
    }
    assert_match(/ajouté 10.*58 \+ 6/, hint.call(["48+10=58", "58+6=63"], 63))
    assert_match(/48 \+ 10/, hint.call(["48+10=59", "59+6=65"], 65))
    assert_match(/nouvelle dizaine/, hint.call(["48", "+16", "---", "54"], 54))
    assert_equal "Peux-tu vérifier 14 + 50 ?", hint.call(["6+8=14", "10+40=50", "14+50=74"], 74)
    assert_equal "Peux-tu vérifier 8 + 6 ?", hint.call(["40+10=50", "8+6=13", "50+13=63"], 63)
    assert_match(/Relis tes calculs/, hint.call(["40+10=50", "8+6=14", "50+4=54"], 54))
    assert_match(/Recompte les dizaines/, hint.call(["48+16=44"], 44))
    assert_match(/deux nombres/, hint.call(["48+16=64"], 54))
    assert_match(/commencé/, hint.call(["48+"], 12))
    assert_match(/zéro/, hint.call(["48/0"], 0))
    %w[- * /].each { |sign| assert_match(/augmente ou diminue/, hint.call(["48#{sign}16"], 32)) }
    assert_equal "L’avis d’Hélène", MekaV2::Pupil::OpinionPage.new(nil).opinion_title("Hélène")
  end

  test "proof is a single submission with a repere and current vote on P44" do
    a = fresh(pilot_exercise("P44"))
    assert_equal 13, a.response.dig("screen", "actions").size
    first = a.response.dig("screen", "actions", 0)
    control_list = a.support.controls
    a.support.define_singleton_method(:controls) { control_list.reverse }
    assert_raises(*INVALID) { a.advance(gesture(first)) }
    a.support.singleton_class.remove_method(:controls)
    assert_raises(*INVALID) { a.advance(gesture(first).merge("values" => [4])) }
    assert_raises(*INVALID) { a.advance(submission("c1o1").merge("evidence_source" => "support")) }
    d = a.advance(submission("c1o1"))
    assert_equal %w[instruction support], d.dig("turn", "app_context", "required_evidence_source")
    a.advance(choice(d, "s1"))
    screen = a.advance(voice)
    assert_equal 2, screen.dig("screen", "evidence_sources").size
    assert_equal "Choisis d’abord où chercher ton indice.", a.advance(submission("c1o1"))["alert"]
    assert_equal 1, a.history.size
    [/à 5 cm$/, /en A/, /à 4 cm$/, /en B/, /Relier/].each { |label| move(a, label) }
    assert_equal 1, a.support.study.errors_count
    final = a.advance(submission("c1o1").merge("evidence_source" => "support"))
    steps = check_demo final, 2, "pas isocèle"
    assert_match(/7 .*5 /, steps[0])
    assert_includes steps[1], "4 "
    refute_match(/\b[96]\b/, steps.join)
    refute final.dig("turn", "app_context").key?("required_evidence_source")
  end

  test "P50 two answers in one form, a partial result at the threshold cannot delay the demonstration" do
    a = fresh(pilot_exercise("P50"))
    assert a.advance(submission("c1o2"))["alert"]
    assert_equal 0, a.support.study.errors_count
    2.times do |i|
      d = a.advance(submission("c1o2", "c2o2"))
      assert_equal "partial", d.dig("turn", "app_context", "deterministic_verdict")
      assert_equal %w[correct incorrect], d.dig("turn", "app_context", "field_verdicts").values
      refute_match(/broken_step|\bproblem\b|prive_juge/, d.to_json)
      a.advance(choice(d, i.zero? ? "keep" : "s2"))
      screen = a.advance(voice)
      assert_equal "c1o2", screen.dig("screen", "fields", 0, "selection")
      assert_nil screen.dig("screen", "fields", 1, "selection")
    end
    final = a.advance(submission("c1o2", "c2o2"))
    assert_equal "mixed_fields", final.dig("turn", "app_context", "partial_type")
    check_demo final, 3, "contredit le fait"
  end

  test "renamed, reordered or removed aids never prescribe an action" do
    item = pilot_exercise("P06")
    a = fresh(item)
    original = a.support.alternatives
    reordered = original.to_a.reverse.to_h.transform_values { |text| "Aide · #{text}" }
    a.support.define_singleton_method(:alternatives) { reordered }
    d = a.advance(submission("c1o4"))
    assert_match(/Aide · Masquer/, d.dig("options", 1, "description"))
    a.advance(choice(d, "s1"))
    assert_equal :cover, a.support.view
    b = fresh(item)
    b.support.define_singleton_method(:alternatives) { original.slice(:slide) }
    d = b.advance(submission("c1o4"))
    assert_equal 2, d["options"].size
    b.support.define_singleton_method(:alternatives) { {} }
    assert_raises(ADAPTER::Invalid) { b.advance(choice(d, "s1")) }
    c = fresh(item)
    c.support.define_singleton_method(:alternatives) { {} }
    state = c.advance(submission("c1o4"))
    assert_equal "tutor", state["state"]
    assert_equal [], state.dig("turn", "app_context", "available_tools")
  end

  test "P18 transmits both lines, accepts two distinct displayed choices and rejects invented references" do
    a = fresh(pilot_exercise("P18"))
    counts = { "choice_count" => 4, "expected_count" => 2 }
    assert_equal counts, a.response.dig("screen", "fields", 0).slice(*counts.keys)
    assert_includes a.response.dig("screen", "content"), "Ouvre le sac"
    ["c1o1", %w[c1o2 c1o2], %w[c1o1 c1o5], ["c1o1", 2], {"a" => "c1o2"}].each do |value|
      assert_raises(*INVALID) { a.advance(submission(value)) }
    end
    [[], %w[c1o1], %w[c1o1 c1o2 c1o3]].each do |values|
      assert a.advance(submission(values))["alert"]
    end
    assert_equal 0, a.support.study.errors_count
    assert_empty a.history
    assert_equal submission(%w[c1o3 c1o4]), a.screen.form_event({ "pick" => %w[2 3] }, nil)
    d = a.advance(submission(%w[c1o3 c1o4]))
    assert_equal counts, d.dig("turn", "app_context", "allowed_answers", 0).slice(*counts.keys)
    assert_includes d["turn"]["problem_statement"], "D’abord, montre"
    assert_equal "ouvrir le sac → prendre le cahier · porter le seau → montrer la boîte", d["turn"]["student_answer"]
    a.advance(choice(d, "s2"))
    %w[expected_count choice_count multiple_selection calendar_date free_text allowed_native_gestures
       selection_multiple nombre_attendu error_number demonstration_threshold ERROR_NUMBER app_sft/2].each do |token|
      assert_raises(ADAPTER::Invalid, token) { a.advance(voice("Observe le champ #{token}.")) }
    end
    a.advance(voice)
    move(a, /Ligne 2/)
    assert_equal "consolidate", a.advance(submission(%w[c1o2 c1o1])).dig("turn", "app_context", "expected_mode")
  end

  test "P03 P22 P29 P60 retain the acquired field and do not switch on partial progress" do
    { "P03" => %w[c1o1 12], "P22" => %w[6 9], "P29" => %w[c1o1 c2o1 c3o1], "P60" => %w[c1o2 c2o1 c3o1] }.each do |id, values|
      a = fresh(pilot_exercise(id))
      d = a.advance(submission(*values))
      assert_equal "partial", d.dig("turn", "app_context", "deterministic_verdict"), id
      rule = MekaV2::Pupil::PracticeTutor.new(a.support)
      assert_equal "keep", rule.choose(a.submission.submitted_answer, { fields: a.submission.field_verdicts }, nil)
      a.advance(choice(d, "keep"))
      fields = a.advance(voice).dig("screen", "fields")
      if id == "P29"
        assert_equal values, fields.pluck("selection")
        assert fields.none? { |f| f.key?("feedback") }
      else
        assert_equal values, fields.map.with_index { |f, i| f["feedback"] == "Juste" ? f.fetch("selection") : values[i] }
        assert fields.any? { |f| f["feedback"] == "À revoir" && !f.key?("selection") }
      end
    end
  end

  test "P29 keeps field outcomes on the tutor side and replays changes of view and new evidence without a new error" do
    a = fresh(pilot_exercise("P29"))
    initial = a.response.fetch("screen")
    labels = initial["fields"].pluck("label")
    answer = submission("c1o1", "c2o1", "c3o1")
    d = a.advance(answer)
    turn = d.fetch("turn")
    assert_equal labels, turn.dig("app_context", "allowed_answers").pluck("label")
    assert_equal labels.zip(%w[correct incorrect incorrect]).to_h, turn.dig("app_context", "field_verdicts")
    labels.each { |label| assert_includes turn["problem_statement"], label }
    assert_includes turn["problem_statement"], initial.dig("structured_table", "title")
    a.advance(choice(d, "keep"))
    screen = a.advance(voice).fetch("screen")
    assert_equal answer["fields"].values, screen["fields"].pluck("selection")
    assert screen["fields"].none? { |f| f.key?("feedback") }
    assert_equal "student", a.advance(answer)["state"]
    assert_match(/déjà essayé/, a.response.fetch("alert"))
    move(a, /Afi/)
    old = a.response.dig("screen", "actions").last
    move(a, /Voir le tableau/)
    assert_raises(*INVALID) { a.advance(gesture(old)) }
    assert_equal :speakers, a.support.view
    assert_equal ["Repère · Afi"], a.support.gestures
    move(a, /Voir les bulles/)
    assert_equal :base, a.support.view
    extra = a.advance(answer)
    assert_equal "tutor", extra["state"]
    assert_equal 1, extra.dig("turn", "app_context", "error_number")
    assert_equal ["Repère · Afi"], extra.dig("turn", "app_context", "observed_actions")
    assert_equal turn.dig("app_context", "field_verdicts"), extra.dig("turn", "app_context", "field_verdicts")
    a.advance(voice)
    assert_equal "student", a.advance(answer)["state"]
    assert_equal 1, a.support.study.errors_count
    d = a.advance(submission("c1o2", "c2o1", "c3o1"))
    switched = a.advance(choice(d, "s1"))
    assert_equal ["Repère · Afi"], switched.dig("turn", "app_context", "observed_actions")
    assert_match(/bulle/, switched.dig("turn", "app_context", "previous_support"))
    a.advance(voice)
    check_demo a.advance(submission("c1o1", "c2o2", "c3o1")), 3, "Moussa"
  end

  test "P35 the real cuts survive alignment but old gestures are not attributed twice" do
    a = fresh(pilot_exercise("P35"))
    move(a, /ruban B/)
    renamed = a.support.board.deep_dup
    renamed.fetch("observed_moves").replace(["Coupe du second ruban"])
    renamed.fetch("moves")[2] = "Séparer A"
    a.support.define_singleton_method(:board) { renamed }
    assert a.support.cut?("B")
    refute a.support.cut?("A")
    a.support.singleton_class.remove_method(:board)
    d = a.advance(submission("c1o2"))
    assert_equal %w[instruction support], d.dig("turn", "app_context", "required_evidence_source")
    t = a.advance(choice(d, "s1"))
    assert_includes t.dig("turn", "app_context", "current_support"), "sur B"
    assert_nil t.dig("turn", "app_context", "observed_actions")
    screen = a.advance(voice).fetch("screen")
    refute_includes screen["available_tools"], "Découper le ruban B"
    move(a, /Annuler/)
    refute a.support.cut?("B")
    move(a, /ruban A/)
    move(a, /ruban B/)
    assert_equal 2, a.support.gestures.size
    assert a.advance(submission("c1o1"))["alert"]
    assert_equal 1, a.support.study.errors_count
    good = a.advance(submission("c1o1").merge("evidence_source" => "support"))
    assert_equal "consolidate", good.dig("turn", "app_context", "expected_mode")
  end

  test "P38 both marks are chosen by the child and can be erased without a submission" do
    a = fresh(pilot_exercise("P38"))
    d = a.advance(submission("c1o3"))
    assert_equal "Amadou", d.dig("turn", "structured_table", "rows", 1, 2)
    a.advance(choice(d, "s1"))
    a.advance(voice)
    assert_empty a.support.gestures
    old = a.response.dig("screen", "actions", 0)
    move(a, /Colonne mardi/)
    assert_raises(*INVALID) { a.advance(gesture(old)) }
    move(a, /Ligne lecture/)
    assert_equal [3, 1], a.support.cursor
    move(a, /Colonne jeudi/)
    assert_equal [3, 2], a.support.cursor
    move(a, /Effacer/)
    assert_equal [0, 0], a.support.cursor
    assert_equal 1, a.support.study.errors_count
  end

  test "P60 each switch depends on the rendered view, including the last rule before threshold" do
    item = pilot_exercise("P60")
    { "s1" => %i[pictorial structured], "s2" => %i[structured rule] }.each do |first, path|
      a = fresh(item)
      wrong = submission("c1o1", "c2o1", "c3o1")
      d = a.advance(wrong)
      assert_equal %i[pictorial structured], a.support.alternatives.keys
      stale = choice(d, first)
      a.advance(stale)
      assert_equal path.first, a.support.view
      a.advance(voice)
      d = a.advance(wrong)
      assert_raises(*INVALID) { a.advance(stale) }
      assert_equal [path.last], a.support.alternatives.keys
      a.advance(choice(d, "s1"))
      assert_equal path.last, a.support.view
      assert_empty a.support.options if path.last == :rule
      a.advance(voice)
      check_demo a.advance(wrong), 3, "environ dix passages"
    end
  end

  test "eight new screens allow both keeping a gesture and explicitly switching at the same rank" do
    cases = {
      "P03" => [%w[c1o1 3], 4, "12"], "P18" => [[%w[c1o3 c1o4]], 3, "chaque ligne"],
      "P22" => [%w[5 9], 4, "8 jours"], "P29" => [%w[c1o2 c2o1 c3o1], 3, "Moussa"],
      "P35" => [%w[c1o2], 2, "ruban A"], "P38" => [%w[c1o4], 3, "Amadou"],
      "P57" => [%w[c1o2], 3, "Mariama"], "P60" => [%w[c1o1 c2o1 c3o1], 3, "environ dix passages"]
    }
    cases.each do |id, (wrong, limit, result)|
      item = pilot_exercise(id)
      [true, false].each do |progress|
        a = fresh(item)
        a.advance(gesture(a.response.dig("screen", "actions").first)) if progress
        d = a.advance(submission(*wrong))
        rule = MekaV2::Pupil::PracticeTutor.new(a.support)
        ref = rule.choose(a.submission.submitted_answer, { fields: a.submission.field_verdicts }, nil)
        assert_equal progress || id == "P29", ref == "keep", id
        t = a.advance(choice(d, ref))
        assert_equal !progress && id != "P29", t.dig("turn", "app_context").key?("previous_support"), id
        assert_equal 1, t.dig("turn", "app_context", "error_number")
        assert_nil t.dig("turn", "app_context", "visual_steps")
        assert rule.words("guide", a.submission.field_verdicts).first.present?
        a.advance(voice)
        (limit - 2).times do
          d = a.advance(id == "P29" ? submission("c1o1", "c2o1", "c3o1") : submission(*wrong))
          a.advance(choice(d, "keep"))
          a.advance(voice)
        end
        final = id == "P29" ? submission("c1o1", "c2o2", "c3o1") : submission(*wrong)
        final["evidence_source"] = "instruction" if limit == 2
        steps = check_demo a.advance(final), limit, result
        assert_equal "finished", a.advance(voice(steps.join(" ")))["state"]
      end
    end
  end

  private

  def fresh(ex) = ADAPTER.new(ex, ADAPTER.request_for(ex))
  def choice(state, ref) = { "type" => "decision_support", "decision_ref" => state.fetch("decision_ref"), "choice" => ref }
  def gesture(action) = { "type" => "gesture", "action" => action.fetch("ref"), "values" => [] }
  def voice(text = WORDS) = { "type" => "tutor", "text" => text }

  def submission(*values)
    { "type" => "submission", "fields" => values.each_with_index.to_h { |v, i| ["c#{i + 1}", v] } }
  end

  def move(adapter, name)
    action = adapter.response.dig("screen", "actions").find { |h| h["description"].match?(name) }
    assert action, name.inspect
    assert_equal "student", adapter.advance(gesture(action))["state"]
  end

  def assert_blocked(request)
    state = ADAPTER.call(request)
    assert_equal "app_sft/2", state.fetch("version")
    assert_equal "blocked", state["state"]
    assert state["reason"].present?
  end

  def assert_closed(state)
    refute state.key?("options")
    assert_empty state.dig("turn", "app_context", "allowed_answers")
    assert_empty state.dig("turn", "app_context", "available_tools")
  end

  def check_demo(state, errors, expected)
    assert_equal "tutor", state["state"]
    assert_closed state
    ctx = state.dig("turn", "app_context")
    assert_equal "demonstrate", ctx["expected_mode"]
    assert_equal errors, ctx["error_number"]
    assert_equal 3, ctx["visual_steps"].size
    assert_includes ctx["visual_steps"].last, expected
    ctx["visual_steps"]
  end
end
