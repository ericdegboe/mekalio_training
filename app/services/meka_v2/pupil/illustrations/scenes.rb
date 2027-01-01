# frozen_string_literal: true

module MekaV2
  module Pupil
    module Illustrations
      class Scenes
        include Drawing

        EVENTS = {
          "Le bateau flotte." => "bateau-flotte", "Le bateau est au fond." => "bateau-au-fond",
          "Il fait beau." => "beau-temps", "Il pleut." => "pluie-tombe",
          "Dans le but." => "ballon-dans-le-but", "À côté du but." => "ballon-a-cote-du-but",
          "On voit seulement la terre." => "pot-terre-sans-pousse", "Une pousse sort de terre." => "pot-avec-pousse",
          "Sous le banc." => "poule-sous-banc", "Sur le banc." => "poule-sur-banc",
          "Une banane." => "banane", "Une mangue." => "mangue"
        }.freeze
        STATES = {
          "La bouteille vide" => "bouteille",
          "La poule sur la chaise" => "poule-sur-chaise", "La poule sous la chaise" => "poule-sous-chaise",
          "L’ardoise vide" => "ardoise", "Le tableau vide" => "tableau-vide",
          "Le verre vide" => "verre-vide", "Le verre plein" => "verre-plein",
          "Le sac fermé" => "sac-ferme", "Le sac ouvert" => "sac-ouvert",
          "La fenêtre ouverte" => "fenetre-ouverte", "La fenêtre fermée" => "fenetre-fermee",
          "La boîte ouverte" => "boite-ouverte", "La boîte fermée" => "boite-fermee"
        }.freeze
        CLOSED = {
          ["Armoire", "Portes fermées"] => "armoire-fermee", ["Boîte", "Boîte fermée"] => "boite-fermee",
          ["Panier", "Panier fermé"] => "panier-ferme", ["Marmite", "Couvercle en place"] => "marmite-fermee",
          ["Sac", "Sac fermé"] => "sac-ferme", ["Cour", "Un grand mur"] => "mur-cache-la-cour"
        }.freeze

        def event(text) = single(EVENTS[text])

        def moment(text)
          case text
          when "La porte fermée" then frame(layer(:doorway), layer(:door, 45, 22, 70, 116))
          when "La porte ouverte" then frame(layer(:doorway), layer(:door, 7, 19, 39, 120, effect: :open))
          when "La bouteille pleine" then frame(layer("bouteille"), layer(:water))
          when "Le chat sur le banc", "Le chat sous le banc"
            y = text.include?("sous") ? 96 : 44
            frame(layer("banc", 0, 32, 160, 160), layer("chat-uni-ouverts", 46, y, 68, 68))
          when "Une maison au tableau" then frame(layer("tableau-vide"), layer(:chalk_house, 44, 47, 72, 56))
          when "Un arbre sur l’ardoise" then frame(layer("ardoise"), layer(:chalk_tree, 55, 73, 50, 44))
          when /\AUne (.+) seule\z/ then basket([$1])
          when /\AUne (.+) et un(?:e)? (.+)\z/ then basket([$1, $2])
          else single(STATES[text])
          end
        end

        def contents(place, text)
          cover = CLOSED[[place, text]]
          return single(cover) if cover

          item = Objects.noun(text)
          case place
          when "Armoire" then frame(layer("armoire-ouverte"), layer(item, 48, 41, 64, 56))
          when "Boîte" then frame(layer("boite-ouverte"), layer(item, 40, 20, 80, 68))
          when "Panier" then basket([item])
          when "Sac" then frame(layer("sac-ouvert"), layer(item, 40, 8, 80, 74))
          when "Cour" then frame(layer(:courtyard), layer(item, 25, 43, 110, 107))
          when "Marmite" then meal(text)
          end
        end

        def belonging(place, text)
          item = Objects.noun(text)
          case place
          when "Panier" then basket([item])
          when "Sac" then contents("Sac", text)
          when "Boîte" then contents("Boîte", text)
          when "Caisse" then frame(layer("caisse-bois", 4, 51, 152, 105), layer(item, 24, 16, 112, 110))
          when "Casier" then frame(layer(:cubby), layer(item, 21, 18, 118, 118))
          end
        end

        private

        def meal(text)
          case text
          when "De la soupe" then single("marmite-soupe")
          when "Du riz" then frame(layer("marmite-soupe"), layer(:rice, 21, 36, 118, 54))
          end
        end

        def basket(items)
          size = items.one? ? 106 : 78
          start = (160 - size * items.size) / 2
          fruit = items.map.with_index { |item, i| layer(item, start + size * i, 105 - size * 0.8, size, size) }
          frame(layer("panier-bas", 0, 27, 160, 160), *fruit)
        end
      end
    end
  end
end
