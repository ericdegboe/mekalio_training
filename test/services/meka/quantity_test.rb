# frozen_string_literal: true

require "test_helper"

class Meka::QuantityTest < ActiveSupport::TestCase
  def answer(expected, question, scene = "")
    Meka::Interaction::Quantity.build(expected, scene, question)
  end

  test "calendar answers check day and month without rational equivalence" do
    { "14/02" => %w[7 14/3 7/1 28/04], "11/10" => %w[1,1], "20/12" => %w[5/3 10/6],
      "07/03" => %w[14/06], "18/01" => %w[18] }.each do |target, wrong|
      date = answer(target, "Quelle date marque la fin du trajet ?")
      assert_equal "date", date.kind
      assert_nil date.unit
      assert date.matches?(target)
      wrong.each { |candidate| refute date.matches?(candidate), candidate }
      assert_raises(ArgumentError) { date.matches?("pas de date") }
    end
    date = answer("14/02", "Quelle date ?")
    assert date.matches?("14/2")
    assert date.matches?("14\u00a0/\u202f02")
    refute date.matches?("15 / 02")
    ["31/02", "22/20", "00/13", "1 4/02", "14//2", "14/0", "14 /"].each do |invalid|
      assert_raises(ArgumentError, invalid) { date.matches?(invalid) }
    end
    assert answer("29/02", "Écris au format JJ/MM.").matches?("29/02")
    %w[29/13 31/04 30/02 00/11 23/00 1,1].each { |target| assert_nil answer(target, "Quelle date ?") }
    assert_nil answer("14/02", "Complète.")
    assert_nil answer("11/10", "Complète.", "Calendrier de rentrée.")
    assert_equal "date", answer("15/12", "Quand arrivera-t-elle ?", "Départ : 11/12.").kind
    ["Quel jour finit le stage ?", "Quand se termine-t-il ?"].each do |question|
      date = answer("20/10", question, "Début le 12/10, durée de huit jours.")
      assert_equal "date", date.kind
      refute date.matches?("2")
    end
    assert answer("11/10", "Calcule.").matches?("1,1")
    assert answer("1/2", "Quelle fraction de l'année ?", "Calendrier de rentrée.").matches?("2/4")
    assert answer("17", "Combien de jours ?", "Départ le 28/01.").matches?("17")
  end

  test "the requested notation controls grading independently of the correction" do
    ["Réduis la fraction 4/8.", "Simplifie 4/8.", "Donne une fraction irréductible."].each do |prompt|
      reduced = answer("1/2", prompt)
      assert reduced.matches?("1 / 2")
      %w[4/8 2/4 0,5].each { |candidate| refute reduced.matches?(candidate) }
    end
    ["Écris 3/4 en écriture décimale.", "Exprime 3/4 sous forme d’un nombre décimal.", "Écris avec une virgule."].each do |prompt|
      decimal = answer("0,75", prompt)
      assert decimal.matches?("0.75")
      assert decimal.matches?("0,750")
      refute decimal.matches?("3/4")
    end
    assert answer("0,75", "Calcule.").matches?("3/4")
    as_fraction = answer("3/4", "Donne sous forme de fraction.")
    refute as_fraction.matches?("0,75")
    assert as_fraction.matches?("6/8")
    refute answer("3/4", "Écris sous forme fractionnaire.").matches?("0,75")
    exact = answer("6/8", "Donne la fraction sans simplifier.")
    refute exact.matches?("3/4")
    assert exact.matches?("6/8")
  end

  test "another fraction excludes the original but accepts other equal proportions" do
    alternative = answer("3/6", "Donne une autre fraction équivalente à 1/2.")
    %w[1/2 01/02 0,5 4/7].each { |candidate| refute alternative.matches?(candidate) }
    assert alternative.matches?("2/4")
    assert alternative.matches?("7/14")
    refute answer("3/6", "Trouve une autre fraction équivalente.", "1/2").matches?("1 / 2")
    refute answer("-3/6", "Donne une fraction équivalente différente de −1/2.").matches?("-1/2")
    assert_nil answer("3/6", "Donne une autre fraction équivalente.")
    assert_nil answer("3/6", "Donne une autre fraction équivalente à 2/3.")
  end

  test "a digit is not a padded integer or an equivalent decimal" do
    ["Donne le chiffre des centaines de 432.", "Indique le chiffre des dizaines.", "Quelle valeur apporte le chiffre du rang des unités ?"].each do |prompt|
      digit = answer("4", prompt)
      assert digit.matches?("4")
      %w[04 4,0 8/2 +4].each { |candidate| refute digit.matches?(candidate) }
    end
    integer = answer("528", "Écris en chiffres.")
    assert answer("400", "Quelle est la valeur du chiffre des centaines ?").matches?("400")
    refute integer.matches?("0528")
    refute integer.matches?("528,0")
    assert answer("3,25", "Écris en chiffres.").matches?("3.25")
    assert answer("0", "Écris en chiffres.").matches?("0")
  end

  test "the unit can be attached and supports common keyboard equivalents" do
    { "50 %" => ["50%", "50 %"], "12 cm" => ["12cm"], "25 cm²" => ["25cm2", "25 cm2"],
      "2 g/cm³" => ["2g/cm3"], "5 L" => ["5 l", "5l", "5 litres"], "8 mL" => ["8ml"] }.each do |target, examples|
      value = answer(target, "Donne la mesure en #{target.split.last}.")
      examples.each { |candidate| assert value.matches?(candidate), candidate }
    end
    mass = answer("0,24 kg", "Convertis 240 g en kg.")
    %w[240g 0,24g 240 0,24m²].each { |candidate| refute mass.matches?(candidate) }
    assert mass.matches?("0,24")
    assert_raises(ArgumentError) { mass.matches?("0,24 blabla") }
    assert_raises(ArgumentError) { mass.matches?("1/0 kg") }
    assert_nil answer("240 g", "Convertis 240 g en kg.")
  end

  test "only a publicly identified unit or counted noun is shown" do
    assert_equal "m", answer("40 m", "Quelle distance en mètres ?").unit
    assert_equal "min", answer("25 min", "Combien de minutes ?").unit
    assert_equal "%", answer("50 %", "Quel pourcentage ?").unit
    books = answer("1 livre", "Combien de livres restent ?")
    assert_equal "livres", books.unit
    assert books.matches?("1 livre")
    assert books.matches?("1 livres")
    refute books.matches?("1 m")
    assert_nil answer("3 cm", "Quelle hauteur ?", "Aire de 12 cm².")
    assert_nil answer("3 cm²", "Quelle aire ?", "Côté de 2 cm.")
    assert_nil answer("3 h", "Quelle durée ?", "Vitesse de 5 km/h.")
    assert_nil answer("3 L", "Quelle est l’aire ?")
    assert_nil answer("3 a", "Qui a raison ?")
    assert_nil answer("4 rouge", "Quelle couleur ?", "Un livre rouge.")
  end
end
