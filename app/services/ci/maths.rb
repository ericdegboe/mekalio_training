# frozen_string_literal: true

# Adaptations tactiles des paliers du catalogue programme/niveaux/M01..M22.
# Chaque ligne de paramètres va du guidage à la vérification, puis au rappel.
# Les ASMT restent distinctes de la pratique. L'écriture sur ardoise avec un adulte
# n'est pas évaluée par ces activités sur écran.
class Ci::Maths
  ROLES = %w[PRAC PRAC IND IND ASMT ASMT RET].freeze
  FRUITS = %w[banane mangue orange pomme poire fraise cerise].freeze
  POINTS = %w[étoile ballon fleur chat soleil feuille poisson].freeze

  def self.units
    new.units
  end

  def units
    [space, sorting, matching, counting(5), counting(10), ordering, parts, ten,
     sums, differences, missing, doubles, teens, within_teens, bridge, back,
     hundred, compare, columns, stories, geometry, measures]
  end

  private

  def unit(code, title, *skills)
    # Une adaptation référence le fichier du catalogue et son rôle. Un identifiant
    # de fiche précis est réservé aux consignes ou calculs repris de cette fiche.
    practice, check = code == "M01" ?
      %w[03_banque_fiches_entrainement.md 04_exercices_verification_reserves.md] :
      %w[02_exercices.md 03_evaluations.md]
    skills.each do |skill|
      skill[:items].each do |item|
        file = item[:kind] == "PRAC" ? practice : check
        item[:source] ||= "#{code}/#{file} · adaptation #{item[:kind]}"
      end
    end
    { code: code, title: title, skills: skills }
  end

  def skill(title, method, principle, params, &build)
    raise ArgumentError, title unless params.size == ROLES.size
    items = params.each_with_index.map { |p, i| build.call(p, i).merge(kind: ROLES[i], hint: method) }
    { title: title, method: method, principle: principle, items: items }
  end

  def ask(prompt, answer, options = nil, type = nil, **data)
    item = { prompt: prompt, answer: answer.to_s }
    item[:options] = options.map(&:to_s) if options
    if type
      item.merge!(ui: "maths", scene: { type: type }.merge(data))
    elsif !options
      item[:ui] = "number"
    end
    item
  end

  # M01, carte des neuf notions et fiches 01 à 14.
  def spatial(title, method, principle, layout, prompts, targets)
    skill(title, method, principle, targets) do |index, i|
      props = FRUITS.rotate(i).first(3)
      props = Array.new(3, FRUITS[i]) if layout == :table
      props[1] = "chat" if layout == :line
      labels = case layout
      when :table then %w[sur sous côté]
      when :height then %w[haut milieu bas]
      when :above then %w[au-dessus sur au-dessous]
      when :inside then %w[intérieur trait extérieur]
      when :near then %w[proche milieu loin]
      else %w[gauche centre droite]
      end
      mirror = [false, false, true, false, true, true, false][i]
      visual_index = (mirror && [:line, :path].include?(layout)) ? 2 - index : index
      prompt = prompts.fetch(index).gsub("la FRUIT", "la #{FRUITS[i]}").sub("la orange", "l’orange")
      ask(prompt, labels[visual_index], labels, :space, layout: layout, props: props,
          labels: labels, mirror: mirror).tap do |item|
        item[:source] = "CI-MATH-01-PRAC-01" if layout == :table && i.zero?
      end
    end
  end

  def space
    unit("M01", "Se repérer dans l’espace",
      spatial("Sur et sous", "Regarde le plateau, puis regarde entre les pieds.", "Un objet sur la table touche le plateau par le haut.",
        :table, ["Touche la FRUIT qui est sur la table.", "Touche la FRUIT qui est sous la table."], [1, 0, 0, 1, 1, 0, 0]),
      spatial("Au-dessus et au-dessous", "Cherche un espace entre l’objet et la planche.", "Un objet peut être plus haut sans toucher la planche.",
        :above, ["Touche ce qui est au-dessus de la planche, sans la toucher.", nil, "Touche ce qui est au-dessous de la planche, sans la toucher."], [0, 2, 2, 0, 0, 2, 0]),
      spatial("En haut et en bas", "Suis l’étagère du haut vers le bas.", "Le haut est du côté du ciel et le bas du côté du sol.",
        :height, ["Touche le fruit tout en haut de l’étagère.", nil, "Touche le fruit tout en bas de l’étagère."], [0, 2, 0, 2, 2, 0, 2]),
      spatial("Dedans et dehors", "Fais le tour du cercle avec ton doigt.", "Le trait sépare l’intérieur de l’extérieur.",
        :inside, ["Touche le fruit à l’intérieur du cercle.", "Touche le fruit sur le trait.", "Touche le fruit à l’extérieur du cercle."], [0, 1, 2, 0, 2, 0, 1]),
      spatial("Devant et derrière", "Regarde vers où la file avance.", "Devant le chat, on se rapproche de la pointe de la flèche.",
        :line, ["La file suit la flèche. Touche le fruit derrière le chat.", nil, "La file suit la flèche. Touche le fruit devant le chat."], [2, 0, 0, 2, 2, 0, 0]),
      spatial("Près et loin", "Pars de la maison et suis le chemin jusqu’à chaque fruit.", "Le trajet le plus court mène au fruit le plus proche.",
        :near, ["Quel fruit est le plus près de la maison ?", nil, "Quel fruit est le plus loin de la maison ?"], [2, 0, 0, 2, 0, 2, 2]),
      skill("Entre deux objets", "Repère les deux objets, puis suis le chemin de l’un à l’autre.", "Entre deux objets, on a un repère de chaque côté.", POINTS) do |_obj, i|
        props = ["ballon", "pomme", "soleil", "poire", "chat"].rotate(i % 5)
        target = [1, 2, 3, 2, 1, 3, 2][i]
        props[target] = %w[feuille fleur étoile poisson banane orange fraise][i]
        names = { "ballon" => "le ballon", "pomme" => "la pomme", "soleil" => "le soleil", "poire" => "la poire", "chat" => "le chat" }
        ask("Touche ce qui est entre #{names.fetch(props[target - 1])} et #{names.fetch(props[target + 1])}.",
          props[target], props, :space, layout: :between, props: props, labels: props, mirror: i.odd?)
      end,
      spatial("Avant et après", "Suis la flèche en partant de sa queue.", "Juste après, c’est le voisin que l’on rencontre en continuant.",
        :path, ["Suis la flèche. Touche le fruit juste avant l’étoile.", nil, "Suis la flèche. Touche le fruit juste après l’étoile."], [0, 2, 0, 2, 2, 0, 0]),
      spatial("À gauche et à droite", "Pose un doigt sur l’arbre et cherche de chaque côté.", "La gauche et la droite dépendent du sens dans lequel tu regardes.",
        :sides, ["Touche le fruit à gauche de l’arbre.", nil, "Touche le fruit à droite de l’arbre."], [0, 2, 2, 0, 2, 0, 2]))
  end

  # M02–M03, tris, motifs, correspondance terme à terme et piège d’espacement.
  def sorting
    shapes = %w[rond triangle carré]
    colors = %w[jaune rouge bleu]
    unit("M02", "Trier et trouver la règle",
      skill("La même couleur", "Regarde la couleur même si la forme change.", "Deux objets différents peuvent avoir la même couleur.", [0, 2, 1, 2, 0, 1, 0]) do |n, i|
        opts = shapes.rotate(i / 3).zip(colors.rotate(n)).map { |x| x.join(" ") }
        model = "#{shapes.rotate(i / 3)[1]} #{colors[n]}"
        ask("Touche la forme de la même couleur que le modèle.", opts[0], opts, :pictures, model: [model], turn: i)
      end,
      skill("L’intrus", "Observe les bords de chaque forme.", "L’intrus n’a pas la forme des autres.", [1, 2, 0, 2, 1, 0, 2]) do |n, i|
        opts = colors.map { |c| "#{shapes[n]} #{c}" } << "#{shapes[(n + 1 + (i / 3) % 2) % 3]} #{colors[i % 3]}"
        ask("Quelle forme est différente des autres ?", opts.last, opts, :pictures, turn: i)
      end,
      skill("Les motifs", "Redis les images dans l’ordre et écoute ce qui se répète.", "Après chaque petit groupe, le même groupe recommence.", %w[ab ab aab abc abb aab abc]) do |pattern, i|
        opts = POINTS.rotate(i).first(3)
        row = (pattern * 3).chars.first(5 + i % 2).map { |c| opts[c.ord - 97] }
        target = row.pop
        ask("Quelle image vient juste après ?", target, opts, :pictures, model: row, gap: true)
      end)
  end

  def matching
    unit("M03", "Comparer des collections",
      skill("Un pour chacun", "Touche une case sous chaque image.", "Chacun doit avoir son jeton, sans jeton en trop.", [3, 2, 4, 3, 5, 4, 2]) do |n, i|
        ask("Touche les cases pour donner un jeton à chaque animal.", n, [*0..5, "hors paire"], :fill,
          capacity: 5, model: n, paired: true, icon: %w[chat poussin poisson lapin tortue oiseau chien][i])
      end,
      skill("Autant malgré l’espace", "Relie les objets du haut à ceux du bas, un à un.", "Écarter les objets ne change pas leur quantité.",
        [[3, 3], [4, 3], [2, 3], [4, 4], [5, 5], [4, 4], [5, 4]]) do |(a, b), i|
        options = ["En haut", "En bas", "Autant"]
        ask("Où y a-t-il le plus de fruits ? S’il y en a autant, touche la balance.",
          options[a == b ? 2 : a > b ? 0 : 1], options, :rows, a: a, b: b, icon: FRUITS[i], wide: i.even?)
      end,
      skill("Un de plus, un de moins", "Fais des paires puis garde un objet tout seul du bon côté.", "Un de plus correspond à un seul objet en trop.", [2, 4, 3, 3, 4, 3, 2]) do |n, i|
        delta = [0, 3, 4].include?(i) ? 1 : -1
        ask("En bas, mets un jeton de #{delta.positive? ? 'plus' : 'moins'} qu’en haut.", n + delta, 0..5, :fill, capacity: 5, model: n, icon: POINTS[i])
      end)
  end

  # Une boîte vide ne montre jamais son pictogramme. Pour passer de la
  # découverte au bilan, on change donc la situation et pas seulement l'objet.
  def zero
    situations = [
      ask("Combien de mangues y a-t-il dans la boîte ?", 0, [0, 1, 5, 10], :frame,
        count: 0, capacity: 10, icon: "mangue", color: 0).merge(source: "CI-MATH-05-PRAC-01 · variante C"),
      ask("Combien de bananes vois-tu dans ces cases ?", 1, [0, 1, 2], :frame,
        count: 1, capacity: 5, icon: "banane", color: 1),
      ask("Combien de poussins vois-tu dans l’enclos du haut ?", 0, [0, 1, 2], :groups,
        a: 0, b: 1, icon: "poussin").merge(source: "CI-MATH-05-IND-01 · adaptation, étape 1"),
      ask("Combien de fleurs vois-tu en tout ?", 10, [0, 1, 10], :frame,
        count: 10, capacity: 10, icon: "fleur", color: 3),
      ask("Combien y a-t-il d’objets dans le cercle ? Touche la bonne carte.", 0, [0, 1, 10], :pictures,
        model: ["la ligne fermée"]).merge(source: "CI-MATH-05-ASMT-A-01"),
      ask("Les oiseaux barrés se sont envolés. Combien en reste-t-il ?", 0, [0, 1, 10], :cross,
        a: 3, b: 3, icon: "oiseau"),
      ask("Combien de poissons nagent dans le bassin du bas ?", 1, [0, 1, 10], :groups,
        a: 0, b: 1, icon: "poisson")
    ]
    skill("Zéro ou des objets", "Regarde bien l’endroit demandé et cherche ce qui s’y trouve encore.",
      "Zéro veut dire qu’il ne reste aucun objet.", situations) { |item| item }
  end

  def counting(capacity)
    small = capacity == 5
    digits = ((small ? 1 : 0)..capacity)
    skills = []
    skills << zero unless small
    skills << skill("Lire une collection", "Touche chaque objet une seule fois en comptant.", "Le dernier nombre que tu dis donne la quantité.", small ? [1, 3, 2, 4, 5, 3, 4] : [6, 8, 9, 7, 8, 10, 7]) do |n, i|
      ask("Combien de fruits vois-tu ?", n, digits, :frame, count: n, capacity: capacity, icon: FRUITS[i])
    end
    skills << skill("Construire une collection", "Touche une case pour y placer une image. Retouche-la pour l’enlever.", "Chaque image compte une fois, quelle que soit sa place.",
      small ? [2, 3, 1, 5, 4, 3, 5] : [7, 10, 6, 8, 9, 7, 8]) do |n, i|
      object = POINTS[i] + (n == 1 ? "" : "s")
      prompt = case i
      when 5 then "Fais pousser #{n} feuilles. Touche une case par feuille."
      when 6 then "Fais apparaître #{n} poissons dans les cases."
      else "Mets #{n} #{object} dans la boîte."
      end
      ask(prompt, n, 0..capacity, :fill, capacity: capacity, token: POINTS[i])
    end
    if small
      skills << skill("La place dans la file", "Pars du côté de l’étoile, puis avance d’une place à la fois.", "Le rang indique la place à partir du départ.", [0, 1, 3, 2, 4, 1, 3]) do |n, i|
        row = FRUITS.rotate(i).first(5)
        ask("Pars de l’étoile. Touche le #{%w[premier deuxième troisième quatrième cinquième][n]} fruit.",
          row[n], row, :rank, row: row, reverse: i.odd?)
      end
    end
    skills << sequence(small ? [[1, 1], [5, -1], [4, -1], [2, 1], [5, -1], [4, -1], [1, 1]] :
      [[10, -1], [3, -1], [8, -1], [6, -1], [9, -1], [5, -1, 2], [7, -1]], "Compléter la suite")
    unit(small ? "M04" : "M05", small ? "De 1 à 5" : "Zéro et les nombres jusqu’à 10", *skills)
  end

  def sequence(params, title)
    skill(title, "Regarde de combien on avance ou on recule à chaque fois.", "Un même pas sépare deux voisins de la suite.", params) do |(start, step, gap), i|
      row = 4.times.map { |j| start + step * j }
      answer = row[gap || [2, 3, 2, 3, 1, 1, 1][i]]
      row[row.index(answer)] = "?"
      ask(row.join("   ·   "), answer).merge(audio: "Trouve le nombre qui manque. #{row.join(', ').sub('?', 'case vide')}.")
    end
  end

  def signs(pairs, title, hint)
    skill(title, hint, "La grande ouverture du signe regarde le nombre le plus grand.", pairs) do |(a, b), i|
      ask("Quel signe convient ?", ["=", ">", "<"][a <=> b], %w[< = >], :compare, a: a, b: b, concrete: i < 2 && [a, b].max <= 10)
    end
  end

  def sort_numbers(rows)
    skill("Ranger les nombres", "Choisis le premier nombre, puis recommence avec ceux qui restent.", "L’ordre décroissant va du plus grand au plus petit.", rows) do |row, i|
      ascending = [0, 3, 4].include?(i)
      order = ascending ? row.sort : row.sort.reverse
      prompt = ascending ? "Touche les nombres du plus petit au plus grand." : "Touche les nombres du plus grand au plus petit."
      ask(prompt, order.join(" "), row.permutation.map { |p| p.join(" ") }, :order, cards: row)
    end
  end

  def ordering
    unit("M06", "Comparer et ranger jusqu’à 10",
      signs([[4, 6], [5, 5], [7, 3], [0, 2], [8, 6], [3, 9], [10, 10]], "Plus petit, plus grand, égal", "Compare les quantités, puis regarde de quel côté ouvrir le signe."),
      skill("Les voisins", "Fais un pas sur la bande des nombres.", "Le voisin vient immédiatement avant ou après.", [3, 8, 7, 5, 9, 1, 0]) do |n, i|
        after = [0, 3, 4, 6].include?(i)
        ask("Quel nombre vient juste #{after ? 'après' : 'avant'} #{n} ?", n + (after ? 1 : -1), 0..10, :digits)
      end,
      sort_numbers([[3, 1, 4], [6, 2, 5], [8, 10, 7], [0, 5, 1], [9, 4, 7, 5], [1, 10, 0, 6], [3, 7, 1]]))
  end

  # M07–M08 : on manipule un tout et deux parties avant l'arrivée du signe +.
  def bonds(title, pairs, whole: false)
    skill(title, "Regarde le grand rond, puis les deux petits ronds.", "Les deux petites parties réunies forment le tout.", pairs) do |(a, b), i|
      parts = [a, whole ? b : "?"]
      ask(whole ? "Combien en tout ?" : "Quelle partie manque ?", whole ? a + b : b, 0..10,
        :bond, total: whole ? "?" : a + b, parts: i.odd? ? parts.reverse : parts, flip: i % 3 == 2)
    end
  end

  def parts
    unit("M07", "Le tout et les parties",
      skill("La partie cachée", "Pars des objets visibles et continue de compter jusqu’au total.", "Les objets cachés font toujours partie du groupe.",
        [[3, 1], [5, 2], [4, 4], [6, 3], [8, 5], [9, 3], [7, 2]]) do |(n, shown), i|
        ask("Il y a #{n} fruits en tout. Combien sont cachés ?", n - shown, 0..9, :hidden, shown: shown, icon: FRUITS[i])
      end,
      bonds("Trouver l’autre partie", [[2, 2], [4, 1], [1, 5], [3, 0], [4, 3], [5, 4], [2, 6]]),
      bonds("Réunir les parties", [[1, 2], [2, 3], [4, 2], [3, 5], [6, 1], [2, 7], [4, 0]], whole: true))
  end

  def ten
    unit("M08", "Les amis de 10",
      skill("Remplir la boîte de dix", "Touche les cases vides une à une.", "Quand chaque case a son fruit, la boîte en contient dix.", [9, 5, 7, 3, 8, 6, 4]) do |n, i|
        ask("Combien de fruits manque-t-il pour remplir la boîte ?", 10 - n, 0..10, :frame, count: n, capacity: 10, icon: FRUITS[i])
      end,
      bonds("Faire dix avec deux parties", [8, 4, 7, 6, 5, 2, 1].map { |a| [a, 10 - a] }),
      skill("Compléter jusqu’à dix", "Imagine deux rangées de cinq et cherche les places libres.", "Deux nombres amis de dix font dix ensemble.", [3, 9, 0, 10, 6, 7, 2]) do |n, i|
        name = %w[Awa Jo Sali Yan Léa Kofi Mia][i]
        ask("#{name} a #{n} billes. Combien lui en manque-t-il pour en avoir 10 ?", 10 - n)
      end)
  end

  # La réponse est dérivée des deux termes, y compris pour les calculs à trou.
  # Un second terme signé permet de mélanger additions et soustractions.
  def calculations(title, method, principle, pairs, mode = :direct)
    skill(title, method, principle, pairs) do |(a, b), i|
      sign = b.negative? ? "−" : "+"
      values = [a, b.abs, a + b]
      hole = case mode
      when :first then 0
      when :second then 1
      when :either then [0, 3, 4].include?(i) ? 1 : 0
      else 2
      end
      answer = values[hole]
      values[hole] = "?"
      left, right, result = values
      expression = "#{left} #{sign} #{right}"
      prompt = mode == :reversed ? "#{result} = #{expression}" : "#{expression} = #{result}"
      read = expression.gsub("?", "quel nombre").sub("−", "moins").sub("+", "plus")
      audio = hole == 2 ? "Combien font #{read} ?" : "#{read} font #{result} ?"
      item = ask(prompt, answer).merge(audio: audio)
      if mode == :bridge
        item[:scene] = { a: a, b: b }
        source = { [9, 5] => "PRAC-02", [9, 2] => "PRAC-01", [8, 5] => "PRAC-05 · variante C",
                   [8, 3] => "PRAC-05", [9, 4] => "ASMT-A-01", [8, 6] => "ASMT-A-02",
                   [7, 5] => "ASMT-A-03", [8, 7] => "ASMT-B-02", [6, 8] => "IND-05" }[[a, b]]
        item[:source] = "CI-MATH-15-#{source}" if source
      end
      item
    end
  end

  def sums
    unit("M09", "Additionner jusqu’à 10",
      skill("Réunir deux groupes", "Commence avec un groupe et compte les fruits de l’autre à la suite.", "Le signe plus réunit les deux quantités.",
        [[2, 1], [3, 2], [4, 3], [0, 6], [5, 4], [2, 6], [8, 0]]) do |(a, b), i|
        ask("#{a} + #{b} = ?", a + b, 0..10, :groups, a: a, b: b, icon: FRUITS[i]).merge(audio: "Combien de fruits en tout ?")
      end,
      calculations("Le signe égal", "Compte les deux groupes à droite.", "Les deux côtés du signe égal disent la même quantité.",
        [[2, 2], [1, 5], [3, 4], [2, 7], [4, 4], [6, 4], [0, 5]], :reversed),
      calculations("Commencer par le plus grand", "Garde le plus grand nombre en tête et avance du plus petit.", "Changer l’ordre des deux nombres ne change pas la somme.",
        [[1, 6], [2, 4], [3, 6], [1, 8], [3, 7], [4, 5], [5, 2]]))
  end

  def differences
    unit("M10", "Soustraire jusqu’à 10",
      skill("Retirer des objets", "Écarte les fruits barrés et compte ceux qui restent.", "Les fruits retirés ne font plus partie du groupe.",
        [[4, 1], [5, 2], [8, 3], [6, 6], [9, 4], [7, 0], [10, 3]]) do |(a, b), i|
        ask("#{a} − #{b} = ?", a - b, 0..10, :cross, a: a, b: b, icon: FRUITS[i]).merge(audio: "On enlève #{b} sur #{a}. Combien reste-t-il de fruits ?")
      end,
      calculations("Trouver l’écart", "Pars du plus petit nombre et compte les pas jusqu’au plus grand.", "L’écart, c’est la distance entre deux nombres.",
        [[5, -4], [7, -5], [10, -8], [8, -7], [9, -6], [6, -4], [9, -8]]),
      calculations("Ajouter ou retirer", "Regarde le signe avant de choisir le sens du déplacement.", "Reculer puis avancer du même nombre ramène au départ.",
        [[8, -6], [2, 6], [7, 2], [7, -3], [10, -7], [6, -2], [3, 5]]))
  end

  def missing
    unit("M11", "Le nombre mystère",
      calculations("L’ajout caché", "Pars de la partie connue et avance jusqu’au tout.", "Les deux nombres ajoutés donnent le total.",
        [[2, 3], [6, 1], [4, 5], [2, 8], [3, 4], [7, 2], [0, 6]], :either),
      calculations("Le retrait caché", "Compte les pas pour reculer du départ à l’arrivée.", "La quantité retirée mesure ce qui a disparu.",
        [[6, -2], [7, -3], [5, -1], [9, -7], [10, -6], [8, -5], [4, -4]], :second),
      calculations("Le départ caché", "Ajoute ce qu’on a enlevé à ce qui reste.", "Remettre les objets retirés redonne la quantité de départ.",
        [[5, -3], [6, -5], [8, -2], [4, -1], [9, -4], [7, -1], [10, -3]], :first))
  end

  def double_skill(extension: false)
    numbers = extension ? [6, -7, -8, 9, 10, 8, -6] : [2, -3, -1, 5, 4, 3, -2]
    skill("Double ou moitié", "Pour doubler, prends deux fois la même quantité. Pour la moitié, partage en deux parts égales.", "Le double d’une moitié redonne le tout.", numbers) do |n, i|
      if n.positive?
        ask("Quel est le double de #{n} ?", 2 * n)
      else
        ask("Quelle est la moitié de #{-2 * n} ?", -n)
      end
    end
  end

  def doubles
    unit("M12", "Doubles et moitiés",
      skill("Deux parts égales", "Donne un fruit à chacun à tour de rôle.", "Quand les parts sont égales, chacun reçoit autant de fruits.", [4, 6, 2, 8, 10, 6, 4]) do |n, i|
        ask("Deux amis se partagent ces fruits à parts égales. Combien chacun en reçoit-il ?", n / 2, 0..5, :frame, count: n, capacity: 10, icon: FRUITS[i])
      end,
      skill("Le fruit qui reste", "Fais des paires et regarde s’il reste un fruit tout seul.", "Une paire peut donner un fruit à chaque ami.", [5, 4, 8, 3, 7, 9, 6]) do |n, i|
        ask("Après un partage égal entre deux amis, combien de fruits restent sans être donnés ?", n % 2, [0, 1, 2], :frame, count: n, capacity: 10, icon: FRUITS[i])
      end, double_skill)
  end

  def bundles(numbers)
    skill("Paquets de dix", "Compte dix pour chaque paquet, puis les bâtons seuls.", "Dix unités forment une dizaine.", numbers) do |n, i|
      opts = [n, n + (n % 10 == 0 ? -1 : 1), n - (n % 10 == 0 ? 10 : 1)]
      ask("Combien de bâtons en tout ?", n, opts, :bundles, tens: n / 10, ones: n % 10)
    end
  end

  def positional(numbers)
    skill("Dizaines et unités", "Écris les dizaines à gauche et les unités à droite.", "La place du chiffre donne sa valeur.", numbers) do |n, i|
      units = { 0 => "aucune unité", 1 => "1 unité" }.fetch(n % 10, "#{n % 10} unités")
      ask("Écris le nombre formé de #{n / 10} dizaines et #{units}.".sub("1 dizaines", "1 dizaine"), n)
    end
  end

  def teens
    unit("M13", "De 11 à 20", bundles([11, 14, 15, 13, 16, 18, 20]),
      positional([12, 17, 11, 19, 14, 20, 13]),
      signs([[12, 15], [14, 13], [16, 16], [20, 19], [11, 18], [17, 15], [16, 20]], "Comparer de 11 à 20", "Compare les dizaines puis les unités."),
      double_skill(extension: true))
  end

  def within_teens
    unit("M14", "Calculer de 10 à 20",
      calculations("Un paquet de dix", "Sépare le paquet de dix des bâtons seuls.", "La dizaine peut être ajoutée ou retirée d’un coup.",
        [[10, 3], [14, -4], [12, -10], [10, 7], [19, -10], [20, -10], [18, -8]]),
      calculations("Calculer avec les unités", "Calcule avec les unités et garde la dizaine.", "Le paquet de dix reste entier quand il y a assez d’unités.",
        [[11, 3], [15, -2], [17, -4], [13, 5], [16, 3], [14, 4], [19, -6]]),
      calculations("La partie manquante", "Regarde le signe puis cherche la distance entre les nombres.", "L’écart donne la quantité ajoutée ou retirée.",
        [[10, 4], [18, -5], [14, -3], [12, 3], [11, 8], [13, 3], [17, -7]], :second))
  end

  def bridge
    unit("M15", "Passer par 10",
      calculations("Partir de neuf", "Complète la boîte jusqu’à dix, puis compte ce qui reste.", "Déplacer une mangue dans la boîte ne change pas le total.",
        [[9, 5], [9, 2], [9, 3], [9, 8], [9, 4], [9, 6], [9, 7]], :bridge),
      calculations("Partir de huit", "Cherche combien de cases sont vides dans la boîte de dix.", "On peut partager le deuxième groupe pour remplir la boîte.",
        [[8, 5], [8, 3], [8, 4], [8, 8], [8, 6], [8, 7], [8, 9]], :bridge),
      calculations("Faire une dizaine", "Fais dix en prenant juste les mangues qui manquent.", "On compte ensuite la dizaine et les mangues restantes.",
        [[7, 4], [6, 5], [7, 6], [6, 8], [7, 5], [6, 7], [7, 7]], :bridge),
      skill("Expliquer le passage par dix", "Cherche la place libre dans la première boîte.", "La partie déplacée complète la dizaine.",
        [[9, 9], [8, 7], [6, 6], [7, 9], [8, 5], [7, 8], [9, 7]]) do |(a, b), i|
        ask("Pour calculer #{a} plus #{b}, combien de mangues dois-tu prendre parmi les #{b} pour compléter la boîte ?", 10 - a,
          1..b, :frame, count: a, capacity: 10, icon: "mangue")
      end)
  end

  def back
    unit("M16", "Soustraire en passant par 10",
      calculations("Reculer en deux temps", "Recule jusqu’à dix, puis enlève la partie qui reste à retirer.", "Les deux petits reculs font ensemble le recul demandé.",
        [[12, -5], [11, -3], [14, -8], [13, -7], [16, -9], [15, -7], [17, -8]]),
      calculations("Remonter jusqu’au total", "Pars du petit nombre, passe par dix et compte tous les pas.", "Chercher l’écart revient à trouver l’ajout manquant.",
        [[8, 6], [9, 4], [5, 7], [7, 8], [6, 5], [8, 9], [9, 9]], :second),
      calculations("Choisir sa méthode", "Regarde le signe puis décide si tu dois passer par dix.", "On peut vérifier une soustraction en ajoutant ce qu’on a retiré.",
        [[13, -5], [12, 4], [14, -2], [7, 5], [12, -8], [18, -9], [14, 5]]))
  end

  def hundred
    unit("M17", "Jusqu’à 100", bundles([23, 40, 35, 52, 61, 48, 37]),
      positional([26, 63, 72, 81, 65, 94, 80]),
      skill("Écrire un nombre entendu", "Redis le nombre et pense aux dizaines puis aux unités.", "Un chiffre peut changer de valeur quand il change de place.",
        [32, 47, 76, 93, 73, 88, 100]) do |n, i|
        word = %w[trente-deux quarante-sept soixante-seize quatre-vingt-treize soixante-treize quatre-vingt-huit cent][i]
        ask("Écris en chiffres le nombre #{word}.", n)
      end,
      skill("Changer de dizaine", "Pense à ce qui se passe entre neuf et dix unités.", "Après neuf unités, on reforme un paquet de dix.", [29, 50, 80, 89, 69, 90, 99]) do |n, i|
        after = [0, 3, 4, 6].include?(i)
        ask("Quel nombre vient juste #{after ? 'après' : 'avant'} #{n} ?", n + (after ? 1 : -1))
      end,
      sequence([[2, 2], [5, 5], [80, -10], [40, -5], [16, 2], [68, 10], [35, 5]], "Compter par bonds"))
  end

  def compare
    unit("M18", "Ranger jusqu’à 100",
      signs([[9, 12], [29, 31], [72, 27], [49, 50], [84, 68], [79, 90], [100, 99]], "Comparer les dizaines", "Cherche d’abord qui a le plus de paquets de dix."),
      signs([[45, 43], [51, 51], [82, 89], [96, 93], [64, 64], [78, 75], [30, 39]], "À dizaine égale", "Si les dizaines sont pareilles, compare les unités."),
      sort_numbers([[23, 32, 12], [50, 49, 54], [67, 76, 66, 77], [90, 99, 89, 98], [41, 14, 44, 40], [100, 9, 90, 19], [52, 25, 51, 61]]),
      skill("Entre deux dizaines", "Enlève les unités pour trouver la dizaine juste en dessous.", "Deux dizaines voisines sont séparées de dix.", [23, 48, 59, 37, 74, 91, 65]) do |n, i|
        low = n / 10 * 10
        ask("Entre quelles dizaines se place #{n} ?", "#{low} et #{low + 10}",
          [low, low - 10, (low == 90 ? low - 20 : low + 10)].map { |v| "#{v} et #{v + 10}" })
      end)
  end

  def columns
    unit("M19", "Le calcul en colonnes",
      calculations("Dizaines entières", "Avance ou recule de plusieurs paquets de dix.", "Les unités ne changent pas.", [[20, 30], [60, -20], [73, -40], [42, 30], [80, 20], [37, 60], [96, -50]]),
      *[1, -1].map do |sign|
        pairs = sign == 1 ? [[23, 14], [42, 25], [54, 23], [31, 46], [65, 24], [27, 32], [51, 38]] :
          [[46, 23], [75, 31], [68, 45], [57, 17], [93, 42], [89, 56], [79, 24]]
        skill(sign == 1 ? "Ajouter sans retenue" : "Retirer sans emprunt", "Calcule les unités ensemble, puis les dizaines ensemble.", "On aligne les chiffres de même valeur.", pairs) do |(a, b), i|
          total = a + sign * b
          ask("Combien font #{a} #{sign == 1 ? 'plus' : 'moins'} #{b} ?", total, [total - 1, total, total + 10, total - 10], :column, a: a, b: sign * b)
        end
      end)
  end

  def stories
    names = %w[Awa Jo Lila Kofi Nia Sali Inès]
    unit("M20", "Les petites histoires",
      skill("Dessiner l’histoire", "Choisis le dessin avec un grand tout et les deux parties de l’histoire.", "La barre entière vaut les deux petites barres ensemble.",
        [[2, 5], [4, 6], [3, 5], [4, 3], [6, 8], [9, 4], [3, 8]]) do |(a, b), i|
        model = "?/#{a}/#{b}"
        ask("#{names[i]} a #{a} billes jaunes et #{b} bleues. Quel dessin permet de trouver le total ?", model,
          [model, "#{a}/?/#{b}", "#{b}/#{a}/?"], :diagrams)
      end,
      skill("Ce qui manque", "Cherche le total et la partie que tu connais.", "La partie cachée avec la partie visible redonne le total.",
        [[6, 4], [9, 3], [8, 5], [10, 6], [14, 7], [13, 5], [17, 8]]) do |(a, b), i|
        ask("#{names[i]} a #{a} mangues. Il y en a #{b} sur la table et les autres dans le sac. Combien dans le sac ?", a - b)
      end,
      skill("Comparer deux quantités", "Fais des paires et regarde de combien la plus grande barre dépasse.", "La partie qui dépasse donne la différence.",
        [[7, 4], [9, 5], [6, 2], [8, 3], [13, 8], [16, 9], [11, 7]]) do |(a, b), i|
        ask("#{names[i]} a #{a} billes et Tom en a #{b}. Combien de billes #{names[i]} a-t-elle de plus ?".sub(/(Kofi|Jo) a-t-elle/, '\1 a-t-il'), a - b,
          [a - b, a - b + 1, b, a].uniq, :bars, a: a, b: b)
      end,
      skill("Remonter la comparaison", "Repère qui en a le plus avant de choisir ton calcul.", "La grande quantité est la petite quantité avec l’écart en plus.",
        [[8, 3], [4, 5], [5, 3], [9, 4], [15, 7], [7, 6], [6, 8]]) do |(n, diff), i|
        more = [0, 3, 4].include?(i)
        ask("#{names[i]} a #{n} crayons. C’est #{diff} de #{more ? 'plus' : 'moins'} que Tom. Combien Tom en a-t-il ?", more ? n - diff : n + diff)
      end,
      skill("Les informations utiles", "Cherche si tu connais le nombre de fruits de chaque sorte.", "Une information sur les paniers ne donne pas le nombre de fruits.",
        [nil, 4, 2, nil, nil, 5, 6]) do |n, i|
        a = [8, 9, 7, 4, 6, 5, 3][i]
        ask("#{names[i]} met #{a} mangues et #{n || 'des'} oranges dans 2 paniers. Combien de fruits en tout ?",
          n ? a + n : "On ne sait pas", [a + 2, a + (n || 3), a, "On ne sait pas"].uniq)
      end)
  end

  def geometry
    lines = ["la ligne fermée", "la ligne droite", "la ligne brisée ouverte", "la ligne courbe ouverte"]
    flat = ["le triangle", "le carré", "le rectangle allongé", "le disque"]
    solids = ["la boule", "le cube", "le pavé allongé", "le cylindre"]
    unit("M21", "Formes et chemins",
      skill("Suivre une ligne", "Suis chaque ligne du bout du doigt.", "Une ligne fermée revient au point de départ.", [0, 1, 2, 0, 3, 2, 1]) do |n, i|
        prompt = case i
        when 3 then "Sur quelle ligne peux-tu revenir au départ sans faire demi-tour ?"
        when 5 then "Quelle ligne fait un zigzag sans se fermer ?"
        when 6 then "Quelle ligne peux-tu tracer d’un seul trait avec une règle ?"
        else "Touche #{lines[n]}."
        end
        ask(prompt, lines[n], i < 2 ? lines.first(3) : lines, :pictures, turn: i)
      end,
      skill("Les formes planes", "Suis le contour et repère les coins.", "Tourner une forme ne change pas ses côtés.", [0, 3, 1, 0, 2, 1, 3]) do |n, i|
        prompt = case i
        when 3 then "Quelle forme a trois coins ?"
        when 5 then "Quelle forme a quatre côtés tous aussi longs ?"
        when 6 then "Quelle forme n’a aucun coin ?"
        else "Touche #{flat[n]}."
        end
        ask(prompt, flat[n], flat, :pictures, turn: i)
      end,
      skill("Les solides", "Imagine ce qui roule et ce qui peut se poser sur une face plate.", "La forme des faces aide à reconnaître un solide.", [0, 1, 2, 3, 3, 2, 1]) do |n, i|
        prompt = case i
        when 4 then "Quel solide a deux faces rondes et plates ?"
        when 5 then "Quel solide a la forme d’une boîte à chaussures allongée ?"
        when 6 then "Quel solide a six faces carrées ?"
        else "Touche #{solids[n]}."
        end
        ask(prompt, solids[n], i < 2 ? solids.first(3) : solids, :pictures, turn: i)
      end,
      skill("L’empreinte d’un solide", "Imagine la face du dessous couverte de peinture.", "Le tampon laisse une trace qui a la forme de sa face.", [1, 2, 3, 1, 2, 3, 1]) do |n, i|
        prompt = case i
        when 3 then "Quelle forme a la face du cube posée sur la table ?"
        when 4, 5 then "Trempe le dessous de ce solide dans la peinture. Quelle trace laisse-t-il sur la feuille ?"
        when 6 then "Quelle forme obtiens-tu en dessinant le tour d’une face de ce cube ?"
        else "Quelle trace laisse le dessous de ce solide ?"
        end
        ask(prompt, flat[n], i < 2 ? flat.drop(1) : flat, :pictures, model: [solids[n]], turn: i)
      end,
      skill("Copier sur le quadrillage", "Repère la ligne et la colonne de chaque point.", "La même case garde la même place dans les deux grilles.",
        [[0, 1], [2, 5], [3, 6, 7], [0, 4, 8], [1, 4, 7], [1, 3, 4], [4, 5, 8]]) do |cells, i|
        ask("Touche les mêmes cases dans la grille vide.", cells.join(" "), (0..8).to_a.combination(cells.size).map { |a| a.join(" ") }, :copy, cells: cells)
      end,
      skill("Suivre les flèches", "Pars de l’étoile et avance d’une case par flèche.", "Chaque flèche dit dans quel sens faire le prochain pas.",
        [[0, "→→↓"], [14, "↑←"], [3, "↓↓←"], [15, "←↑↑"], [4, "→↓→↓"], [12, "↑↑→→"], [2, "↓←↓"]]) do |(start, arrows), i|
        finish = start + arrows.chars.sum { |c| { "→" => 1, "←" => -1, "↓" => 4, "↑" => -4 }.fetch(c) }
        ask("Pars de l’étoile. Suis les flèches et touche la case d’arrivée.", finish, 0..15, :grid, start: start, arrows: arrows)
      end)
  end

  def measures
    days = %w[lundi mardi mercredi jeudi vendredi samedi dimanche]
    unit("M22", "Mesures, jours et monnaie",
      skill("Mesurer avec une bande", "Pars du début et pose les bandes bout à bout.", "Il faut des bandes de même longueur, sans trou ni chevauchement.", [3, 2, 4, 6, 5, 7, 8]) do |n, i|
        ask("Combien de bandes bleues pour couvrir le ruban ?", n, 0..10, :ribbon, length: n)
      end,
      skill("Construire une longueur", "Commence au point vert et pose tes bandes à la suite.", "Une bande est toujours la même unité de longueur.", [2, 3, 5, 7, 1, 6, 4]) do |n, i|
        ask("Construis une ligne de #{n} bandes à partir du point vert.".sub("1 bandes", "1 bande"), n, 0..10, :ribbon)
      end,
      skill("La balance", "Compare la hauteur des deux plateaux.", "Un objet plus lourd tire son plateau vers le bas.", [-1, 1, 0, 1, -1, 0, -1]) do |tilt, i|
        options = ["Même poids", "Bleue", "Jaune"]
        lighter = (3..5).cover?(i)
        prompt = if lighter
          "Quelle boîte est la plus légère ?"
        elsif i == 6
          "Quelle boîte fait descendre son plateau ?"
        else
          "Quelle boîte est la plus lourde ?"
        end
        ask(prompt, options[lighter ? -tilt : tilt], options, :scale, tilt: tilt, size: [0, 1, 2, 0, 2, 1, 1][i])
      end,
      skill("Les contenances", "Verse l’eau dans des verres identiques puis compte les verres remplis par chaque bouteille.", "Le récipient qui remplit le plus de verres contient le plus d’eau.",
        [[3, 2], [2, 4], [3, 3], [2, 5], [4, 5], [5, 3], [4, 4]]) do |(a, b), i|
        opts = ["Autant", "Rouge", "Bleue"]
        ask("Touche les deux bouteilles pour verser l’eau. Laquelle contient le plus d’eau ?", opts[a <=> b], opts, :pour, a: a, b: b)
      end,
      skill("Les jours de la semaine", "Redis les jours en commençant par lundi.", "Après dimanche, une nouvelle semaine commence.", [0, 4, 2, 6, 6, 5, 1]) do |n, i|
        after = [0, 3, 5, 6].include?(i)
        answer = days[(n + (after ? 1 : -1)) % 7]
        direction = after ? "après" : "avant"
        ask("Quel jour vient juste #{direction} #{days[n]} ?", answer, days).merge(
          principle: "#{answer.capitalize} vient juste #{direction} #{days[n]}.")
      end,
      skill("Payer le prix exact", "Commence par une grande pièce puis complète avec les petites.", "C’est la valeur des pièces qui compte.", [6, 8, 12, 16, 13, 19, 14]) do |n, i|
        ask("Touche les pièces pour payer exactement #{n} francs.", n, 0..24, :coins, coins: [10, 5, 5, 1, 1, 1, 1])
      end,
      skill("Comparer deux porte-monnaie", "Calcule la valeur de chaque porte-monnaie avant de comparer.", "Plus de pièces ne veut pas toujours dire plus d’argent.",
        [[[5], [1, 1, 1]], [[5, 5], [10]], [[5, 1], [10]], [[10, 5], [5, 5]], [[10, 5], [5, 1, 1, 1, 1, 1, 1]], [[1, 5, 5], [10, 1]], [[5, 5], [10, 1]]]) do |(a, b), i|
        opts = ["Autant", "En haut", "En bas"]
        ask("Où y a-t-il le plus d’argent ?", opts[a.sum <=> b.sum], opts, :purses, a: a, b: b)
      end)
  end
end
