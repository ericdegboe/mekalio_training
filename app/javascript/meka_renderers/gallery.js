// Index the native drawing functions without copying their SVG paths.
const labels = {
  mango: "Mangue", banana: "Banane", marble: "Bille", notebook: "Cahier", cowrie: "Cauri",
  tomato: "Tomate", chalk: "Craie", bowl: "Bol", spoon: "Cuillère", pencil: "Crayon", basket: "Panier",
  square: "Carré", circle: "Cercle", red: "Jeton rouge", blue: "Jeton bleu", cuillere: "Cuillère",
  red_dot: "Point rouge", blue_stripe: "Bande bleue", green_cross: "Croix verte", yellow_star: "Étoile jaune",
  equal_time: "Même durée", equal_water: "Même quantité", song: "Chant", dance: "Danse", walk: "Marche",
  run: "Course", ball: "Ballon", market: "Marché", cup: "Gobelet", drop: "Goutte", pan: "Plateau",
  tip: "Aiguille", thread: "Fil", vessel: "Récipient", beat: "Rythme", pawn: "Pion", sun: "Soleil",
  moon: "Lune", cloud: "Nuage", flower: "Fleur", cat: "Chat", fish: "Poisson", bicycle: "Vélo", drum: "Tambour",
  house: "Maison", leaf: "Feuille", on_seat: "Sur le banc", below_seat: "Sous le banc", between_trees: "Entre les arbres",
  affirm: "Oui", deny: "Non", inside: "Dedans", outside: "Dehors", on_edge: "Sur le bord", plane_face: "Face plane",
  in_depth: "En volume", long_box: "Pavé", cell_center: "Centre de la case", grid_node: "Nœud", equal_rows: "Rangées égales",
  "bench back": "Dossier du banc", tree: "Arbre", plain: "Fond uni", point: "Montrer", grip: "Saisir",
  cloth: "Tissu", up: "Haut", down: "Bas", next: "Suivant", speaker: "Haut-parleur", "pail lid": "Couvercle du seau",
  type_area: "Zone de texte", batonnet: "Bâtonnet", cle: "Clé", etoile: "Étoile", carre: "Carré",
  overview: "Vue d’ensemble", graph: "Graphe", book: "Livre", math: "Mathématiques", idea: "Idée", bank: "Banque",
  gallery: "Galerie", news: "Articles", users: "Utilisateurs", mail: "Courrier", lock: "Cadenas", close: "Fermer",
  arrow: "Flèche", chevron: "Chevron", search: "Recherche", edit: "Modifier", zoom_in: "Agrandir", zoom_out: "Réduire",
  fit: "Ajuster", target: "Cible", plane: "Plan", expand: "Plein écran", move: "Déplacer", orbit: "Orbite",
  check: "Valider", reset: "Réinitialiser", sound: "Son", equal: "Égal", downward: "Vers le bas", none: "Aucun",
  write: "Écrire", back: "Retour", eye: "Voir", revert: "Annuler", play: "Lire", flag: "Drapeau", info: "Information",
  list: "Liste", bulb: "Ampoule", tiles: "Grille", link: "Lien", stack: "Pile", save: "Enregistrer", cross: "Croix",
  prev: "Précédent", redo: "Recommencer", zoom: "Loupe", hand: "Main", help: "Aide", exchange: "Échanger",
  bars: "Barres", catalogue: "Catalogue"
}

function title(key) {
  const text = key.replace(/ rim$/, " · bord").replace(/ open$/, " · intérieur").replace(/ closed$/, " · fermé")
  return labels[key] || text[0].toLocaleUpperCase("fr") + text.slice(1)
}

