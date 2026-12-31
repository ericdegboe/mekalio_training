# frozen_string_literal: true

require "test_helper"
require_relative "../../support/adaptive_support_examples"

class AppSftContractTest < ActiveSupport::TestCase
  include AdaptiveSupportExamples
  INVALID = [ADAPTER::Invalid, MekaV2::Pupil::StudyFlow::Stale].freeze
  WORDS = "Relis la consigne. Quel indice peux-tu utiliser ?"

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
          assert_equal "eleve", initial["etat"]
          refute_match(/correction|prive_|reference_id|exercise_code|approches_deja_essayees|memoire_enfant/, initial.to_json)
          assert_blocked r.merge("version" => "app_sft/1-rc3")
          assert_blocked r.merge("revision" => "1" * 64)
          assert_blocked r.merge("exercise_code" => "R-CP2-F04")
          assert_blocked r.merge("age_cible" => "6–7 ans")
          assert_blocked r.merge("events" => [submission(*correct.fetch(id)).merge("verdict" => "JUSTE")])
          assert_blocked r.merge("events" => [{ "type" => "geste", "action" => "absent", "valeurs" => [] }])
          r["events"] << submission(*correct.fetch(id))
          state = ADAPTER.call(r)
          assert_equal "tuteur", state["etat"]
          assert_equal "TRANSMETTRE", state.dig("tour", "contexte_app", "mode_attendu")
          assert_equal "JUSTE", state.dig("tour", "contexte_app", "verdict_deterministe")
          assert_equal [], state.dig("tour", "historique_tours")
          assert_closed state
          r["events"] << voice("Bravo, tu as trouvé !")
          assert_equal "termine", ADAPTER.call(r)["etat"]
          assert_equal initial, ADAPTER.call(ADAPTER.request_for(ex))
          assert_blocked r.merge("events" => r["events"] + [submission(*correct.fetch(id))])
        end
        memory = { "situation_unite_courante" => { "progres_recent" => "A déjà trouvé un indice." } }
        assert_blocked request.merge("memoire_enfant" => memory)
        remembered = request.merge("mode" => "app_memory", "memoire_enfant" => memory)
        assert_equal ADAPTER.call(request), ADAPTER.call(remembered)
        assert_equal memory, ADAPTER.call(remembered.merge("events" => [submission("c1o3")])).dig("tour", "memoire_enfant")
        assert_blocked remembered.merge("memoire_enfant" => { "prenom" => "Nom" })
        assert_blocked remembered.merge("memoire_enfant" => { "methodes_observees" => [] })
        exclusions = POLICY.exclusions.to_a + POLICY.proposal["memory_probe"].keys
        assert_equal 73, exclusions.uniq.size
        exclusions.each do |code|
          assert_blocked remembered.merge("memoire_enfant" => { "situation_unite_courante" => { "progres_recent" => code } })
          assert_blocked remembered.merge("memoire_enfant" => { "observations_anterieures" => [{ "notion" => "Revoir #{code.downcase}." }] })
        end
        assert_blocked remembered.merge("memoire_enfant" => { "situation_unite_courante" => { "progres_recent" => "Revoir r-Cp2-f04." } })
        path = { "classe_eleve" => "CM1", "niveau_activite" => "CI", "type_activite" => "revision_prerequis" }
        moved = remembered.merge("classe" => "CM1", "age_cible" => "10-11 ans", "events" => [submission("c1o3")])
        assert_blocked moved
        moved["memoire_enfant"] = memory.merge("contexte_parcours_harness" => path)
        assert_equal "CM1", ADAPTER.call(moved).dig("tour", "classe")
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
      assert_equal %w[garder s1 s2], decision["options"].pluck("ref")
      assert_equal "li", decision.dig("tour", "reponse_eleve")
      assert_empty decision.dig("tour", "contexte_app", "approches_deja_essayees")
      choose = choice(decision, "s2")
      [voice, choose.merge("choix" => "inventé"), choose.merge("ref_decision" => "avant")].each do |bad|
        assert_blocked r.merge("events" => r["events"] + [bad])
      end
      assert_blocked r.merge("events" => [submission("c1o3"), choose])
      r["events"] << choose
      spoken = ADAPTER.call(r)
      assert_equal "tuteur", spoken["etat"]
      assert_includes spoken["tour"]["enonce"], "□ → A"
      assert spoken.dig("tour", "contexte_app", "support_precedent")
      refute_match(/L → A|ref_decision|"options"|decision_support/, spoken.to_json)
      [choose, submission("c1o3"), voice("support_actuel"), voice("s2")].each do |bad|
        assert_blocked r.merge("events" => r["events"] + [bad])
      end
      r["events"] << voice
      state = ADAPTER.call(r)
      assert_equal "eleve", state["etat"]
      refute_includes state.to_json, "L → A"
      action = state["ecran"]["actions"].sole
      r["events"] << gesture(action)
      assert_includes ADAPTER.call(r).dig("ecran", "contenu"), "L → A"
      assert_blocked r.merge("events" => r["events"] + [gesture(action)])
      r["events"] << submission("c1o3")
      updated = ADAPTER.call(r)
      assert_equal 2, updated.dig("tour", "contexte_app", "numero_erreur")
      assert_equal [WORDS], updated.dig("tour", "contexte_app", "approches_deja_essayees")
      assert_equal 1, updated.dig("tour", "historique_tours").size
      assert_blocked r.merge("events" => r["events"] + [choose])
      r["events"] << choice(updated, "garder")
      assert_not ADAPTER.call(r).dig("tour", "contexte_app").key?("support_precedent")
      r["events"] << voice << submission("c1o3")
      check_demo ADAPTER.call(r), 3, "« la »"
      assert_blocked r.merge("events" => r["events"] + [voice("Une seule phrase.")])
    end
  end

  test "P06 the cover hides either letter only during guidance, never in the final turn" do
    item = pilot_exercise("P06")
    ["□ → A", "L → □"].product(%w[DEMONTRER TRANSMETTRE]).each do |masked, mode|
      a = fresh(item)
      decision = a.advance(submission("c1o4"))
      a.advance(choice(decision, "s2"))
      a.advance(voice)
      if masked == "L → □"
        move(a, /Découvrir la première/)
        move(a, /Cacher la deuxième/)
      end
      assert_includes a.response.dig("ecran", "contenu"), masked
      decision = a.advance(submission("c1o3"))
      guided = a.advance(choice(decision, "garder")).fetch("tour")
      assert_equal "GUIDER", guided.dig("contexte_app", "mode_attendu")
      assert_includes guided["enonce"], masked
      assert_includes guided.dig("contexte_app", "support_actuel"), "cachée"
      a.advance(voice)

      final = a.advance(submission(mode == "DEMONTRER" ? "c1o3" : "c1o2"))
      assert_equal mode, final.dig("tour", "contexte_app", "mode_attendu")
      assert_includes final.dig("tour", "enonce"), "L → A"
      refute_includes final.dig("tour", "enonce"), "□"
      refute_match(/cachée|masquée/, final.dig("tour", "contexte_app", "support_actuel"))
      check_demo final, 3, "« la »" if mode == "DEMONTRER"
    end
  end

  test "P11 malformed input gives the integer instruction without using an attempt" do
    a = fresh(pilot_exercise("P11"))
    ["soixante", "64.5", "64 bâtonnets"].each do |value|
      state = a.advance(submission(value))
      assert_equal "eleve", state["etat"]
      assert_equal "Écris le nombre en chiffres, sans virgule.", state["alerte"], value
    end
    assert_empty a.history
    assert_equal 0, a.support.study.errors_count
    assert_equal "TRANSMETTRE", a.advance(submission("64")).dig("tour", "contexte_app", "mode_attendu")
  end

  test "P11 progress and a blockage at 54 produce distinct choices at the same rank" do
    item = pilot_exercise("P11")
    plain = fresh(item)
    built = fresh(item)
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
      assert_equal "decision_support", d["etat"]
      assert_equal 1, d.dig("tour", "contexte_app", "numero_erreur")
      rule = MekaV2::Pupil::PracticeTutor.new(a.support)
      ref = rule.choose(a.submission.submitted_answer, { fields: a.submission.field_verdicts }, nil)
      assert_equal a == plain ? "s1" : "garder", ref
      next_turn = a.advance(choice(d, ref))
      assert_equal 1, next_turn.dig("tour", "contexte_app", "numero_erreur")
      assert_equal a == plain, next_turn.dig("tour", "contexte_app").key?("support_precedent")
      assert_equal a == built, next_turn.dig("tour", "contexte_app").key?("gestes_observes")
    end
    built.advance(voice)
    d = built.advance(submission("54"))
    after = built.advance(choice(d, "s1"))
    assert_empty built.support.gestures
    assert_equal 2, built.support.observations.size
    assert_includes after.dig("tour", "contexte_app", "support_actuel"), "nouveau paquet"
    assert_equal 2, after.dig("tour", "historique_tours", 0, "gestes_observes").size
    built.advance(voice)
    move(built, /Annuler/)
    assert_empty built.support.gestures
    move(built, /attache/)
    assert_equal 1, built.support.gestures.size
    d = built.advance(submission("54"))
    built.advance(choice(d, "garder"))
    built.advance(voice)
    check_demo built.advance(submission("54")), 4, "64 bâtonnets"
  end

  test "proof is a single submission with a repere and current vote on P44" do
    a = fresh(pilot_exercise("P44"))
    assert_equal 13, a.response.dig("ecran", "actions").size
    first = a.response.dig("ecran", "actions", 0)
    control_list = a.support.controls
    a.support.define_singleton_method(:controls) { control_list.reverse }
    assert_raises(*INVALID) { a.advance(gesture(first)) }
    a.support.singleton_class.remove_method(:controls)
    assert_raises(*INVALID) { a.advance(gesture(first).merge("valeurs" => [4])) }
    assert_raises(*INVALID) { a.advance(submission("c1o1").merge("repere" => "support")) }
    d = a.advance(submission("c1o1"))
    assert_equal %w[consigne support], d.dig("tour", "contexte_app", "repere_requis")
    a.advance(choice(d, "s1"))
    screen = a.advance(voice)
    assert_equal 2, screen.dig("ecran", "reperes").size
    assert_equal "Choisis d’abord où chercher ton indice.", a.advance(submission("c1o1"))["alerte"]
    assert_equal 1, a.history.size
    [/à 5 cm$/, /en A/, /à 4 cm$/, /en B/, /Relier/].each { |label| move(a, label) }
    assert_equal 1, a.support.study.errors_count
    final = a.advance(submission("c1o1").merge("repere" => "support"))
    steps = check_demo final, 2, "pas isocèle"
    assert_match(/7 .*5 /, steps[0])
    assert_includes steps[1], "4 "
    refute_match(/\b[96]\b/, steps.join)
    refute final.dig("tour", "contexte_app").key?("repere_requis")
  end

  test "P50 two answers in one form, a partial result at the threshold cannot delay the demonstration" do
    a = fresh(pilot_exercise("P50"))
    assert a.advance(submission("c1o2"))["alerte"]
    assert_equal 0, a.support.study.errors_count
    2.times do |i|
      d = a.advance(submission("c1o2", "c2o2"))
      assert_equal "PARTIEL", d.dig("tour", "contexte_app", "verdict_deterministe")
      assert_equal %w[juste incorrect], d.dig("tour", "contexte_app", "field_verdicts").values
      refute_match(/broken_step|problem|prive_juge/, d.to_json)
      a.advance(choice(d, i.zero? ? "garder" : "s2"))
      screen = a.advance(voice)
      assert_equal "c1o2", screen.dig("ecran", "champs", 0, "selection")
      assert_nil screen.dig("ecran", "champs", 1, "selection")
    end
    final = a.advance(submission("c1o2", "c2o2"))
    assert_equal "champs_mixtes", final.dig("tour", "contexte_app", "type_partiel")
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
    assert_equal "tuteur", state["etat"]
    assert_equal [], state.dig("tour", "contexte_app", "outils_disponibles")
  end

  test "P18 transmits both lines, accepts two distinct displayed choices and rejects invented references" do
    a = fresh(pilot_exercise("P18"))
    counts = { "nombre_de_choix" => 4, "nombre_attendu" => 2 }
    assert_equal counts, a.response.dig("ecran", "champs", 0).slice(*counts.keys)
    assert_includes a.response.dig("ecran", "contenu"), "Ouvre le sac"
    ["c1o1", %w[c1o2 c1o2], %w[c1o1 c1o5], ["c1o1", 2], {"a" => "c1o2"}].each do |value|
      assert_raises(*INVALID) { a.advance(submission(value)) }
    end
    [[], %w[c1o1], %w[c1o1 c1o2 c1o3]].each do |values|
      assert a.advance(submission(values))["alerte"]
    end
    assert_equal 0, a.support.study.errors_count
    assert_empty a.history
    assert_equal submission(%w[c1o3 c1o4]), a.screen.form_event({ "pick" => %w[2 3] }, nil)
    d = a.advance(submission(%w[c1o3 c1o4]))
    assert_equal counts, d.dig("tour", "contexte_app", "reponses_autorisees", 0).slice(*counts.keys)
    assert_includes d["tour"]["enonce"], "D’abord, montre"
    assert_equal "ouvrir le sac → prendre le cahier · porter le seau → montrer la boîte", d["tour"]["reponse_eleve"]
    a.advance(choice(d, "s2"))
    %w[nombre_attendu nombre_de_choix selection_multiple date_calendaire texte_libre gestes_natifs_autorises].each do |token|
      assert_raises(ADAPTER::Invalid, token) { a.advance(voice("Observe le champ #{token}.")) }
    end
    a.advance(voice)
    move(a, /Ligne 2/)
    assert_equal "TRANSMETTRE", a.advance(submission(%w[c1o2 c1o1])).dig("tour", "contexte_app", "mode_attendu")
  end

  test "P03 P22 P29 P60 retain the acquired field and do not switch on partial progress" do
    { "P03" => %w[c1o1 12], "P22" => %w[6 9], "P29" => %w[c1o1 c2o1 c3o1], "P60" => %w[c1o2 c2o1 c3o1] }.each do |id, values|
      a = fresh(pilot_exercise(id))
      d = a.advance(submission(*values))
      assert_equal "PARTIEL", d.dig("tour", "contexte_app", "verdict_deterministe"), id
      rule = MekaV2::Pupil::PracticeTutor.new(a.support)
      assert_equal "garder", rule.choose(a.submission.submitted_answer, { fields: a.submission.field_verdicts }, nil)
      a.advance(choice(d, "garder"))
      fields = a.advance(voice).dig("ecran", "champs")
      assert_equal values, fields.map.with_index { |f, i| f["retour"] == "Juste" ? f.fetch("selection") : values[i] }
      assert fields.any? { |f| f["retour"] == "À revoir" && !f.key?("selection") }
    end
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
    assert_equal %w[consigne support], d.dig("tour", "contexte_app", "repere_requis")
    t = a.advance(choice(d, "s1"))
    assert_includes t.dig("tour", "contexte_app", "support_actuel"), "sur B"
    assert_nil t.dig("tour", "contexte_app", "gestes_observes")
    screen = a.advance(voice).fetch("ecran")
    refute_includes screen["outils_disponibles"], "Découper le ruban B"
    move(a, /Annuler/)
    refute a.support.cut?("B")
    move(a, /ruban A/)
    move(a, /ruban B/)
    assert_equal 2, a.support.gestures.size
    assert a.advance(submission("c1o1"))["alerte"]
    assert_equal 1, a.support.study.errors_count
    good = a.advance(submission("c1o1").merge("repere" => "support"))
    assert_equal "TRANSMETTRE", good.dig("tour", "contexte_app", "mode_attendu")
  end

  test "P38 both marks are chosen by the child and can be erased without a submission" do
    a = fresh(pilot_exercise("P38"))
    d = a.advance(submission("c1o3"))
    assert_equal "Amadou", d.dig("tour", "tableau_structure", "lignes", 1, 2)
    a.advance(choice(d, "s1"))
    a.advance(voice)
    assert_empty a.support.gestures
    old = a.response.dig("ecran", "actions", 0)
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
        a.advance(gesture(a.response.dig("ecran", "actions").first)) if progress
        d = a.advance(submission(*wrong))
        rule = MekaV2::Pupil::PracticeTutor.new(a.support)
        ref = rule.choose(a.submission.submitted_answer, { fields: a.submission.field_verdicts }, nil)
        assert_equal progress, ref == "garder", id
        t = a.advance(choice(d, ref))
        assert_equal !progress, t.dig("tour", "contexte_app").key?("support_precedent"), id
        assert_equal 1, t.dig("tour", "contexte_app", "numero_erreur")
        assert_nil t.dig("tour", "contexte_app", "etapes_visuelles")
        assert rule.words("GUIDER", a.submission.field_verdicts).first.present?
        a.advance(voice)
        (limit - 2).times do
          d = a.advance(submission(*wrong))
          a.advance(choice(d, "garder"))
          a.advance(voice)
        end
        final = submission(*wrong)
        final["repere"] = "consigne" if limit == 2
        steps = check_demo a.advance(final), limit, result
        assert_equal "termine", a.advance(voice(steps.join(" ")))["etat"]
      end
    end
  end

  private

  def fresh(ex) = ADAPTER.new(ex, ADAPTER.request_for(ex))
  def choice(state, ref) = { "type" => "decision_support", "ref_decision" => state.fetch("ref_decision"), "choix" => ref }
  def gesture(action) = { "type" => "geste", "action" => action.fetch("ref"), "valeurs" => [] }
  def voice(text = WORDS) = { "type" => "tuteur", "texte" => text }

  def submission(*values)
    { "type" => "soumission", "champs" => values.each_with_index.to_h { |v, i| ["c#{i + 1}", v] } }
  end

  def move(adapter, name)
    action = adapter.response.dig("ecran", "actions").find { |h| h["description"].match?(name) }
    assert action, name.inspect
    assert_equal "eleve", adapter.advance(gesture(action))["etat"]
  end

  def assert_blocked(request)
    state = ADAPTER.call(request)
    assert_equal "bloque", state["etat"]
    assert state["motif"].present?
  end

  def assert_closed(state)
    refute state.key?("options")
    assert_empty state.dig("tour", "contexte_app", "reponses_autorisees")
    assert_empty state.dig("tour", "contexte_app", "outils_disponibles")
  end

  def check_demo(state, errors, expected)
    assert_equal "tuteur", state["etat"]
    assert_closed state
    ctx = state.dig("tour", "contexte_app")
    assert_equal "DEMONTRER", ctx["mode_attendu"]
    assert_equal errors, ctx["numero_erreur"]
    assert_equal 3, ctx["etapes_visuelles"].size
    assert_includes ctx["etapes_visuelles"].last, expected
    ctx["etapes_visuelles"]
  end
end
