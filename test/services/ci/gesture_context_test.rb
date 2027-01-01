require "test_helper"

class Ci::GestureContextTest < ActiveSupport::TestCase
  Attempt = Data.define(:subject, :intervention, :observations)

  test "only a completed box, valid grouping or mini-calculation is assessed" do
    step = lambda do |name, data, *actions|
      tool = { "name" => name, "title" => "Atelier", "data" => data }
      events = [["affiche", nil], *actions].map { |a, n| { "action" => a, "value" => n } }
      Ci::GestureContext.new(Attempt.new("maths", { "selected" => tool }, events), actions.size).verified_step
    end
    box = { "mode" => "bridge", "a" => 8, "b" => 5, "capacity" => 10 }
    move = ["placer_mangue", 0]
    assert_nil step.call("boite_dix", box, move)
    assert_nil step.call("boite_dix", box, move, move)
    assert_nil step.call("boite_dix", box, move, ["case_mangue", 9], ["case_mangue", 8])
    assert_equal ["JUSTE", "2"], step.call("boite_dix", box, move, ["case_mangue", 9]).values_at(:statut_etape, :attendu)
    data = { "pairs" => [[9, 2], [9, 3], [9, 4]], "sign" => "+" }
    moves = [10, 11, 12, 13].map { |n| ["mini_calcul", n] }
    assert_equal ["FAUX", "11"], step.call("serie_progressive", data, moves.first).values_at(:statut_etape, :attendu)
    assert_equal ["JUSTE", "13"], step.call("serie_progressive", data, *moves).values_at(:statut_etape, :attendu)
    add = ["ajouter", "une unité"]
    assert_equal "JUSTE", step.call("fagots", {"limit" => 20}, add, add, ["grouper", 10])[:statut_etape]
  end

  def gesture(name, data, *actions, subject: "maths", position: actions.size, reveal: false)
    selected = { "name" => name, "title" => "Mon atelier", "data" => data, "reveal" => reveal, "answer" => "CORRIGE" }
    events = [["affiche", nil], *actions].map do |action, value, resume|
      { "action" => action, "value" => value, "resume" => resume }
    end
    attempt = Attempt.new(subject, { "selected" => selected }, events)
    Ci::GestureContext.new(attempt, position).description
  end

  test "the bridge accounts for the actual movements without giving the sum" do
    data = { "mode" => "bridge", "capacity" => 10, "a" => 9, "b" => 5 }
    events = [["placer_mangue", 3], ["case_mangue", 9], ["case_mangue", 9]]
    assert_match(/9 mangues.*5 en bas/, gesture("boite_dix", data))
    assert_match(/10 mangues.*4 en bas/, gesture("boite_dix", data, *events, position: 1))
    assert_match(/9 mangues.*5 en bas/, gesture("boite_dix", data, *events, position: 2))
    assert_match(/10 mangues.*4 en bas/, gesture("boite_dix", data, *events))
    refute_match(/14|CORRIGE/, gesture("boite_dix", data, *events))
    assert_match(/9 mangues.*5 en bas/, gesture("boite_dix", data, ["case_mangue", 9], reveal: true))
  end

  test "loose mangoes are counted once after filling ten, independent of their order" do
    data = { "mode" => "bridge", "capacity" => 10, "a" => 9, "b" => 5 }
    place = ["placer_mangue", 3]
    counted = [2, 0, 4, 1].map { |n| ["compter_mangue", n] }
    describe = ->(*moves) { gesture("boite_dix", data, *moves) }
    assert_match(/sans précision/, describe.call(counted.first))
    assert_match(/sans précision/, describe.call(place, ["compter_mangue", 3]))
    assert_match(/sans précision/, describe.call(place, counted.first, counted.first))
    assert_match(/2 mangues en bas.*2 à toucher/, describe.call(place, *counted.take(2)))
    assert_match(/4 mangues en bas.*0 à toucher/, describe.call(place, *counted))
    refute_match(/14/, describe.call(place, *counted))
    assert_match(/9 mangues.*5 en bas/, describe.call(place, *counted, ["case_mangue", 9]))
    assert_match(/1 mangue en bas/, describe.call(place, *counted, ["case_mangue", 9], place, counted.first))
  end

  test "toggles, resume and reset start from the rendered material" do
    finger = ["doigt", 1]
    data = { "hands" => 2 }
    assert_match(/replié.*0 doigt/, gesture("doigts", data, finger, finger))
    assert_match(/2 doigts levés/, gesture("doigts", data, finger, ["doigt", 6]))
    assert_match(/1 doigt levé/, gesture("doigts", data, finger, ["doigt", 6, true]))
    assert_match(/1 doigt levé/, gesture("doigts", data, finger, ["recommencer", "doigts"], finger))
    assert_match(/retirée.*2 mangues/, gesture("boite_cinq", { "capacity" => 5, "start" => 3 }, ["case_mangue", 0]))
  end

  test "series stay on an incorrect choice and the number line respects the step" do
    data = { "pairs" => [[9, 2], [9, 3], [9, 4]], "sign" => "+" }
    assert_match(/choisi 10.*visible est 9 \+ 2/, gesture("serie_progressive", data, ["mini_calcul", 10]))
    assert_match(/choisi 11.*visible est 9 \+ 3/, gesture("serie_progressive", data, ["mini_calcul", 11]))
    assert_match(/reculé de 2.*sur 7/, gesture("droite_numerique", { "limit" => 20, "start" => 9 },
      ["taille_pas", 2], ["reculer", "pion"]))
    assert_match(/1 dizaine et 0 unité/, gesture("fagots", { "limit" => 20 },
      ["ajouter", "une unité"], ["ajouter", "une unité"], ["grouper", 10]))
    assert_match(/2 à gauche et 4 à droite/, gesture("deux_paniers", { "limit" => 10 }, ["changer_panier", 0]))
  end

  test "reading and reasoning observations describe a choice, never a verdict" do
    assert_match(/touché l’eau/, gesture("encadrer_fait_visible", { "shot" => "🌳 💦 🏠" },
      ["encadrer_detail", 2], subject: "pensee"))
    assert_match(/mot 2 de la ligne 1/, gesture("suivre_ligne", { "lines" => [%w[Un livre]] },
      ["toucher_mot_preuve", "1.2"], subject: "lecture"))
    assert_match(/carte 3.*panier lune/, gesture("trier_par_famille", {}, ["ranger_carte", "3_1"], subject: "pensee"))
    assert_match(/« non ».*carte 1, critère 2/, gesture("comparer_deux_regles", {},
      ["noter_observation", "1_2_2"], subject: "pensee"))
    assert_match(/caillou/, gesture("reviser_hypothese", {}, ["essayer_vent", 1], subject: "pensee"))
  end

  test "end of line and end of text require different guidance" do
    data = { "lines" => [%w[Un livre], %w[Fati rit ici]] }
    read = ->(i) { gesture("suivre_ligne", data, ["toucher_mot_preuve", i], subject: "lecture") }
    assert_match(/ligne suivante/, read.call("1.2"))
    refute_match(/dernier mot/, read.call("2.2"))
    assert_match(/dernier mot du texte/, read.call("2.3"))
    assert_match(/sans précision/, read.call("2.4"))
  end

  test "a suggestion for the other side is distinct from the move just made" do
    events = [{ "action" => "affiche" }, { "action" => "supposer_cachette", "value" => 2 }]
    tool = { "name" => "rappeler_objet_unique", "title" => "Un seul objet" }
    context = Ci::GestureContext.new(Attempt.new("pensee", { "selected" => tool }, events), 1)
    assert_includes context.description, "posé l’objet à droite"
    assert context.contradicts_side?("Tu as bien placé la bille dans la cachette de gauche.")
    assert context.contradicts_side?("La bille est à gauche.")
    refute context.contradicts_side?("Tu as posé la bille à droite. Que vois-tu à gauche ?")
    refute context.contradicts_side?("Essaie maintenant à gauche.")
  end

  test "client strings, arbitrary actions, impossible values and the answer never enter the prompt" do
    secret = "CORRIGE"
    cases = [
      gesture("doigts", { "hands" => 1 }, ["doigt", 9999]),
      gesture("doigts", { "hands" => 1 }, [secret, 0]),
      gesture("livre_images", {}, ["reecouter", secret], subject: "lecture"),
      gesture("cartes_lettres_sons", {}, ["observer_carte", secret], subject: "lecture"),
      gesture("trier_par_famille", {}, ["ranger_carte", "1_1 #{secret}"], subject: "pensee"),
      gesture("noter_mes_essais", {}, ["ecouter_critere", secret], subject: "pensee"),
      gesture("noter_mes_essais", {}, ["revoir_solution", 1], subject: "pensee", reveal: true)
    ]
    cases.each { |description| refute_match(/CORRIGE|9999|bravo|réussi/i, description) }
    assert_equal "Aucun geste confirmé.", gesture("doigts", {}, position: -1)
  end

  test "every bundled workshop can be introduced without a child's response" do
    { "maths" => Ci::MathsTools, "lecture" => Ci::ReadingTools, "pensee" => Ci::CriticalThinkingTools }.each do |subject, factory|
      Ci::Catalog.units(subject).each do |unit|
        unit[:skills].each do |skill|
          skill[:items].each do |item|
            factory.options(unit: unit, skill: skill, item: item, role: "FREE").each do |tool|
              selected = tool.deep_stringify_keys.merge("answer" => "CORRIGE")
              a = Attempt.new(subject, { "selected" => selected }, [{ "action" => "affiche" }])
              text = Ci::GestureContext.new(a, 0).description
              assert text.include?(tool[:title]) && !text.include?("CORRIGE") && text.size < 260, text
            end
          end
        end
      end
    end
  end
end