function drawings(add, math, ct, reading, { atlases, figures }) {
  const m = math.mathEngine({ artworkOnly: true }, new EventTarget())
  const maths = (group, key, svg, name) => add("Mathématiques", group, key, svg, name)
  for (const id of "mango orange banana tomato marble cowrie notebook chalk bowl spoon pencil basket".split(" ")) {
    maths("Collections", id, math.matchingPiece(id))
  }
  for (const key of Object.keys(m.littleArt)) maths("Problèmes", key, m.storyArt(key))
  for (const key of Object.keys(m.gMarks)) maths("Géométrie", key, '<svg viewBox="0 0 44 44">' + m.gStamp(key, 22, 22, 40) + '</svg>')
  for (const key of Object.keys(m.mGlyphs)) maths("Mesures", key, m.mGlyph(key))
  const days = ["Cœur", "Lune", "Parapluie", "Feuille", "Nuage", "Cerf-volant", "Soleil"]
  m.daySigns.forEach((_, i) => maths("Jours de la semaine", "weekday_" + i, m.mGlyph("weekday_" + i), days[i]))

  const thinking = (group, key, svg, name) => add("Pensée critique", group, key, svg, name)
  for (const key of "panier sac natte ardoise cahier corde cerceau seau balai banc chaise vélo mangue banane graine".split(" ")) {
    thinking("Objets", key, ct.ceObject(key))
  }
  for (const key of "ballon crayon livre ruban sifflet tambour".split(" ")) thinking("Objets", key, ct.cpGift("Un " + key))
  for (const key of Object.keys(ct.symbols)) thinking("Signes", key, ct.pict(key))
  for (const key of ["La forme", "Le motif", "La taille"]) thinking("Critères", key, ct.feature(key))
  for (const key of ["Court", "Moyen", "Long"]) thinking("Longueurs", key, ct.cpBar(key))
  for (const [key, name] of Object.entries({cup:"Tasse",bowl:"Bol",spoon:"Cuillère",pencil:"Crayon",eraser:"Gomme",book:"Livre"})) {
    thinking("Plateaux", key, ct.ceTray([key], name))
  }
  for (const pattern of ["Uni", "Pois", "Carreaux", "Rayures", "Trou"]) {
    for (const shape of ["Rond", "Carré", "Triangle"]) {
      for (const hue of ["Bleu", "Jaune"]) {
        const key = [shape, pattern, hue].join(" · ")
        thinking("Jetons", key, ct.piece(["", shape, pattern, "Grand", hue]))
      }
    }
  }

  if (figures) {
    const names = { hut: "Maison", sail: "Voilier", fish: "Poisson", tree: "Arbre", flower: "Fleur",
      hills: "Collines", butterfly: "Papillon", cup: "Tasse" }
    for (const [group, label] of Object.entries({ lettering: "Mots tracés", scenes: "Dessin au trait", buttons: "Pictogrammes" })) {
      for (const { path, word, action, key } of figures[group]) {
        const [svg] = reading.readingPaths({ style: figures.geometry, paths: [path] })
        add("Lecture", label, key || word, svg, word || names[key] || title(action))
      }
    }
  }
  for (const [code, atlas] of Object.entries(atlases || {})) {
    for (const key of Object.keys(atlas.atlas.glyphs)) {
      const parts = reading.draw({ kind: "symbol", symbol: key }, atlas)
      add("Lecture", code.replace(/^READ-CI-(\d+)-RENDERING$/, "Atlas CI · $1"), key, reading.readingSvg(parts))
    }
  }
}

function historical(add, { MekalioScenes: scenes, MekalioToolsSvg: tools }) {
  const wrap = body => '<svg viewBox="-24 -24 48 48">' + body + '</svg>'
  for (const key of "banane mangue orange ananas bol calebasse cahier livre craie caillou capsule batonnet gobelet tasse gourde assiette panier seau bassine natte sandale chapeau ballon cuillere graine plume cle drapeau lampe oiseau arbre puits maison enfant".split(" ")) {
    add("Mekalio", "Objets des scènes", key, wrap(scenes.icon(key, 0, 0)))
  }
  for (const key of "batonnet caillou graine bouton capsule bille mangue orange banane gobelet cahier etoile carre triangle jeton".split(" ")) {
    add("Mekalio", "Objets des outils", key, wrap(tools.miniIcon(key, 0, 0)))
  }
  for (const key of "ENT_01a ENT_07a ENT_04a_trait ENT_04c ENT_05b ENT_08bc ENT_09b ENT_11c ENT_15b ENT_16a ENT_17b ENT_17a_awa_sami BIL_A_01 BIL_A_02 BIL_A_03 BIL_A_04 BIL_A_05 BIL_A_06 BIL_A_07 BIL_A_08 BIL_A_09 BIL_A_10 BIL_A_11 BIL_B_06 BIL_B_08".split(" ")) {
    add("Mekalio", "Scènes", key, scenes.renderScene(key), key.replace(/^ENT_/, "Entraînement ").replace(/^BIL_/, "Bilan ").replaceAll("_", " "))
  }
  for (const [key, preset] of Object.entries(tools.PRESETS)) {
    add("Mekalio", "Outils", key, tools.renderPreset(key), preset.state.title)
  }
}

export async function artwork(section, data) {
  const entries = []
  const add = (subject, library, key, svg, name = title(key)) => entries.push({ subject, library, key, svg, name })
  if (section === "historique") {
    historical(add, window)
  } else {
    const [math, ct] = await Promise.all([import("meka_renderers/generated/math"), import("meka_renderers/generated/thinking")])
    if (section === "icones") {
      for (const [url, name] of [["/lab/mekalio.svg", "Mekalio"], ["/lab/favicon.svg", "Icône Mekalio"],
        ["/lab/calebasse.svg", "Calebasse"], ["/icon.svg", "Icône par défaut"]]) {
        entries.push({ subject: "Admin", library: "Identité visuelle", key: url.split("/").pop(), name, url })
      }
      for (const [key, path] of Object.entries(data)) add("Admin", "Interface", key, '<svg viewBox="0 0 24 24"><path d="' + path + '"/></svg>')
      const m = math.mathEngine({ artworkOnly: true }, new EventTarget())
      for (const key of Object.keys(m.shapes)) add("Mathématiques", "Commandes", key, m.icon(key))
      for (const key of Object.keys(ct.icons)) add("Pensée critique", "Commandes", key, ct.icon(key))
    } else {
      const [studio, svg] = await Promise.all([import("meka_renderers/generated/reading"), import("meka_renderers/reading_svg")])
      drawings(add, math, ct, { draw: studio.draw, ...svg }, data)
    }
  }
  return entries
}
