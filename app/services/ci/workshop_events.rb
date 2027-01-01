# frozen_string_literal: true

# Only the names below may enter the child's history or a later model prompt.
# The selected tool (including its mode) comes from the stored intervention.
class Ci::WorkshopEvents
  MATHS = {
    "repere_mobile" => %w[placer_ballon],
    "mots_position" => %w[placer_ballon],
    "cartes_formes" => %w[rotation autre_forme],
    "tri" => %w[classer],
    "rythme" => %w[ecouter_motif poursuivre],
    "motif_sonore" => %w[ecouter_motif poursuivre],
    "duos" => %w[donner],
    "collections" => %w[ajouter retirer espacer],
    "boite_cinq" => %w[case_mangue],
    "boite_dix" => %w[case_mangue placer_mangue compter_mangue reponse_reste],
    "doigts" => %w[doigt],
    "droite_numerique" => %w[reculer taille_pas avancer],
    "serie_progressive" => %w[mini_calcul],
    "deux_paniers" => %w[ajouter retirer changer_panier],
    "fagots" => %w[ajouter retirer grouper],
    "tableau_du" => %w[ajouter retirer],
    "diagramme_barres" => %w[ajouter retirer],
    "petit_probleme" => %w[ecouter_histoire choix_histoire],
    "empreintes" => %w[solide],
    "calque" => %w[case_calque],
    "quadrillage" => %w[fleche],
    "reglette" => %w[ajouter retirer],
    "balance" => %w[ajouter retirer],
    "verres" => %w[verser],
    "semaine" => %w[jour ecouter_jour],
    "monnaie" => %w[piece]
  }.freeze
  CHALLENGES = {
    "length" => "reglette", "weight" => "balance", "water" => "verres",
    "days" => "semaine", "money" => "monnaie", "trace" => "quadrillage", "stamp" => "empreintes"
  }.freeze
  READING = {
    "ecoute_lente" => %w[reecouter],
    "livre_images" => %w[reecouter orienter_livre suivre_sens_ligne],
    "frise_recit" => %w[reecouter reecouter_etape toucher_phrase_preuve],
    "bande_syllabes" => %w[reecouter poser_barrette_mot poser_jeton_syllabe retirer_marque],
    "rythme_temoin" => %w[reecouter suivre_exemple],
    "suivre_ligne" => %w[toucher_mot_preuve],
    "cartes_lettres_sons" => %w[observer_lettre masquer_lettre comparer_casse observer_carte],
    "surligner_syllabes" => %w[fusionner],
    "ordonner_images" => %w[reecouter placer_image retirer_carte],
    "rail_fusion" => %w[reecouter poser_lettre retirer_carte choisir_syllabe fusionner],
    "phrase_a_trous" => %w[reecouter ordonner_etiquettes retirer_carte placer_etiquette]
  }.freeze
  CRITICAL_THINKING = {
    "afficher_cadre_comparaison" => %w[agrandir_vue voir_instant choisir_vue],
    "permuter_vues" => %w[deplacer_signe],
    "basculer_camera_vue_entiere" => %w[aligner_bande choisir_vue],
    "afficher_butee_alignement" => %w[aligner_bande reprendre_alignement],
    "trier_par_famille" => %w[ranger_carte],
    "surligner_critere_commun" => %w[rapprocher_carte],
    "comparer_deux_regles" => %w[ecouter_critere noter_observation],
    "montrer_fente_regle_unique" => %w[essayer_machine],
    "encadrer_fait_visible" => %w[encadrer_detail],
    "rejouer_film_3_temps" => %w[instant_film],
    "separer_photo_et_bulles" => %w[histoire],
    "rappeler_objet_unique" => %w[supposer_cachette],
    "surligner_zone_encore_cachee" => %w[observer_cachette],
    "comparer_vue_utile_vs_inutile" => %w[observer_vue],
    "tracer_ligne_de_vue" => %w[suivre_regard],
    "comparer_positions_temoins" => %w[suivre_regard deplacer_mur],
    "verrouiller_drapeau_prevision" => %w[placer_fanion indiquer_arret],
    "surligner_point_arret" => %w[suivre_trajet],
    "surligner_badges_differences" => %w[marquer_changement choisir_paire],
    "afficher_badges_conditions" => %w[badge_condition],
    "afficher_cadre_portee" => %w[essayer_vent],
    "reviser_hypothese" => %w[mon_idee essayer_vent revision_idee],
    "separer_gout_et_essai" => %w[distinguer_gout],
    "valider_deux_gouts" => %w[choisir_personne attribuer_gout],
    "tester_contrainte_1" => %w[attacher_carte tester_attaches],
    "tester_contrainte_2" => %w[placer_pot verifier_place],
    "surligner_indice_decision" => %w[idee_initiale ecouter_critere noter_observation],
    "surligner_but_1_et_2" => %w[ecouter_critere noter_observation],
    "noter_mes_essais" => %w[ecouter_critere noter_observation]
  }.freeze

  def self.allowed?(subject, selected, action)
    name = selected.fetch("name")
    reveal = selected["reveal"] == true
    case subject
    when "maths"
      mode = selected.dig("data", "mode")
      name = CHALLENGES[mode] if name == "petit_defi"
      return false unless MATHS.key?(name)
      return false if %w[placer_mangue compter_mangue reponse_reste].include?(action) && mode != "bridge"
      action == "recommencer" || MATHS[name].include?(action)
    when "lecture"
      return false unless READING.key?(name)
      (reveal && action == "suivre_modele") || READING[name].include?(action)
    when "pensee"
      return false unless CRITICAL_THINKING.key?(name)
      return true if action == "reecouter_consigne"
      return %w[revoir_solution expliquer_solution].include?(action) if reveal
      CRITICAL_THINKING[name].include?(action)
    else
      false
    end
  end
end
