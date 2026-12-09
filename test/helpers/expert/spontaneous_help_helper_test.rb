require "test_helper"

class Expert::SpontaneousHelpHelperTest < ActionView::TestCase
  include Expert::SpontaneousHelpHelper

  test "un indice conserve la consigne et toutes les lignes du dernier geste" do
    result = situation(<<~PROMPT)
      MODE_INTERVENTION : INDICE (aide n°2)
      CONSIGNE REÇUE PAR L'ENFANT : Pose la graine sous le bol.
      SCÈNE ET ÉTAT ACTUEL VÉRIFIÉ PAR L’APPLICATION : Scène (exercice_initial — N01) : Un bol et une graine.
      DERNIER GESTE OBSERVÉ DE L’ENFANT : L’enfant déplace la graine.
      Il la dépose à côté du bol.
      RÉSULTAT VÉRIFIÉ PAR L’APPLICATION : non_valide
    PROMPT

    assert_equal "Aide n°2", result[:intervention]
    assert_equal "Pose la graine sous le bol.", result[:instruction]
    assert_equal "Un bol et une graine.", result[:scene]
    assert_equal "L’enfant déplace la graine.\nIl la dépose à côté du bol.", result[:gesture]
    assert_nil result[:narrative]
  end

  test "la synthèse affiche le geste réussi et la consigne de la tâche réussie" do
    result = situation(<<~PROMPT)
      MODE_INTERVENTION : SYNTHESE
      CONSIGNE DE LA TÂCHE RÉUSSIE : Pose la graine devant le bol.
      DERNIER GESTE RÉUSSI DE L’ENFANT : L’enfant place la graine devant le bol.
      HISTORIQUE DES AIDES ET RÉACTIONS QUI VIENNENT DE SE PRODUIRE :
        1. Un premier essai.
    PROMPT

    assert_equal "Synthèse après réussite", result[:intervention]
    assert_equal "Pose la graine devant le bol.", result[:instruction]
    assert_equal "L’enfant place la graine devant le bol.", result[:gesture]
  end

  test "la clôture distingue la consigne initiale de la dernière scène observée" do
    result = situation(<<~PROMPT)
      MODE_INTERVENTION : CLOTURE_BLOCAGE
      CONSIGNE INITIALE : Touche la chèvre.
      DERNIÈRE SCÈNE OBSERVÉE (verification_neuve) : Scène (verification_neuve — N01) : Deux enfants devant un banc.
      DERNIER GESTE OBSERVÉ DE L’ENFANT : L’enfant touche le banc.
    PROMPT

    assert result[:initial_instruction]
    assert_equal "Touche la chèvre.", result[:instruction]
    assert_equal "Deux enfants devant un banc.", result[:scene]
    assert_equal "L’enfant touche le banc.", result[:gesture]
    assert_equal "Fin de séance après blocage", result[:intervention]
  end

  test "une ancienne situation libre reste lisible et une observation absente reste absente" do
    result = situation("L’enfant touche le côté du bol.")
    assert_equal "L’enfant touche le côté du bol.", result[:narrative]
    assert_equal "Consigne de l’exercice", result[:instruction]
    assert_nil result[:gesture]

    empty = situation(nil)
    assert_nil empty[:narrative]
    assert_nil empty[:gesture]
    assert_not_includes empty.values, "Intervention à révéler"
  end

  private

  def situation(prompt)
    spontaneous_situation(
      "exercise" => { "prompt_text" => "Consigne de l’exercice" },
      "example" => { "user_prompt" => prompt, "target_message_enfant" => "Intervention à révéler" }
    )
  end
end
