# frozen_string_literal: true

# Gestes du coach, d'après les contrats d'interaction de PC01 à PC12.
# Seuls les supports déjà visibles peuvent être transmis. Les résultats des
# manipulations restent dans l'exercice et les verdicts dans Ci::Answer.
class Ci::PenseeTools
  def self.options(task)
    new(task).options
  end

  def initialize(task)
    @item = task.fetch(:item)
    @unit = task.dig(:unit, :code)
    @steps = [task.dig(:skill, :method), task.dig(:skill, :principle)].compact
    @scene = @item[:scene] || {}
  end

  def options
    return [] unless @item[:ui] == "pensee"

    case @scene[:type]
    when "detail"
      data = @scene.slice(:objects, :marks, :moved)
      [tool(:afficher_cadre_comparaison, "La loupe", "Agrandis une image, puis l’autre. Cherche le petit détail.", data),
       tool(:permuter_vues, "Le détail voyage", "Suis le soleil quand il change de panier.", {})]
    when "compare"
      data = @scene.slice(:marks, :widths)
      [tool(:afficher_cadre_comparaison, "Un détail à la fois", "Cache le dessin ou regarde sa taille.", data),
       tool(:basculer_camera_vue_entiere, "La bonne vue", "Passe du gros plan à la vue entière.", data)]
    when "align"
      # Si les bouts sont cachés, la longueur réelle n'est jamais reconstituée.
      data = @scene.slice(:lengths)
      [tool(:afficher_butee_alignement, "Le même départ", "Fais partir chaque bande du même trait.", data),
       tool(:basculer_camera_vue_entiere, "Les deux bouts", "Cherche les deux bouts de chaque bande.", data)]
    when "tiles"
      cards = @scene[:labels] || @item.fetch(:options).sort
      if @unit == "PC10"
        [tool(:valider_deux_gouts, "À chacun son goût", "Donne sa carte préférée à chaque personne.", { cards: cards }),
         tool(:separer_gout_et_essai, "J’écoute ou je teste ?", "Essaie avec Lila. Quand faut-il écouter ou faire un essai ?", {})]
      elsif @scene[:multi]
        [tool(:trier_par_famille, "Mes deux paniers", "Rassemble les cartes qui vont ensemble.", { cards: cards }),
         tool(:surligner_critere_commun, "Deux cartes côte à côte", "Choisis deux cartes. Que vois-tu sur les deux ?", { cards: cards })]
      else
        [tool(:comparer_deux_regles, "Deux règles", "Vérifie les deux règles pour chaque carte.", { cards: cards }),
         tool(:montrer_fente_regle_unique, "La machine à cartes", "Fais passer une carte dans deux autres machines.", {})]
      end
    when "evidence"
      picture = { shot: @scene.fetch(:shot) }
      [tool(:encadrer_fait_visible, "La photo", "Montre ce que tu vois sur la photo.", picture),
       if @scene[:film]
         tool(:rejouer_film_3_temps, "Avant, pendant, après", "Cherche le geste qui a déplacé le livre.", {})
       else
         tool(:separer_photo_et_bulles, "Deux histoires", "Écoute deux histoires pour une seule photo.", {})
       end]
    when "hidden"
      [tool(:rappeler_objet_unique, "Un seul objet", "Essaie de placer l’objet à un endroit, puis à l’autre.", @scene.slice(:covers, :icon)),
       tool(:surligner_zone_encore_cachee, "Ce qui reste caché", "Compare les deux cachettes sans les ouvrir.", @scene.slice(:covers, :cells))]
    when "look"
      [tool(:comparer_vue_utile_vs_inutile, "Changer de vue", "Agrandis un côté, puis découvre tout le panier.", {}),
       tool(:surligner_zone_encore_cachee, "Un côté caché", "Repère la partie cachée.", { covers: %w[◀ ▶], cells: %w[∅ 🔒] })]
    when "witness"
      [tool(:tracer_ligne_de_vue, "Le chemin du regard", "Suis chaque regard. Les briques peuvent le bloquer.", @scene.slice(:actors, :wall, :icon)),
       tool(:comparer_positions_temoins, "Un mur qui bouge", "Bouge le mur, puis regarde ce qui change.", {})]
    when "track"
      [tool(:verrouiller_drapeau_prevision, "Mon idée et mon observation", "Place le drapeau puis marque où tu as vu l’objet s’arrêter.", @scene.slice(:markers, :flag)),
       tool(:surligner_point_arret, "Un autre trajet", "Suis la voiture sur un autre trajet.", {})]
    when "pairs", "extra"
      pairs = @scene[:type] == "pairs" ? @scene.fetch(:rows) : [@scene.fetch(:rows)]
      [tool(:surligner_badges_differences, "Qu’est-ce qui change ?", "Compare les deux essais de chaque paire.", { pairs: pairs }),
       tool(:afficher_badges_conditions, "Pareil ou changé ?", "Note ce qui change sur un autre exemple.", {})]
    when "test"
      [tool(:afficher_cadre_portee, "Un seul ou tous ?", "Essaie de faire bouger une feuille et un caillou.", {}),
       tool(:reviser_hypothese, "Je garde ou je change ?", "Donne ton idée puis fais un autre essai.", {})]
    when "tests"
      test_tools
    else
      []
    end
  end

  private

  def test_tools
    data = { cards: @scene.fetch(:labels), tests: @scene.fetch(:tests) }
    recorder = tool(:noter_mes_essais, "Mon carnet d’essais", "Note ce que tu vois pour chaque objet.", data)
    case @unit
    when "PC10"
      [tool(:separer_gout_et_essai, "J’écoute ou je teste ?", "Écoute le choix de Lila, puis fais un essai.", {}), recorder]
    when "PC11"
      [tool(:tester_contrainte_1, "Le vent et les pinces", "Essaie plusieurs façons de retenir des cartes.", {}), recorder]
    when "PC12"
      if @scene[:mode] == "checks"
        [tool(:surligner_but_1_et_2, "Deux choses à vérifier", "Vérifie deux choses pour chaque place.", data),
         tool(:tester_contrainte_2, "Trouver une place", "Déplace le pot pour laisser passer le train.", {})]
      else
        [tool(:surligner_indice_decision, "Avant de choisir", "Choisis d’abord, puis note ce que tu vois.", data),
         tool(:reviser_hypothese, "Je garde ou je change ?", "Vérifie ton idée sur un autre exemple.", {})]
      end
    else
      []
    end
  end

  def tool(name, title, description, data)
    { name: name.to_s, title: title, description: description, data: data.merge(steps: @steps) }
  end
end
