# frozen_string_literal: true

# Adaptations tactiles du catalogue programme/pensee_critique_ci/unites.
# Les gestes sans note (prévision, écoute, essais) restent distincts de la réponse.
class Ci::Pensee
  ROLES = { "P" => "PRAC", "I" => "IND", "R" => "RET", "A" => "ASMT-A", "B" => "ASMT-B" }.freeze
  DOUTE = "On ne sait pas encore"
  VERDICTS = ["Oui", "Non", DOUTE].freeze
  COMPARAISONS = ["Pareil", "Différent", "On ne voit pas assez"].freeze

  def self.units
    new.units
  end

  def units
    (1..12).map do |n|
      @n = format("%02d", n)
      title, *skills = send("pc#{@n}")
      { code: "PC#{@n}", title: title, skills: skills }
    end
  end

  private

  def skill(title, method, principle, *items)
    { title: title, method: method, principle: principle, items: items }
  end

  def task(ref, prompt, hint, options, answer, **scene)
    role = ROLES.fetch(ref[0])
    { source: "CI-CT-#{@n}-#{role}-#{ref[1..].rjust(2, '0')}", kind: role.split("-").first,
      ui: "pensee", prompt: prompt, hint: hint, scene: scene, options: options, answer: answer }
  end

  # Ordre stable même si l'enfant sélectionne dans l'autre sens et si Rails
  # mélange les options. Le client ne reçoit que l'ensemble des choix possibles.
  def multi(ref, prompt, hint, labels, indices, **scene)
    options = (1..labels.size).flat_map { |n| labels.combination(n).map { |group| group.join(" + ") } }
    task(ref, prompt, hint, options, labels.values_at(*indices).join(" + "), labels: labels, multi: true, **scene)
  end

  def detail(ref, thing, objects, target, mark, side, moved = false)
    sides = ["À gauche", "À droite"]
    zones = ["le dessin", "le support"]
    prompt = moved ? "La place change. Où vois-tu maintenant #{target} ?" : "Sur quel #{thing} vois-tu #{target} ?"
    task(ref, prompt, "Regarde les deux images. Cherche #{target}, puis touche ce détail.",
      sides.product(zones).map { |pair| pair.join(" · ") }, "#{sides[side]} · le dessin",
      type: "detail", objects: objects, marks: side.zero? ? [mark, ""] : ["", mark], moved: moved)
  end

  def pc01
    ["L’œil de détective",
     skill("Montrer un détail", "Je choisis l’image, puis je touche le détail.", "Un détail visible permet de vérifier mon choix.",
       detail("P1", "panier", %w[🧺 🧺], "la feuille", "🍃", 0),
       detail("P2", "plat", %w[🍽️ 🍽️], "l’orange", "🍊", 1),
       detail("I1", "chapeau", %w[👒 👒], "le rond bleu", "🔵", 1),
       detail("R1", "carton", %w[📦 📦], "la brosse", "🪥", 0),
       detail("A1", "tambour", %w[🥁 🥁], "l’anneau", "⭕", 1),
       detail("B1", "seau", %w[🪣 🪣], "l’étoile", "⭐", 0)),
     skill("Suivre un changement", "Je regarde de nouveau après le changement.", "Le détail peut bouger même si le décor reste pareil.",
       detail("P12", nil, %w[🥣 ☕], "le jeton blanc", "⚪", 1, true),
       detail("I2", nil, %w[🟨 ⬜], "le bouton rouge", "🔴", 1, true),
       detail("R2", nil, %w[🧺 🧺], "la mangue", "🥭", 0, true),
       detail("A4", nil, %w[🥥 🥣], "le ruban", "🎀", 1, true),
       detail("B4", nil, %w[🧴 🧴], "la fleur", "🌺", 0, true))]
  end

  def compare(ref, objects, marks, widths, criterion)
    same = (criterion == "le dessin" ? marks : widths).uniq.size == 1
    task(ref, "Compare #{criterion} des deux #{objects}. Pareil ou différent ?",
      "Regarde seulement #{criterion}, d’abord à gauche, puis à droite.", COMPARAISONS, COMPARAISONS[same ? 0 : 1],
      type: "compare", marks: marks, widths: widths)
  end

  def length(ref, objects, lengths)
    task(ref, "Ces deux #{objects} ont-ils la même longueur ?",
      "Il faut voir les deux bouts et partir du même trait pour comparer.",
      COMPARAISONS, COMPARAISONS[lengths.nil? ? 2 : lengths.uniq.size - 1], type: "align", lengths: lengths)
  end

  def pc02
    ["Pareil ou différent ?",
     skill("Changer de critère", "Je compare le dessin ou la largeur selon la question.", "Deux objets peuvent avoir le même dessin et des tailles différentes.",
       compare("P1", "calebasses", %w[〰 〰], [84, 58], "le dessin"),
       compare("P2", "couvercles", %w[★ ●], [78, 78], "la largeur"),
       compare("I1", "cartons", %w[▲ ▲], [55, 82], "la largeur"),
       compare("R1", "baguettes", %w[● ■], [78, 78], "le dessin"),
       compare("A1", "assiettes", %w[✿ ●], [78, 78], "le dessin"),
       compare("B1", "boîtes", %w[〰 〰], [84, 58], "la largeur")),
     skill("Aligner pour comparer", "Je place les objets sur le même départ et je regarde leurs bouts.", "Un objet décalé peut sembler plus long.",
       length("P5", "rubans", [64, 64]), length("P9", "morceaux de bois", nil),
       length("I2", "pinceaux", [73, 48]), length("R2", "rubans", nil),
       length("A3", "brins de paille", [70, 70]), length("B4", "bâtons", [72, 51]))]
  end

  def sort(ref, noun, target, drawings, positions)
    multi(ref, "Touche tous les #{noun} #{target}.", "Cherche seulement les #{noun} #{target}. Vérifie chaque carte.",
      drawings, positions, type: "tiles")
  end

  def machine(ref, rules, drawings, idx)
    task(ref, "La machine prend #{rules}. Quelle carte teste une seule de ces règles ?",
      "Écarte la carte qui suit les deux règles et celle qui n’en suit aucune.", drawings, drawings[idx], type: "tiles")
  end

  def pc03
    ["Le tri et les règles",
     skill("Faire une famille", "Je rassemble les cartes qui suivent la même règle.", "Une famille peut avoir des couleurs ou des tailles différentes.",
       sort("P1", "jetons", "ronds", %w[🔴 🟦 🔵 🟥], [0, 2]),
       sort("P5", "jetons", "bleus", %w[🔴 🟦 🔵 🟥], [1, 2]),
       sort("I1", "dessins", "avec un arbre", %w[🏠 🌳 🌲 🛖], [1, 2]),
       sort("R1", "bols", "avec une fleur", %w[🥣🌼 🍜☀️ 🥣☀️ 🍜🌼], [0, 3]),
       sort("A1", "tissus", "à pois", %w[🟨≡ 🟦⠿ 🟦≡ 🟨⠿], [1, 3]),
       sort("B1", "tissus", "avec des vagues", %w[🟫〰 🟨▦ 🟫▦ 🟨〰], [0, 3])),
     skill("Départager deux règles", "Je teste une carte qui suit une seule des deux règles.", "Si les deux règles donnent la même réponse, je ne sais pas encore laquelle marche.",
       machine("P9", "les ronds ou les rouges", %w[🔴 🟥 🟦], 1),
       machine("I2", "les tambours ou les cartes rondes", %w[🟦🥁 🔴🥁 🟦🎸], 0),
       machine("R2", "les bols ou les cartes à fleur", %w[🥣🌼 ☕☀️ 🥣☀️], 2),
       machine("A3", "les ronds ou les cartes à point", %w[🟠• 🟨• 🟨—], 1),
       machine("B3", "les carrés ou les cartes à étoile", %w[🟦☀️ 🟩⭐ 🟢☀️], 0))]
  end

  def fact(ref, question, shot, verdict, film = nil)
    task(ref, question, film ? "Regarde le moment où l’objet bouge. Qui le fait bouger ?" : "La photo montre la fin. Est-ce qu’on voit aussi ce qui s’est passé avant ?",
      VERDICTS, VERDICTS[verdict], type: "evidence", shot: shot, film: film)
  end

  def pc04
    ["Photo ou histoire ?",
     skill("Distinguer ce qu’on voit", "Je sépare ce qui est visible de ce que j’imagine.", "Plusieurs histoires peuvent donner la même photo.",
       fact("P1", "Vois-tu de l’eau par terre ?", "🌳 💦 🏠", 0),
       fact("P3", "Le verre est-il tombé tout seul ?", "🥛 💦", 2),
       fact("I1", "Vois-tu un chapeau ?", "🪑 👒 🪑", 0),
       fact("R1", "Le sac est au sol. Est-il tombé tout seul ?", "🪑 🎒", 2),
       fact("A2", "La bille sur le tapis a-t-elle roulé toute seule ?", "🔵", 2),
       fact("B2", "Quelqu’un a-t-il posé ce foulard ici ?", "🧣 🪑", 2)),
     skill("Vérifier une histoire", "Je regarde le geste entre le début et la fin.", "Le moment où l’objet bouge permet de vérifier une idée.",
       fact("P8", "La main a-t-elle versé l’eau ?", "💦", 0, "🤚 🥛 ↘ 💧"),
       fact("I2", "Le chapeau est-il tombé tout seul ?", "👒", 1, "🤚 👒 → 🪑"),
       fact("R2", "Le sac a-t-il glissé du banc ?", "🎒", 0, "🪑 🎒 ↘"),
       fact("A4", "La voiture a-t-elle roulé sur la pente ?", "🚗", 0, "🚗 ↘ 🏁"),
       fact("B5", "Le peigne est-il tombé tout seul ?", "🪮", 1, "🤚 🪮 → 🧺"))]
  end

  def hidden(ref, object, icon, covers, target, open_at = nil, found = false)
    cells = ["🔒", "🔒"]
    cells[open_at] = found ? icon : "∅" if open_at
    result = if open_at.nil?
      DOUTE
    else
      ((target == open_at) == found) ? "Oui" : "Non"
    end
    task(ref, "Il y a #{object} dans une des deux cachettes. Est-ce dans celle de #{target.zero? ? 'gauche' : 'droite'} ?",
      "Le cadenas veut dire fermé. Le rond barré veut dire entièrement vide. Que peux-tu éliminer ?",
      VERDICTS, result, type: "hidden", cells: cells, covers: covers, icon: icon)
  end

  def pc05
    ["Les cachettes",
     skill("Attendre un indice", "Je regarde si une cachette a vraiment été ouverte.", "Un dessin sur une boîte fermée ne révèle pas son contenu.",
       hidden("P1", "une seule bille", "🔴", %w[⚪ 🌙], 0),
       hidden("I1", "une seule clé", "🔑", %w[⭐ ⭕], 1),
       hidden("R1", "un seul jeton", "🟡", %w[🌳 🏠], 0, 1, true),
       hidden("A1", "un seul bouton", "🟠", %w[〰 ⠿], 1),
       hidden("B4", "un seul anneau", "💍", %w[❤️ 🔵], 0)),
     skill("Éliminer une cachette", "Je montre la cachette ouverte avant de décider.", "S’il n’y a que deux cachettes et que l’une est vide, l’objet est dans l’autre.",
       hidden("P3", "une seule bille", "🔵", %w[🌳 🐟], 0, 1),
       hidden("P4", "une seule noix", "🥜", %w[⭐ ☀️], 0, 1, true),
       hidden("I2", "une seule clé", "🔑", %w[🌙 ⭕], 0, 1),
       hidden("R2", "un seul jeton", "🟡", %w[🌳 🏠], 1, 0),
       hidden("A3", "une seule craie", "🖍️", %w[🌀 ➖], 0, 1, true),
       hidden("B2", "un seul bouton", "🟠", %w[🐟 🐦], 1, 0))]
  end

  def look(ref, object, icon, action, found)
    task(ref, "Cherche #{object}. Choisis comment regarder. En vois-tu un ?",
      "Agrandir la partie visible ne montre pas ce qui est caché. Essaie l’autre vue.",
      VERDICTS, found ? "Oui" : "Non", type: "look", icon: icon, action: action, inside: found ? icon : "∅")
  end

  def witnesses(ref, actors, object, wall)
    choices = ["À gauche", "À droite", "Les deux", "Personne"]
    task(ref, "Qui peut voir #{object.last} ? On ne voit pas à travers les briques.",
      "Suis le regard de chaque enfant jusqu’à l’objet. Y a-t-il un mur sur le chemin ?",
      choices, choices.fetch({ left: 1, right: 0, none: 2, both: 3 }.fetch(wall)),
      type: "witness", actors: actors, icon: object.first, wall: wall.to_s)
  end

  def pc06
    ["Qui peut voir ?",
     skill("Choisir la vue utile", "Je découvre la partie cachée.", "Pour dire qu’il n’y a rien, il faut avoir tout vu.",
       look("P1", "un fruit", "🥭", "Lever la natte", true),
       look("I1", "un jeton", "🔴", "Ouvrir la poche", true),
       look("I3", "un jouet", "🚗", "Écarter le tissu", false),
       look("R1", "un ballon bleu", "🔵", "Voir tout le panier", false),
       look("A1", "un gobelet", "🥤", "Lever le linge", true),
       look("B1", "un crayon", "✏️", "Enlever le tissu", true)),
     skill("Trouver le témoin", "Je regarde où chacun se trouve et ce qui bloque la vue.", "Être à côté ne suffit pas pour avoir vu.",
       witnesses("P9", %w[🧒 👧🏾], ["🧺", "le panier"], :left),
       witnesses("P10", %w[👦🏿 👧🏼], ["⭐", "l’étoile"], :both),
       witnesses("I2", %w[👦🏽 👧🏿], ["📦", "la boîte"], :right),
       witnesses("R2", %w[👧🏽 👦🏿], ["📦", "la boîte"], :none),
       witnesses("A4", %w[👧🏾 👦🏾], ["🪟", "la fenêtre"], :right),
       witnesses("B4", %w[👦🏼 👧🏿], ["📦", "la caisse"], :left))]
  end

  def race(ref, icon, markers, stop, flag = nil)
    question = flag ? "L’objet s’arrête-t-il au drapeau ?" : "Pose ton drapeau, puis lance. Où l’objet s’arrête-t-il ?"
    choices = flag ? VERDICTS : markers + [DOUTE]
    answer = if stop.nil?
      DOUTE
    elsif flag
      stop == flag ? "Oui" : "Non"
    else
      markers.fetch(stop)
    end
    task(ref, question, "Attends la fin. Un objet peut passer devant une marque et continuer.",
      choices, answer, type: "track", icon: icon, markers: markers, stop: stop, flag: flag)
  end

  def pc07
    ["Le drapeau et l’arrivée",
     skill("Prévoir et observer", "Je pose le drapeau, je lance et je regarde la fin.", "Ma prévision est libre. Seul l’arrêt observé permet de répondre.",
       race("P1", "⚽", %w[🔵 🟫], 0),
       race("P11", "🟠", %w[🧺 🪨], nil),
       race("I1", "🔴", %w[🍃 ✋], 1),
       race("R1", "🍋", %w[🥢 🥣], 1),
       race("A2", "🛒", %w[🏠 🧱], 1),
       race("B1", "🟤", %w[⭕ 🎀], 0)),
     skill("Comparer avec la prévision", "Je regarde ensemble le drapeau et le point d’arrêt.", "On peut bien observer même après une prévision différente.",
       race("P5", "🍂", %w[🪨 🧺], 1, 1),
       race("P6", "⚽", %w[📚 🎒], 1, 0),
       race("I2", "🔴", %w[🍃 ✋], 0, 1),
       race("R2", "🍋", %w[🥢 🥣], 0, 1),
       race("A3", "🟡", %w[🥁 👒], 0, 0),
       race("B4", "🪨", %w[🪶 🐚], 0, 1))]
  end

  def trials(ref, question, first, second, other, idx)
    pairs = ["Étoile", "Lune"]
    rows = [[first, second], [first, other]]
    task(ref, question + " Quels essais choisir ?", "Vérifie chaque ligne. Une seule chose doit changer, celle qu’on teste.",
      pairs, pairs[idx], type: "pairs", rows: idx.zero? ? rows : rows.reverse)
  end

  def extra(ref, changing, first, second, labels, idx)
    task(ref, "On teste #{changing}. Qu’est-ce qui change aussi ?", "Regarde les deux essais. Cherche une deuxième différence.",
      labels, labels[idx], type: "extra", rows: [first, second])
  end

  def pc08
    ["Deux essais justes",
     skill("Changer une seule chose", "Je choisis une paire où seule la chose testée change.", "Avec deux changements, on ne sait pas lequel a fait la différence.",
       trials("P7", "La barre arrête-t-elle l’eau ?", "💧 ➖", "💧 🚧", "💦 🚧", 1),
       trials("P8", "Plus d’eau mouille-t-il plus le tissu ?", "🟦 💧", "🟦 💦", "🟥 💦", 0),
       trials("I1", "La pince retient-elle la feuille ?", "📄 💨", "📄 💨 📎", "📒 💨 📎", 0),
       trials("R1", "Le livre bloque-t-il le ballon ?", "💨 🎈", "💨 🎈 📕", "💨💨 🎈 📕", 0),
       trials("A1", "La voile aide-t-elle le bateau ?", "💨 🚤", "💨 ⛵", "💨💨 ⛵", 1),
       trials("B1", "Une cale plus haute aide-t-elle la bille ?", "🔵 🪵 ▂", "🔵 🪵 ▆", "🔵 🧱 ▆", 0)),
     skill("Repérer un essai trompeur", "Je cherche un autre changement ou deux essais identiques.", "Il faut faire un essai avec et un sans, dans les mêmes conditions.",
       extra("P5", "la barre", "💧 ➖ 🪵", "💦 🚧 🪵", ["💧 L’eau", "🪵 La planche"], 0),
       extra("I2", "les trois cailloux", "🥤 💧", "☕ 💧 🪨🪨🪨", ["💧 L’eau", "🥤 Le récipient"], 1),
       trials("R2", "Le filet retient-il les feuilles ?", "🍃 🕸️", "🍃 ➖", "🍃 🕸️", 1),
       extra("A5", "le couvercle", "🫙 ↘ 🔵", "🫙 ⬆️ 🔵 🟤", ["↘ La position du pot", "🔵 La bille"], 0),
       extra("B5", "l’élastique", "📦 ✏️ ↔️", "📦 ✏️ ⭕", ["✏️ Le crayon", "↔ La secousse"], 1))]
  end

  def revise(ref, idea, outcome, still_true)
    task(ref, "Mon idée : #{idea} Est-elle juste après l’essai ?", "Regarde la place de l’objet à la fin. Compare-la à mon idée.",
      VERDICTS, still_true ? "Oui" : "Non", type: "test", result: outcome)
  end

  def scope(ref, question, outcome, yes)
    task(ref, question, "Regarde chaque objet essayé. Est-ce que la même chose arrive à tous ?",
      VERDICTS, yes ? "Oui" : "Non", type: "test", result: outcome)
  end

  def pc09
    ["Je vérifie mon idée",
     skill("Garder ou changer d’idée", "Je regarde l’essai avant de dire si l’idée tient.", "Une observation peut confirmer mon idée ou me faire changer d’avis.",
       revise("P1", "La barre arrête l’eau.", "💧 🚧 → 💧", false),
       revise("P2", "L’eau passe la barre trouée.", "💧 🕳️ → 💧", true),
       revise("I1", "La bille reste sur la planche.", "🔵🪵 ┃", true),
       revise("R1", "La feuille passe le filet.", "🍃 🕸️ ┃", false),
       revise("A3", "Le jeton reste dans le sac.", "🎒 ↘ 🟡", false),
       revise("B2", "La perle reste dans la boîte.", "【 🔴 】", true)),
     skill("Limiter ma conclusion", "Je distingue cet objet de tous les autres.", "Un seul exemple différent suffit pour écarter une idée sur tous les objets.",
       scope("P9", "Les deux graines passent-elles le tamis ?", "🌱 ↓   🥜 ✕", false),
       scope("I2", "Le vent emporte-t-il tout ?", "🪶 →   🧼 ✕", false),
       scope("R2", "La petite pièce entre-t-elle dans la fente ?", "🪙 ↓   🟠 ✕", true),
       scope("A5", "Les deux disques sortent-ils de la trousse ?", "• ↓   🔵 ✕", false),
       scope("B5", "Le gros galet reste-t-il dans la caisse ?", "• ↓   🪨 ✕", true))]
  end

  def taste(ref, sentence, options, idx)
    task(ref, sentence, "Écoute le nom de la personne et le dessin qu’elle dit aimer.", options, options[idx], type: "tiles")
  end

  def solutions(ref, question, labels, indices, test, icon, mode = "stay")
    multi(ref, question, "Fais l’essai et regarde chaque résultat. Tu peux choisir plusieurs cartes.",
      labels, indices, type: "tests", tests: [test], results: [labels.each_index.map { |i| indices.include?(i) ? icon : "↘ #{icon}" }],
      mode: mode, icon: icon)
  end

  def pc10
    ["Les goûts et les essais",
     skill("Écouter un goût", "J’écoute ce que la personne dit aimer.", "Deux personnes peuvent aimer la même chose ou choisir des choses différentes.",
       taste("P1", "J’aime les feuilles. Quel couvercle est mon préféré ?", %w[🐟 🍃], 1),
       taste("P3", "Abi aime le panier vert et Sèna aussi. Lequel plaît à Sèna ?", %w[🟢 🔴], 0),
       taste("I1", "Zara aime le chapeau vert. Léa aussi. Quelle couleur plaît à Léa ?", %w[🟡 🟢], 1),
       taste("R1", "Aïcha préfère le rond orange. Quelle enveloppe aime-t-elle ?", %w[🟠 🟩], 0),
       taste("A1", "Awa aime l’étoile. Sali aime la fleur. Que préfère Awa ?", %w[⭐ 🌸], 0),
       taste("B1", "Binta aime la maison. Moussa aime le bateau. Que préfère Moussa ?", %w[🏠 ⛵], 1)),
     skill("Vérifier ce qui marche", "Je fais le même essai sur les deux objets.", "Ce qu’on aime et ce qui marche sont deux questions différentes.",
       solutions("P8", "J’aime le poisson. Quels couvercles gardent la bille ?", %w[🐟 🍃], [1], "Retourner", "🟠"),
       solutions("I2", "Sami aime les vagues. Quels verres restent en place ?", %w[〰 ▦], [0, 1], "Pencher", "🥤"),
       solutions("R2", "Aïcha aime le rond. Quelles enveloppes gardent l’image ?", %w[🟠 🟩], [0], "Secouer", "🌄"),
       solutions("A4", "Kofi aime la lune. Quelles pochettes gardent le crayon ?", %w[🌙 ☁️], [1], "Retourner", "✏️"),
       solutions("B4", "Mariam aime la croix. Quelles pinces gardent la carte ?", %w[🟪 ✚], [0], "Lâcher", "🃏"))]
  end

  def pc11
    ["Plusieurs solutions",
     skill("Trouver toutes les solutions", "J’essaie chaque solution et je garde toutes celles qui marchent.", "Plusieurs solutions peuvent atteindre le même but.",
       solutions("P3", "Où restent les feuilles quand le vent souffle ?", %w[📦 📁 🪵], [0, 1], "Souffler", "📄"),
       solutions("I1", "Quels plateaux gardent la bille ?", %w[➖ 🟫 🔒], [1, 2], "Pencher", "🔵"),
       solutions("R1", "Qu’est-ce qui retient le foulard ?", %w[🪨 🍃 📎], [0, 2], "Souffler", "🧣"),
       solutions("A1", "Quels bracelets gardent la clochette ?", %w[🪢 🔒 〰], [0, 1], "Secouer", "🔔"),
       solutions("B1", "Quelles planches gardent le rouleau ?", %w[➖ 🚧 ◡], [1, 2], "Pencher", "🧻")),
     skill("Tester après un changement", "Je refais l’essai après le changement.", "Un nouveau dessin peut ne rien changer. Une attache qui casse peut tout changer.",
       solutions("P6", "La boîte est ouverte. Où restent les feuilles ?", %w[📦 📁], [1], "Souffler", "📄"),
       solutions("I2", "On retire le couvercle. Où reste la bille ?", %w[🟫 🔓], [0], "Pencher", "🔵"),
       solutions("R2", "La pince est détachée. Où reste le foulard ?", %w[📎 🪨], [1], "Souffler", "🧣"),
       solutions("A4", "Le fermoir est ouvert. Où reste la clochette ?", %w[🪢 🔓], [0], "Secouer", "🔔"),
       solutions("B3", "On dessine une étoile. Où reste le rouleau ?", %w[🚧 ◡⭐], [0, 1], "Pencher", "🧻"))]
  end

  def places(ref, question, icons, blocked, far, action)
    indices = (0..3).to_a - [blocked, far]
    checks = [far, blocked].map { |failure| icons.each_index.map { |i| i == failure ? "✕" : "✓" } }
    multi(ref, question, "Fais les deux essais. Garde les tapis qui ont deux coches.", icons, indices,
      type: "tests", tests: ["✋ Toucher", action], results: checks, mode: "checks")
  end

  def pc12
    ["Le dernier défi",
     skill("Vérifier deux besoins", "Je teste chaque place deux fois.", "Une bonne place doit répondre aux deux besoins à la fois.",
       places("P3", "Quels tapis peut-on toucher sans bloquer le chariot ?", %w[🟩 🟦 🟨 🟥], 2, 3, "🛒 Rouler"),
       places("I1", "Où poser le pot à portée de main sans gêner le balai ?", %w[⭐ ☀️ ❤️ 🌴], 2, 3, "🧹 Balayer"),
       places("R1", "Quels tapis peut-on toucher en laissant passer la balle ?", %w[🥭 🍊 🍌 🍏], 2, 0, "⚽ Rouler"),
       places("A1", "Où garder les craies à portée de main et ouvrir la fenêtre ?", %w[🟨 🟦 🟪 🟧], 1, 2, "🪟 Ouvrir"),
       places("B1", "Où garder le panier à portée de main et ouvrir la porte ?", %w[🌺 ⛵ 🐟 🍀], 0, 2, "🚪 Ouvrir")),
     skill("Choisir après vérification", "Je propose une place, puis je regarde ce qui arrive à chacune.", "Je peux garder mon idée ou en changer quand j’ai une preuve.",
       solutions("P11", "Sur quelles étagères les livres restent-ils debout ?", %w[🟫 🟡], [0], "Retirer un livre", "📚", "predict"),
       solutions("I2", "Sur quels plateaux le galet reste-t-il dans sa case ?", %w[🟦 🟡], [1], "Soulever", "🪨", "predict"),
       solutions("R2", "Quelles pochettes gardent la carte ?", %w[🟥 🟩], [0, 1], "Retourner", "🃏", "predict"),
       solutions("A4", "Où le tambour reste-t-il au sec ?", %w[⠿ ≡], [0], "Regarder le sol", "🥁", "dry"),
       solutions("B5", "Quelles boîtes gardent les cahiers au sec ?", %w[🌼 ☁️], [0, 1], "Regarder le fond", "📚", "dry"))]
  end
end
