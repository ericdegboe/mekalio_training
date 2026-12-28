module MekaV2
  module Pupil
    module ArtDirection
      COLLECTIONS = {
        "mango" => "mangue", "orange" => "orange", "marble" => "bille", "banana" => "banane",
        "cowrie" => "cauri", "notebook" => "cahier", "tomato" => "tomate", "chalk" => "craie"
      }.freeze
      STORIES = {
        "lune" => "lune", "fleur" => "fleur", "feuille" => "feuille", "mangue" => "mangue",
        "banane" => "banane", "bille" => "bille", "livre" => "livre", "bol" => "bol",
        "graine" => "graine", "cuillere" => "cuillere", "red" => "perle-rouge", "blue" => "perle-bleue",
        "oiseau" => "oiseau-bleu"
      }.freeze
      ACCESSORIES = {
        "bowl" => "bol", "spoon" => "cuillere", "basket" => "panier", "pencil" => "crayon"
      }.freeze
      OBJECTS = {
        "mangue" => "mangue", "orange" => "orange", "tomate" => "tomate", "banane" => "banane",
        "perle" => "perle", "bille" => "bille", "crayon" => "crayon", "livre" => "livre",
        "cahier" => "cahier", "chaussette" => "chaussette", "sandale" => "sandale", "panier" => "panier-bas",
        "ballon" => "ballon", "tambour" => "tambour", "vélo" => "velo", "sac" => "sac",
        "arbre" => "manguier-isole", "bleue" => "perle-bleue", "rouge" => "perle-rouge"
      }.freeze

      module_function

      def course(unit_code)
        file = SatinLibrary::ROOT.join("pupil_courses.json")
        return {} unless file.file?

        JSON.parse(file.read).fetch(unit_code, {}).transform_values do |placements|
          placements.select { |plan| plan["course_image"] || SatinLibrary.open.asset(plan.fetch("asset")) }
        end
      end

      def native_math(material)
        drawings = STORIES.map { |key, asset| whole("svg.story-art[data-art=\"#{key}\"]", asset) } +
          COLLECTIONS.merge(ACCESSORIES).map { |key, asset| whole("svg.mp-object[data-illustration=\"#{key}\"]", asset) }
        drawings.concat(math_objects)
        drawings.concat([
          whole("svg.calc-rim:not(.is-plate)", "panier-bas"),
          whole("svg.calc-sachet", "sachet", keep_children: [5, 6]),
          whole('.ci-object[aria-label^="œuf"] > svg:not(.star)', "oeuf"),
          whole('.ci-object[aria-label^="bouton"] > svg:not(.star)', "bouton"),
          whole('.ci-object[aria-label^="perle"] > svg:not(.star)', "perle"),
          whole('.ci-object[aria-label^="bâtonnet"] > svg:not(.star)', "batonnet"),
          whole('.ci-object[aria-label^="wagon"] > svg:not(.star)', "wagon-train"),
          whole('.ci-object[aria-label^="siège"] > svg:not(.star)', "siege-bus"),
          whole('.ci-object[aria-label^="enfant"] > svg:not(.star)', "portrait-13"),
          whole('.ci-object[aria-label^="sac"] > svg:not(.star)', "sac")
        ])
        material.dig("autonomy", "support_layout", "illustrations").to_h.values.uniq { |item| item.fetch("id") }.each do |item|
          key = item.fetch("id")
          asset = COLLECTIONS[key]
          next unless asset

          drawings << { board: "svg.items[data-item=\"#{key}\"]", selector: ":scope > g", asset: asset }
          drawings << { board: ".calc-items[data-item=\"#{key}\"] svg.calc-piece", selector: ":scope > g", asset: asset }
          if item["singular"].to_s.match?(/\A[\p{L} -]+\z/)
            drawings << { board: ".move-pieces button[aria-label^=\"#{item['singular']} \"] > svg",
              selector: ":scope > g", asset: asset }
          end
        end
        course_item = COLLECTIONS[material.dig("courseCard", "item")]
        drawings << { board: "svg.calc-piece", selector: ":scope > g", asset: course_item } if course_item
        drawings
      end

      def sealed(unit)
        return garden if unit.code == "CT-CE2-O01"
        if unit.code == "CT-CM1-O01"
          return [{ board: "svg.ci-upper-object", selector: ':scope > g:has(> rect[width="58"][height="76"])',
            asset: "badge-regle-muette" }]
        end
        return [] unless unit.subject == "MATH"
        return discovery_bags if unit.code == "M-CM2-G12"
        return probability_draws if unit.code == "M-CM2-G13"

        math_objects + [
          # Align the two wooden sticks with the axes of the individual
          # rods. The ties, tens labels and crossing strokes belong to
          # their parent groups and stay in front of the sticks.
          { board: "svg:is(.cp-course-art,.cp-figure)", selector: "g[data-packet] > g[data-rod]",
            asset: "baton-long", box: [-39, -0.5, 82, 82], rotate: -67.35 },
          { board: "svg:is(.cp-course-art,.cp-figure)", selector: "g[data-single] > g[data-rod]",
            asset: "batonnet", box: [-39, -3, 86, 86], rotate: -53.83 },
          { board: "svg.cp-course-art", selector: ":scope > g:has(> ellipse + ellipse):has(g[data-object])",
            asset: "assiette-ceramique", keep_from: 2, box: [-83, -65, 166, 130], stretch: true },
          { board: "svg.cp-course-art", selector: "g[data-sack]", asset: "sac-noue", keep_from: 6 },
          { board: "svg.cp-figure", selector: 'g[data-vessel="bouteille"]', asset: "bouteille",
            keep_matching: '[fill="url(#cp-eau)"], rect[fill="#fff7ce"], text', stretch: true },
          { board: "svg.cp-figure", selector: 'g[data-vessel="bassine"]', asset: "saladier-bleu-grand",
            box: [-113, -73, 226, 164], stretch: true },
          { board: "svg.cp-figure", selector: 'g[data-vessel="seau"]', asset: "seau",
            keep_matching: '[fill="url(#cp-eau)"], ellipse[fill="#74dbff"]', stretch: true },
          { board: "svg.cp-figure", selector: 'g[data-vessel="bidon"][data-fill="1"]', asset: "bidon-eau" },
          { board: "svg.cp-figure", selector: 'g[data-vessel="bidon"][data-fill="0"]', asset: "bidon-huile-vide" },
          { board: "svg.cp-figure", selector: 'g[data-vessel="pichet"]', asset: "pichet-1l", keep_labels: true },
          { board: "svg.cp-figure", selector: 'g[data-vessel="gobelet"]', asset: "verre-plein" },
          { board: "svg.cp-figure", selector: "g[data-plate]", asset: "assiette-ceramique",
            keep_from: 4, box_from: ":scope > ellipse:nth-child(2)", stretch: true },
          { board: "svg.cp-course-art", selector: 'g:has(> path[fill="url(#cp-weave)"])',
            asset: "panier-bas", box: [-145, -28, 290, 106], stretch: true },
          { board: "svg.cp-figure", selector: 'g:has(> path[fill="url(#cp-weave)"])',
            asset: "panier-bas", box: [-162, -57, 324, 145], stretch: true },
          { board: "svg.e-drawing", selector: 'g:has(> circle[fill="#cc8e4a"] + path[stroke="#855727"])', asset: "graine" },
          { board: "svg.e-drawing", selector: 'g[data-basket="fruit"]', asset: "panier",
            keep_matching: "g[data-object]", box: [-41, -57, 82, 92] },
          { board: "svg.e-drawing", selector: "g[data-tray]", asset: "plateau-bleu-grand",
            keep_from: 1, stretch: true },
          { board: "svg.e-drawing", selector: 'circle[data-bead][fill="var(--e-ac)"]', asset: "perle-bleue" },
          { board: "svg.e-drawing", selector: 'circle[data-bead][fill="var(--e-rust)"]', asset: "perle-rouge" }
        ]
      end

      def discovery_bags
        # Only the fabric changes colour. The short and long handles must
        # retain their original paths on both sides of the demonstration.
        { "sea" => nil, "leaf" => "toile-verte", "rose" => "toile-rouge" }.map do |colour, tint|
          { board: "svg.e-drawing", selector: %(g[data-discovery="G12"] > g > rect[fill="var(--st-#{colour})"]),
            asset: "sac-sans-poche-sans-gourde-sans-poignee", box: [-28, -8, 56, 36], stretch: true, tint: tint }
        end
      end

      def probability_draws
        # Limit replacements to the objects inside the bag and the course
        # sample. Keep the chart keys, wheel sectors and focus rings in 2D.
        objects = ':is(g[data-discovery="G13"] > circle[r="24"], g[data-draw] > circle[r="15.5"])'
        marbles = { "sea" => "bille-bleue", "sun" => "bille-jaune", "leaf" => "bille-verte" }.map do |colour, tint|
          { board: "svg.e-drawing", selector: %(#{objects}[fill="var(--st-#{colour})"]),
            asset: "bille", crop: [0.23, 0.1, 0.53, 0.8], stretch: true, tint: tint,
            hide_next: 'circle[fill="#fff"]' }
        end
        shells = { "var(--st-rose)" => "cauri-rouge", "var(--st-sea)" => "cauri-bleu", "#fffef5" => nil }.map do |fill, tint|
          { board: "svg.e-drawing", selector: %(g[data-draw] > ellipse[fill="#{fill}"]),
            asset: "cauri", crop: [0.18, 0.15, 0.62, 0.71], stretch: true, tint: tint, hide_next: "path" }
        end
        marbles + shells
      end

      def garden
        # The pot, plant and landmark vary independently. The last group of
        # each panel is the pot, which must stay in front of the landmark.
        panel = "svg.ci-upper-object"
        pot = ":scope > g > g:last-child"
        landmarks = { "Près du puits" => "puits-sec", "Près du mur" => "mur-cache-la-cour",
          "Près du portail" => "portail-ouvert-detoure", "Près du banc" => "banc", "Près du manguier" => "manguier-isole" }
        scenery = landmarks.map do |place, asset|
          { board: %(#{panel}[aria-label^="#{place},"]), selector: ":scope > g > g:first-of-type",
            asset: asset, box: [-63, -57, 126, 110] }
        end
        # Reuse just the building, leaving the plant and its pot to the two
        # independent layers below. A second plant would change the exercise.
        { "cantine" => "menthe-pot-jaune-cantine", "classe" => "gombo-pot-jaune-classe" }.each do |place, asset|
          scenery << { board: %(#{panel}[aria-label^="Devant la #{place},"]), selector: ":scope > g > g:first-of-type",
            asset: asset, crop: [0.67, 0.04, 0.33, 0.8], box: [-66, -45, 116, 90], stretch: true }
        end
        scenery << { board: %(#{panel}[aria-label^="Sous le préau,"]), selector: ":scope > g > :first-child",
          asset: "preau", hide_siblings: [1], box: [-84, -52, 168, 103] }
        pots = %w[rouge jaune vert bleu].map do |colour|
          { board: %(#{panel}[aria-label*="Le pot #{colour},"]), selector: pot,
            asset: "pot-#{colour}", keep_children: [6], box: [-35, -9, 70, 50], stretch: true }
        end
        plants = %w[gombo menthe mil tomate haricot laitue maïs piment].map do |name|
          { board: %(#{panel}[aria-label$=" #{name}"]), selector: "#{pot} > g:last-child",
            asset: "plant-#{name.tr('ï', 'i')}", box: [-38, -52, 76, 59] }
        end
        scenery + pots + plants
      end

      def math_objects
        [{ board: "svg.e-drawing", selector: 'g[data-pack] > g[data-object="crayon"]',
          asset: "crayon-long-sans-gomme", box: [-17, -20, 34, 36] }] + OBJECTS.map do |key, asset|
          { board: "svg:is(.cp-figure,.cp-course-art,.e-drawing,.cp-board,.m-board,.geo-board,.g-board,.g-sheet,.sheet)",
            selector: "g[data-object=\"#{key}\"]", asset: asset, keep_labels: true }
        end
      end

      def whole(board, asset, **options) = { board: board, selector: ":scope", asset: asset, **options }

      def available(placements)
        library = SatinLibrary.open
        placements.filter_map do |placement|
          entry = library.asset(placement.fetch(:asset))
          placement.stringify_keys if entry && library.file(entry).file?
        end
      end
    end
  end
end
