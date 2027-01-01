# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # The picture follows the nouns in this edition. A token can always be
      # drawn without a network request when an object has no illustration.
      module Objects
        NAMES = {
          "chat" => "chat-uni-ouverts", "vélo" => "velo", "tambour" => "tambour", "poisson" => "poisson",
          "feuille" => "feuille", "nuage" => "nuage", "lune" => "lune", "maison" => "maison",
          "soleil" => "soleil", "fleur" => "fleur", "ballon" => "ballon",
          "banane" => "banane", "mangue" => "mangue", "tomate" => "tomate", "orange" => "orange",
          "bille" => "bille", "perle" => "perle", "cauri" => "cauri", "bouton" => "bouton",
          "œuf" => "oeuf", "oiseau" => "oiseau-bleu", "noix" => :walnut, "livre" => "livre", "cahier" => "cahier",
          "crayon" => "crayon", "graine" => "graine", "craie" => "craie", "chaussette" => "chaussette",
          "seau" => "seau", "verre de jus" => "verre-plein", "sac de riz" => "sac-riz",
          "sandale" => "sandale", "cuillère" => "cuillere", "panier" => "panier", "bol" => "bol"
        }.freeze
        PLURALS = { "oiseaux" => "oiseau", "seaux" => "seau", "sacs de riz" => "sac de riz",
          "verres de jus" => "verre de jus" }.freeze
        FORMS = NAMES.merge(PLURALS.transform_values { |word| NAMES.fetch(word) },
          NAMES.except(*PLURALS.values, "noix").transform_keys { |word| "#{word}s" }).freeze
        PATTERN = /(?<!\p{L})#{Regexp.union(FORMS.keys)}(?!\p{L})/

        def self.images(text)
          text.downcase.scan(PATTERN).map { |word| FORMS.fetch(word) }
            .uniq.select { |key| Illustrations::Drawing.available?(key) }
        end
      end
    end
  end
end
