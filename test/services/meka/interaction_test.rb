# frozen_string_literal: true

require "test_helper"

class Meka::InteractionTest < ActiveSupport::TestCase
  def exercise(mode = "saisie_clavier", subject: "MATH", scene: "", prompt: "", expected: "", **fields)
    Meka::Interaction.new({
      "code" => "CE2-#{subject}-00-PRAC-00", "modalite_app" => mode,
      "scene" => scene, "consigne" => prompt, "reponse" => expected
    }.merge(fields.transform_keys(&:to_s)))
  end

  test "exact quantities allow an optional displayed unit and do not evaluate expressions" do
    number = exercise(scene: "Une corde de 1 000 m est prolongée de 250 m et demi.", expected: "1250,5 m")
    assert_equal({ kind: "number", unit: "m" }, number.public_spec)
    ["1250.5", "1 250,50 m", "1\u202f250,50", "2501/2", "2501 / 2 m"].each do |text|
      assert_equal "correct", number.grade("text" => text)
    end
    assert_equal "incorrect", number.grade("text" => "1250,5000000001")
    ["1250,5 km", "1250,5 m²"].each { |text| assert_equal "incorrect", number.grade("text" => text) }
    ["1250,5 M", "1250,5 m et 2", "1/0", "0/00", "10+5", "20 40",
      "1e3", "1,4.5", "9" * 81, "NaN", "=", ")", nil, 1250, ["1250,5"]].each do |text|
      assert_raises(ArgumentError) { number.grade("text" => text) }
    end
    assert_raises(ArgumentError) { number.grade("text" => "1250,5", "correct" => true) }
    assert_raises(ArgumentError) { number.grade(nil) }
  end

  test "the required representation can restrict mathematically equivalent answers" do
    ["Quel est le chiffre des dixièmes ?", "Quel chiffre occupe le rang des dizaines ?"].each do |prompt|
      digit = exercise(prompt: prompt, expected: "7")
      assert_equal "correct", digit.grade("text" => "7")
      %w[14/2 07 7,0 +7].each { |text| assert_equal "incorrect", digit.grade("text" => text) }
    end
    fraction = exercise(expected: "5/7")
    assert_equal "correct", fraction.grade("text" => "15/21")
    assert_equal "incorrect", fraction.grade("text" => "0.7142857142857143")
    as_fraction = exercise(prompt: "Quelle fraction reste-t-il ?", expected: "1/2")
    assert_equal "incorrect", as_fraction.grade("text" => "0,5")
    assert_equal "correct", as_fraction.grade("text" => "4/8")
    reduced = exercise(prompt: "Donne la fraction simplifiée.", expected: "5/7")
    assert_equal "incorrect", reduced.grade("text" => "15/21")
    assert_equal "correct", reduced.grade("text" => "5 / 7")
    decimal = exercise(prompt: "Écris avec une virgule.", expected: "8,5")
    assert_equal "incorrect", decimal.grade("text" => "17/2")
    assert_equal "correct", decimal.grade("text" => "8,50")
    assert_equal "correct", exercise(prompt: "Écris en chiffres.", expected: "5,2").grade("text" => "5,2")
    assert_equal "correct", exercise(expected: "−3").grade("text" => "-3")
    assert_equal "correct", exercise(expected: "108250030").grade("text" => "108 250 030")
  end

  test "a hidden unit, a complex answer or an invalid denominator requires review" do
    ["5 cm", "4 reste 2", "1/0", "4 rouge", "3 cm et 2 kg"].each do |target|
      item = exercise(scene: "Information privée", scene_visible: "Un dessin rouge.", expected: target)
      assert_equal({ kind: "text", manual: true }, item.public_spec)
      assert_equal "review", item.grade("text" => target)
    end
    assert_equal "number", exercise(scene: "Un sac contient des billes.", expected: "14 billes").public_spec[:kind]
    assert_equal "number", exercise(prompt: "Combien y en a-t-il ?", expected: "29").public_spec[:kind]
    assert_equal "review", exercise(prompt: "Justifie le résultat.", expected: "7").grade("text" => "7")
    inconsistent = exercise(scene: "La boîte pèse 240 g.", prompt: "Donne sa masse en kg.", expected: "240 g")
    assert_equal "review", inconsistent.grade("text" => "0,24 kg")
  end

  test "choices are drawn from the prompt and require a valid zero based integer" do
    comparison = exercise("clic_choix", scene: "16 □ 41", prompt: "Complète avec >, = ou <.", expected: "<")
    assert_equal [">", "=", "<"], comparison.public_spec[:options]
    assert_equal "correct", comparison.grade("choice" => 2)
    assert_equal "incorrect", comparison.grade("choice" => 0)
    [-1, 3, "2", 2.0, nil, true].each { |i| assert_raises(ArgumentError) { comparison.grade("choice" => i) } }
    assert_raises(ArgumentError) { comparison.grade("choice" => 2, "text" => "…") }
    missing = exercise("clic_choix", subject: "CT", prompt: "Clique sur le détail décisif.", expected: "dessin")
    assert_equal "text", missing.public_spec[:kind]
    assert_match(/écris/, missing.public_spec[:instruction])
    refute missing.public_spec.key?(:options)
  end

  test "mixed answers require a real choice and nonempty free text, always sent for review" do
    mixed = exercise("clic_choix", subject: "READ", options: %w[rouge vert], expected: "vert",
      prompt: "Choisis la couleur puis explique.")
    assert mixed.public_spec[:explain]
    assert_equal "review", mixed.grade("choice" => 1, "text" => "Le feu est vert.")
    assert_raises(ArgumentError) { mixed.grade("choice" => 1) }
    assert_raises(ArgumentError) { mixed.grade("choice" => 3, "text" => "Mon choix") }
    ["", " \n\t", "\u00a0\u200b", "\u0000", "A" * 1201, false, 1].each do |value|
      assert_raises(ArgumentError) { mixed.grade("choice" => 1, "text" => value) }
    end
  end

  test "order uses each index once even for identical labels and checks consistency" do
    order = exercise("ordre_cartes", subject: "READ", options: %w[la sol la], ordre: %w[la la sol])
    assert_equal "correct", order.grade("order" => [2, 0, 1])
    assert_equal "incorrect", order.grade("order" => [0, 1, 2])
    [[0, 0, 1], [0, 2], [0, 2, 1, 3], [0, 2, -1], [true, 2, 1], "la la sol"].each do |indices|
      assert_raises(ArgumentError) { order.grade("order" => indices) }
    end
    assert_equal "text", exercise("ordre_cartes", options: %w[la sol], ordre: %w[la si]).public_spec[:kind]
    cards = { scene: "Cartes · 20 • 9 • 13", prompt: "Range du plus grand au plus petit." }
    numeric = exercise("ordre_cartes", **cards, expected: "20 • 13 • 9")
    assert_equal "correct", numeric.grade("order" => [0, 2, 1])
    assert_equal "text", exercise("ordre_cartes", **cards, expected: "20 • 9 • 13").public_spec[:kind]
  end

  test "selection offsets refer to visible Unicode codepoints and cannot split grapheme clusters" do
    passage = exercise("clic_zone_texte", subject: "READ", scene: "secret", scene_visible: "🌴 e\u0301pi", expected: "e\u0301pi")
    assert_equal "correct", passage.grade("start" => 2, "end" => 6)
    assert_equal "incorrect", passage.grade("start" => 0, "end" => 1)
    [[2, 3], [-1, 1], [0, 7], [1, 2], [1, 1], [3, 6], ["0", 2]].each do |first, last|
      assert_raises(ArgumentError) { passage.grade("start" => first, "end" => last) }
    end
    partial = exercise("clic_zone_texte", subject: "READ", scene: "Les fleurs", expected: "Exemple parmi plusieurs.")
    assert_equal [[0, 3], [4, 10]], partial.public_spec[:ranges]
    assert_raises(ArgumentError) { partial.grade("start" => 4, "end" => 8, "text" => "Un seul mot") }
    assert_equal "review", partial.grade("start" => 4, "end" => 10, "text" => "Ce sont les fleurs.")
    assert_raises(ArgumentError) { partial.grade("start" => 4, "end" => 10) }
  end

  test "both apostrophes expose the noun, single-word clicks cannot submit a longer span" do
    ["'", "’"].each do |apostrophe|
      scene = "L#{apostrophe}arbre tombe."
      word = exercise("clic_zone_texte", subject: "READ", scene: scene, prompt: "Choisis le mot arbre.", expected: "arbre")
      assert_equal "word", word.public_spec[:selection]
      assert_equal [[0, 1], [2, 7], [8, 13]], word.public_spec[:ranges]
      assert_equal "correct", word.grade("start" => 2, "end" => 7)
      assert_raises(ArgumentError) { word.grade("start" => 0, "end" => 7) }
      phrase = exercise("clic_zone_texte", subject: "READ", scene: scene, prompt: "Choisis le groupe sujet.",
        expected: scene[0...7])
      assert_equal "range", phrase.public_spec[:selection]
      assert_equal "correct", phrase.grade("start" => 0, "end" => 7)
    end
  end

  test "a word exemplifying a sound does not prove uniqueness" do
    word = exercise("clic_zone_texte", subject: "READ", scene: "Lou joue.",
      prompt: "Sélectionne un mot avec le son « ou ».", expected: "joue")
    assert_equal "word", word.public_spec[:selection]
    assert_equal "review", word.grade("start" => 0, "end" => 3)
    assert_equal "review", word.grade("start" => 4, "end" => 8)
    assert_raises(ArgumentError) { word.grade("start" => 1, "end" => 3) }
    refute_includes word.public_spec.to_s, "joue"
  end

  test "a missing physical interaction always has a usable text fallback" do
    item = exercise(subject: "CT", prompt: "Utilise les cartes pour rejouer la scène.", expected: "Deux")
    assert_match(/décris/, item.public_spec[:instruction])
    assert_equal "review", item.grade("text" => "Je retourne les deux cartes.")
  end

  test "a widget selects only visible items, without giving away future steps" do
    cards = { subject: "CT", scene: "Cartes du jeu. 1 chat sur fond bleu · 2 chat sur fond gris.",
      expected: "Justification privée" }
    widget = exercise("manipulation_widget", **cards)
    assert_equal ["1 chat sur fond bleu", "2 chat sur fond gris"], widget.public_spec[:options]
    assert_equal "review", widget.grade("selected" => [0], "text" => "Le fond est bleu.")
    [[], [0, 0], [2], [-1]].each do |selection|
      assert_raises(ArgumentError) { widget.grade("selected" => selection, "text" => "Bleu") }
    end
    [{ etapes: [{}, {}] }, { scene_visible: "" }, { masquer_apres_lecture: true }].each do |extra|
      concealed = exercise("manipulation_widget", **cards, **extra)
      assert_equal "text", concealed.public_spec[:kind]
      refute concealed.public_spec.key?(:options)
      assert_equal "review", concealed.grade("text" => "Je ne sais pas.")
    end
  end
end
