require "test_helper"

class Ci::LanguageCheckTest < ActiveSupport::TestCase
  test "the explanation must agree with the printed word" do
    item = { scene: { text: "Lili a un ___." }, answer: "ami" }
    assert Ci::LanguageCheck.spelling_issue("On écrit « ami », avec un i et un e à la fin.", item)
    assert_nil Ci::LanguageCheck.spelling_issue("Le e de « amie » ne s’entend pas. Lili a un ami.", item)
    item = { scene: { text: "le képi", pictures: [["képi", "🧢"]] } }
    assert Ci::LanguageCheck.spelling_issue("Le mot « képi » se lit tout bas, puis on ajoute « pi ».", item)
    assert_nil Ci::LanguageCheck.spelling_issue("On lit ké puis on ajoute pi. C’est le képi.", item)
  end

  test "a list of quoted syllables must spell a word from the exercise" do
    item = { prompt: "Trouve la syllabe entendue.", audio: "Ga, comme le début de gâteau." }
    assert Ci::LanguageCheck.check("On lit « ga », puis « ta », puis « ou ».", "lecture", item, nil)
    assert_nil Ci::LanguageCheck.check("On lit « gâ », puis « teau ».", "lecture", item, nil)
    item = { prompt: "Écris ce que tu entends.", audio: "papi" }
    assert Ci::LanguageCheck.check("« pa » puis « pi » puis « pi ».", "lecture", item, nil)
    assert_nil Ci::LanguageCheck.check("« pa », puis « pi ».", "lecture", item, nil)
  end

  test "a missing word must form the expected expression in a demonstration" do
    { "___ bol" => ["le", "le bol"], "___ ami" => ["l’", "l’ami"], "Ali ___ un bol." => ["a", "Ali a un bol."],
      "p___le" => ["ou", "poule"] }.each do |printed, (word, completed)|
      item = { scene: { text: printed }, answer: word }
      assert_equal completed, Ci::LanguageCheck.completed_text(item)
      assert Ci::LanguageCheck.includes_text?("On lit « #{completed} ».", completed)
    end
    assert Ci::LanguageCheck.includes_text?("Voici l'ami.", "l’ami")
    refute Ci::LanguageCheck.includes_text?("Regarde le début, puis écris la bol.", "le bol")
    refute Ci::LanguageCheck.includes_text?("On lit une amie.", "un ami")
  end

  test "the flag is a prediction rather than the starting point" do
    item = { scene: { type: "track" } }
    assert Ci::LanguageCheck.check("Le drapeau marque le départ, pas l’arrivée.", "pensee", item, nil)
    assert_nil Ci::LanguageCheck.check("Le drapeau indique ton idée. Regarde où la balle s’arrête.", "pensee", item, nil)
  end

  test "a spoken caption may use a preposition, but never a different side, digit or detail" do
    expected = "À droite · le dessin"
    assert Ci::LanguageCheck.states_answer?("L’orange est à droite, sur le dessin.", expected)
    assert Ci::LanguageCheck.states_answer?("La réponse est « À droite · le dessin ».", expected)
    refute Ci::LanguageCheck.states_answer?("À droite, sur le support.", expected)
    refute Ci::LanguageCheck.states_answer?("À gauche, sur le dessin.", expected)
    refute Ci::LanguageCheck.states_answer?("Trouve 14.", "4")
    refute Ci::LanguageCheck.states_answer?("Écoute olive.", "o")
    assert Ci::LanguageCheck.states_answer?("Écoute le « o ».", "o")
  end

  test "examples used to model sounds must come from the current recording" do
    item = {prompt: "Trouve la lettre du son entendu.", audio: "Le premier son du mot olive."}
    assert Ci::LanguageCheck.check("o, comme dans oiseau.", "lecture", item, nil)
    assert_nil Ci::LanguageCheck.check("o, comme dans olive.", "lecture", item, nil)
  end

  test "a demonstration keeps the real operands and available places" do
    compare = { scene: { type: :compare, a: 10, b: 10 } }
    assert_equal "Compare 10 à gauche et 10 à droite.", Ci::LanguageCheck.math_scene(compare)
    assert_nil Ci::LanguageCheck.final_math_issue("Les deux valent 10.", compare)
    assert Ci::LanguageCheck.final_math_issue("5 et 5, c’est la même quantité.", compare)
    box = { scene: { type: :fill, capacity: 10 }, answer: "9" }
    assert Ci::LanguageCheck.final_math_issue("Ta boîte est pleine de soleils !", box)
    assert_nil Ci::LanguageCheck.final_math_issue("Ta boîte est pleine !", box.merge(answer: "10"))
  end

  test "the physical aid and the direction of a sequence are respected" do
    guard = Ci::LanguageCheck
    assert guard.workshop_issue("Lève le doigt de l’étoile.", "doigts", {})
    assert guard.workshop_issue("Pose un caillou.", "doigts", {})
    assert_nil guard.workshop_issue("Lève un doigt.", "doigts", {})
    item = {prompt: "4   ·   ?   ·   2   ·   1"}
    assert_equal(-1, guard.step(item[:prompt]))
    assert_equal 5, guard.step("5 · 10 · ? · 20")
    assert_nil guard.step("1 + ? = 5")
    assert guard.workshop_issue("Fais un pas en avant.", "droite_numerique", item)
    assert_nil guard.workshop_issue("Recule d’un pas.", "droite_numerique", item)
    suite = {prompt: "5 · 10 · 15 · ?"}
    assert guard.workshop_issue("Pose 5 bâtonnets dans la case des dizaines.", "tableau_du", suite)
    assert guard.workshop_issue("Recule de 5.", "fagots", suite)
    assert guard.workshop_issue("Avance de 2.", "droite_numerique", suite)
    assert_nil guard.workshop_issue("Avance de 5 à chaque fois.", "droite_numerique", suite)
  end

  test "an image sequence should not be disclosed by naming the first or last object" do
    item = { scene: { order: " · ", pictures: [["chaise", "🪑"], ["porte", "🚪"]] } }
    assert Ci::LanguageCheck.workshop_issue("D’abord, touche la chaise.", "ordonner_images", item)
    assert_nil Ci::LanguageCheck.workshop_issue("Quelle image vient en premier ?", "frise_recit", item)
  end

  test "mixed cards are described explicitly without claiming one shared feature" do
    item = { scene: { type: "tiles", labels: %w[🔴 🟦 🔵 🟥] } }
    assert_equal "rond rouge, carré bleu, rond bleu, carré rouge", Ci::LanguageCheck.describe(Ci::LanguageCheck.cards(item))
    assert Ci::LanguageCheck.check("Elles sont toutes rondes.", "pensee", item, nil)
    assert Ci::LanguageCheck.check("Ils sont tous des carrés.", "pensee", item, nil)
    assert_nil Ci::LanguageCheck.check("Touche les cartes qui sont rondes.", "pensee", item, nil)
    assert_nil Ci::LanguageCheck.check("Elles sont toutes rouges.", "pensee", { scene: { type: :tiles, labels: %w[🔴 🟥] } }, nil)
  end

  test "letter sequences must match the exercise and an available syllable breakdown" do
    item = { audio: "balai, ananas, bateau", scene: { counter: "syllabe" } }
    %w[ta-balai ta-na-nas b-a-t-a-o ba-l-ai].each do |bad|
      assert Ci::LanguageCheck.check("Redis #{bad}.", "lecture", item, nil)
    end
    %w[ba-lai a-na-nas ba-teau].each do |good|
      assert_nil Ci::LanguageCheck.check("Peux-tu le redire ? Dis-moi #{good}.", "lecture", item, nil)
    end
  end

  test "a card sorting task cannot become a syllable task" do
    assert Ci::LanguageCheck.check("Prends celle qui dit « ma ».", "pensee", {}, nil)
    assert Ci::LanguageCheck.check("Les tissus qui finissent par « o ».", "pensee", {}, nil)
    assert_nil Ci::LanguageCheck.check("Rapproche les deux cartes qui ont la même forme.", "pensee", {}, nil)
  end
end
