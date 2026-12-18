# frozen_string_literal: true

require "test_helper"

class Ci::ReadingCheckTest < ActiveSupport::TestCase
  def setup
    level = Ci::Lecture.units.find { |unit| unit[:code] == "L12" }
    @items = level.fetch(:skills).first(2).flat_map { |skill| skill[:items] }.index_by do |item|
      item.dig(:scene, :text).sub("___", item[:answer])
    end
  end

  def issue(word, text)
    Ci::ReadingCheck.check(text, @items.fetch(word))
  end

  test "valid recorded prompts, hints and complete answers for all fourteen words" do
    assert_equal 14, @items.size
    @items.each do |word, item|
      pair = item[:answer]
      letter = item.dig(:scene, :text).partition("___").last.first
      position = letter ? "La lettre qui suit le groupe est « #{letter} »." : "Le groupe est en fin de mot."
      sound = { "ou" => "de roue", "au" => "o", "eu" => "de feu", "om" => "on", "on" => "on" }.fetch(pair)
      explanation = "Le groupe « #{pair} » fait le son #{sound}. #{position} On lit « #{word} »."
      [item[:audio], item[:hint], explanation, "On complète avec « #{pair} ». Lis avec moi « #{word} »."].each do |text|
        assert_nil Ci::LanguageCheck.check(text, "lecture", item, nil), "#{word} — #{text}"
      end
      refute_nil issue(word, "La lettre juste après le groupe est x.")
    end
  end

  test "the word can be correct while the sound or letter sequence is wrong" do
    assert issue("paume", "Avec les deux lettres qui font le son « ou », on écrit « paume » avec « au ».")
    assert issue("paume", "Dis « pa-u-me ». On écrit « paume ».")
    assert issue("paume", "Dis « pa », « u », « me ». On écrit « paume ».")
    assert issue("paume", "Le son de « paume » est « ou ».")
    assert issue("jaune", "Écoute bien « jaune ». On lit « j », « a », « u », « e ».")
    assert issue("jaune", "Dans jaune, les lettres sont j a u e.")
    assert issue("poule", "Dans poule, le son entendu, c’est « o ».")
    assert issue("feu", "Le groupe eu fait le son de roue. Lis « feu ».")
    assert_nil issue("paume", "On écrit paume avec au, qui fait le son o : p a u m e.")
    assert_nil issue("jaune", "Jaune s’écrit « j », « a », « u », « n », « e ».")
    assert_nil issue("jaune", "Jaune s’écrit j-a-u-n-e.")
    assert_nil issue("roue", "Les lettres ou font le son /u/. Lis « roue ».")
    assert_nil issue("jeu", "J-eu : les deux lettres font le son /ø/.")
  end

  test "a valid general rule cannot excuse applying it to the wrong position" do
    assert issue("ballon", "Le mot à finir, c’est « ballon », et la lettre qui vient juste après le son est b. Devant b, le son on s’écrit om : donc on écrit « on ».")
    assert issue("bombe", "Le son entendu dans « bombe », c’est « on ». Regarde la lettre juste après : c’est « m », donc on écrit « om ».")
    assert issue("pompe", "Le son entendu, c'est « on », et la lettre qui vient après est b. On écrit pompe.")
    assert issue("savon", "Après le groupe « on », il y a un « p ». On lit savon.")
    assert issue("salon", "On écrit « om ». Lis « salon ».")
    assert issue("salon", "Le son on est suivi d’un b.")
    assert issue("ballon", "Bravo, le son on s'écrit bien om dans ballon. Retiens : devant b ou p, on écrit om.")
    assert issue("ballon", "Ballon finit par om.")
    assert issue("ballon", "Bravo, tu as écrit « on » dans « ballon » ! Retiens : dans ce mot, on écrit « on », jamais « o » ou « o » collé.")
    assert issue("ballon", "Le mot attend sa dernière lettre.")
    assert_nil issue("ballon", "Bravo, ballon finit par on.")
    assert issue("ballon", "Après « on », il y a la lettre b.")
    assert issue("ombre", "Le groupe est en fin de mot. Lis ombre.")
    assert issue("tombe", "Dans tombe, il n’y a pas de lettre après le groupe.")
    assert_nil issue("savon", "Devant b ou p, le son on s’écrit om. Ici, le groupe est à la fin du mot savon.")
    assert_nil issue("ballon", "Regarde si la lettre qui suit est b ou p.")
    assert_nil issue("ballon", "Quelle lettre vient après le trou, b ou p ?")
    assert_nil issue("ombre", "Le son on est suivi d’un b. Devant b, on écrit om. Lis ombre.")
    assert_nil issue("pompe", "Le son entendu, c’est « on », et la lettre qui vient après est « p ». Devant « p », ce son s’écrit « om », donc on écrit « pompe ».")
    assert_nil issue("tombe", "Devant b, le son on s’écrit om. Lis tombe.")
  end

  test "the language guard delegates to the reading guard only for these words" do
    text = "Écoute le son ou. On lit « jaune »."
    assert Ci::LanguageCheck.check(text, "lecture", @items.fetch("jaune"), nil)
    assert_nil Ci::LanguageCheck.check(text, "maths", @items.fetch("jaune"), nil)
    assert_nil Ci::ReadingCheck.check(text, { answer: "au", scene: { text: "Je vais ___ marché." } })
    assert_nil Ci::ReadingCheck.check(text, { answer: "au" })
    assert_nil Ci::ReadingCheck.check(text, {})
  end
end
