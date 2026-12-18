# frozen_string_literal: true

module Ci
  # Adaptations mobiles des fiches meka_01/programme/lecture_ci/unites/L01…L12.
  # Les formes A et B d'un même acquis sont deux scènes indépendantes.
  # La parole du narrateur reste distincte du texte à déchiffrer (scene[:text]).
  class Lecture
    ROLES = %w[PRAC PRAC IND IND ASMT ASMT RET].freeze

    class << self
      def units
        [rencontre, syllabes, histoire, recit, lettres, combiner,
         formes, phrases, consonnes, personnages, liaisons, ecrire]
      end

      private

      def unit(code, title, *skills)
        { code: code, title: title, skills: skills }
      end

      def skill(title, method, principle, rows, &build)
        raise ArgumentError, title unless rows.size == ROLES.size

        items = rows.each_with_index.map do |row, index|
          build.call(*row).merge(kind: ROLES.fetch(index))
        end
        { title: title, method: method, principle: principle, items: items }
      end

      def card(prompt, hint, choices, audio: nil, source: nil, **scene)
        answer, * = choices
        { ui: "lecture", prompt: prompt, hint: hint, options: choices,
          answer: answer, scene: scene, audio: audio, source: source }.compact
      end

      def who(title, rows)
        skill(title, "Réécoute l’histoire et touche le portrait de la bonne personne.",
              "Chaque prénom te dit de qui on parle.", rows) do |story, question, names, source|
          card(question, "Écoute le prénom qui va avec l’action. Tu peux écouter chaque portrait.",
               names.split, audio: "#{story} #{question}", people: true, source: source)
        end
      end

      def pictures(title, method, principle, rows)
        skill(title, method, principle, rows) do |question, names, icons|
          card(question, method, names.split, pictures: names.split.zip(icons.split).sort)
        end
      end

      def beats(rows, words: false)
        unit = words ? "mot" : "syllabe"
        title = words ? "Les mots de la phrase" : "Les syllabes d’un mot"
        method = words ? "Avance d’un jeton à chaque mot, même les petits." : "Dis le mot lentement et frappe dans tes mains à chaque syllabe."
        why = words ? "Un seul mot peut avoir plusieurs syllabes." : "Une syllabe se dit d’un seul élan."
        skill(title, method, why, rows) do |spoken, count, source|
          prompt = "Pose un jeton par #{unit}."
          card(prompt, method, [count.to_s, *%w[1 2 3 4 5]].uniq,
               counter: unit, audio: "#{prompt} Écoute. #{spoken}.", source: source)
        end
      end

      def ordered(title, rows)
        skill(title, "Écoute toute l’histoire, puis touche les objets dans le même ordre.",
              "Les mots « puis » et « ensuite » annoncent ce qui vient après.", rows) do |story, names, icons, source|
          prompt = "Touche les objets dans l’ordre de l’histoire."
          tokens = names.split
          card(prompt, "Quel objet entends-tu en premier ? Puis lequel vient juste après ?",
               tokens.permutation.map { |p| p.join(" · ") }, audio: "#{story} #{prompt}",
               order: " · ", pictures: tokens.zip(icons.split).sort, source: source)
        end
      end

      def rencontre
        unit("L01", "Bonjour, les amis !",
          who("Qui dit bonjour ?", [
            ["Jo attend sous l’arbre. Binta regarde le ciel. Aya arrive et dit bonjour à Jo.", "Qui a dit bonjour ?", "Aya Jo Binta", "CI-READ-01-PRAC-01"],
            ["Awa s’assoit. Léa dit bonjour à Sami.", "À qui Léa dit-elle bonjour ?", "Sami Awa Léa"],
            ["Kimi attend. Tola regarde le chemin. Rina arrive et dit bonjour à Kimi.", "Qui a dit bonjour ?", "Rina Kimi Tola", "CI-READ-01-IND-01"],
            ["Kimi arrive et dit bonjour à Tola. Rina sourit.", "À qui Kimi dit-il bonjour ?", "Tola Rina Kimi", "CI-READ-01-IND-01"],
            ["Ina se repose. Kofi regarde un oiseau. Domi arrive et dit bonjour à Ina.", "Qui a dit bonjour ?", "Domi Ina Kofi", "CI-READ-01-ASMT-A-01"],
            ["Sami arrive et dit bonjour à Mado. Fari joue.", "À qui Sami dit-il bonjour ?", "Mado Fari Sami", "CI-READ-01-ASMT-B-01"],
            ["Akim attend près du mur. Bolo arrive et dit bonjour à Fifi.", "Qui a dit bonjour ?", "Bolo Fifi Akim", "CI-READ-01-RET-01"]
          ]),
          pictures("Les objets familiers", "Écoute le nom de chaque image, puis retrouve l’objet demandé.",
                   "Même si l’image change de place, son nom reste le même.", [
            ["Touche le sac.", "sac ballon chaise", "🎒 ⚽ 🪑"],
            ["Montre le livre.", "livre fleur lit", "📖 🌺 🛏️"],
            ["Où est le seau ?", "seau balai clé", "🪣 🧹 🔑"],
            ["Trouve le chapeau.", "chapeau parapluie lunettes", "👒 ☂️ 👓"],
            ["Montre la lampe.", "lampe verre cuillère", "💡 🥛 🥄"],
            ["Trouve la tortue.", "tortue poisson chat", "🐢 🐟 🐈"],
            ["Montre le vélo.", "vélo voiture bus", "🚲 🚗 🚌"]
          ]),
          skill("Le livre à l’endroit", "Regarde le ciel et le sol sur la couverture.",
                "Le ciel est en haut de l’image et le sol en bas.",
                %w[🐈 🐘 🦆 🐐 🌳 🚴🏾 🐕]) do |cover|
            card("Quel livre est à l’endroit ?", "Où est le soleil ? Cherche le dessin où il est en haut.",
                 ["à l’endroit", "couché", "à l’envers"], book: cover)
          end)
      end

      def syllabes
        unit("L02", "Les sons des mots",
          beats([
            ["sac", 1], ["balai", 2], ["pain", 1], ["papillon", 3],
            ["domino", 3, "CI-READ-02-ASMT-A-02"], ["bâton", 2, "CI-READ-02-ASMT-B-02"],
            ["ananas", 3, "CI-READ-02-RET-02"]
          ]),
          pictures("Le tout premier son", "Écoute le début du mot, puis le début de chaque nom d’image.",
                   "Deux mots peuvent commencer par le même son et finir différemment.", [
            ["Quel mot commence comme « moto » ?", "main vélo soleil", "✋ 🚲 ☀️"],
            ["Quel mot commence comme « lune » ?", "lion chat banane", "🦁 🐈 🍌"],
            ["Quel mot commence comme « bateau » ?", "ballon tomate citron", "⚽ 🍅 🍋"],
            ["Quel mot commence comme « café » ?", "clé lampe mangue", "🔑 💡 🥭"],
            ["Quel mot commence comme « papa » ?", "poupée vélo chat", "🪆 🚲 🐈"],
            ["Quel mot commence comme « fête » ?", "fil poire lit", "🧵 🍐 🛏️"],
            ["Quel mot commence comme « dé » ?", "dent souris main", "🦷 🐁 ✋"]
          ]),
          skill("Le sens de la ligne", "Pose ton doigt à gauche, puis va vers la droite.",
                "En français, une ligne commence à gauche et finit à droite.", [
            ["Le chat dort", 0], ["Mila lave Toto", 2], ["Le bus roule", 0],
            ["Fati rit ici", 2], ["Le poisson nage", 0], ["Le canard marche", 2], ["Awa joue ici", 0]
          ]) do |line, index|
            words = line.split
            card(index.zero? ? "Où commence la ligne ?" : "Où finit la ligne ?",
                 "Suis la ligne de gauche à droite.", words.rotate(index), line: words)
          end)
      end

      def histoire
        unit("L03", "Deux moments d’une histoire",
          ordered("D’abord et après", [
            ["Nana range son chapeau. Après, elle ferme son sac.", "chapeau sac", "👒 🎒"],
            ["Ami prend une pomme, puis elle ouvre le livre.", "pomme livre", "🍎 📖"],
            ["Lila déplace la chaise, puis elle ouvre la porte.", "chaise porte", "🪑 🚪"],
            ["Ali pose sa clé. Ensuite, il prend la cuillère.", "clé cuillère", "🔑 🥄"],
            ["Awa accroche son foulard, puis elle pose son éventail.", "foulard éventail", "🧣 🪭", "CI-READ-03-ASMT-A-01"],
            ["Malo range le balai, puis il ferme la fenêtre.", "balai fenêtre", "🧹 🪟", "CI-READ-03-ASMT-B-01"],
            ["Amé pose son livre et enlève sa casquette.", "livre casquette", "📖 🧢", "CI-READ-03-RET-01"]
          ]),
          beats([
            ["Ali rit", 2], ["Le bébé dort", 3], ["Toto joue", 2], ["Lili prend le sac", 4],
            ["Mila lave son bol", 4, "CI-READ-03-ASMT-A-04"],
            ["Le bidon roule", 3, "CI-READ-03-ASMT-B-04"],
            ["Awa mange une mangue", 4, "CI-READ-03-RET-04"]
          ], words: true),
          pictures("Le détail de l’histoire", "Ferme les yeux, imagine la scène et retrouve le détail demandé.",
                   "Une petite précision peut changer le sens de l’histoire.", [
            ["Tata pose un bol et deux verres. Montre les verres.", "deux trois un", "🥛🥛 🥛🥛🥛 🥛"],
            ["Lili prend sa balle verte. Laquelle est à elle ?", "verte jaune rouge", "🟢 🟡 🔴"],
            ["Awa donne une mangue à Lala. Combien en donne-t-elle ?", "une deux trois", "🥭 🥭🥭 🥭🥭🥭"],
            ["Ali range la voiture rouge. Montre sa voiture.", "rouge bleue jaune", "🚗 🚙 🚕"],
            ["Tola met sa casquette. Que porte Tola ?", "casquette lunettes chapeau", "🧢 👓 👒"],
            ["Binta ouvre son parapluie. Que tient Binta ?", "parapluie chapeau sac", "☂️ 👒 🎒"],
            ["Sami apporte trois seaux. Montre les seaux.", "trois un deux", "🪣🪣🪣 🪣 🪣🪣"]
          ]))
      end

      def recit
        unit("L04", "Trois moments d’un récit",
          who("Qui fait l’action ?", [
            ["Dina saute. Roméo joue. Awa lance la balle.", "Qui lance la balle ?", "Awa Roméo Dina"],
            ["Mimi ouvre la porte. Lili rit. Ayo se lève.", "Qui ouvre la porte ?", "Mimi Lili Ayo"],
            ["Fati regarde le jeu. Tomi s’assoit. Ayo pousse la boîte, touche le mur et plie le pagne.", "Qui plie le pagne ?", "Ayo Fati Tomi", "CI-READ-04-IND-01"],
            ["Baba court. Lila range le banc. Kadi prend le seau.", "Qui range le banc ?", "Lila Kadi Baba"],
            ["Dami s’assoit. Kofi regarde. Awa lève le drapeau, pose un chapeau et sourit.", "Qui lève le drapeau ?", "Awa Kofi Dami", "CI-READ-04-ASMT-A-01"],
            ["Jo applaudit. Mila sourit. Faro ouvre la boîte, pose le cahier et lève la main.", "Qui ouvre la boîte ?", "Faro Mila Jo", "CI-READ-04-ASMT-B-01"],
            ["Dalo applaudit. Lina regarde. Binta étend la nappe, pose le bol et s’assoit.", "Qui étend la nappe ?", "Binta Dalo Lina", "CI-READ-04-RET-01"]
          ]),
          ordered("Les trois objets", [
            ["Tata ouvre la porte. Elle pose son sac, puis son chapeau.", "porte sac chapeau", "🚪 🎒 👒"],
            ["Toto prend la banane, la pomme et enfin la mangue.", "banane pomme mangue", "🍌 🍎 🥭"],
            ["Yaya plie le foulard, puis elle pose le seau. À la fin, elle touche la chaise.", "foulard seau chaise", "🧣 🪣 🪑"],
            ["Mimi lave le bol. Ensuite, elle range la cuillère et sort le lait.", "bol cuillère lait", "🥣 🥄 🥛"],
            ["Lala secoue la bouteille. Ensuite, elle lève le drapeau. À la fin, elle pose le chapeau.", "bouteille drapeau chapeau", "🍼 🚩 👒", "CI-READ-04-ASMT-A-02"],
            ["Sami lance la balle. Ensuite, il ouvre le cahier. À la fin, il lève le bâton.", "balle cahier bâton", "⚽ 📓 🦯", "CI-READ-04-ASMT-B-02"],
            ["Dalo touche le tambour, pose sa casquette, puis ferme son livre.", "tambour casquette livre", "🥁 🧢 📖"]
          ]),
          pictures("À quoi ça sert ?", "Imagine le geste que tu veux faire. Quel objet te faut-il ?",
                   "La fonction d’un objet, c’est ce qu’on peut faire avec lui.", [
            ["Je veux jouer au foot. Que me faut-il ?", "ballon banane fleur", "⚽ 🍌 🌸"],
            ["Je veux ouvrir un cadenas. Quel objet me faut-il ?", "clé bol livre", "🔑 🥣 📖"],
            ["Je veux me laver les mains. Avec quoi vais-je les savonner ?", "savon tomate crayon", "🧼 🍅 ✏️"],
            ["Je veux balayer la cour. Quel objet vais-je prendre ?", "balai chaise lampe", "🧹 🪑 💡"],
            ["Quel objet sert à couper une mangue ?", "couteau verre assiette", "🔪 🥛 🍽️"],
            ["Quel objet protège mon pied ?", "chaussure casquette lunettes", "👟 🧢 👓"],
            ["Il fait nuit. Comment éclairer ma chambre ?", "lampe sac livre", "💡 🎒 📖"]
          ]))
      end

      # Les syllabes isolées sont ancrées dans un mot connu. Les choix restent
      # silencieux pour que le lecteur doive lui-même décoder les distracteurs.
      def sounds(title, rows, letter: false)
        prompt = letter ? "Trouve la lettre du son entendu." : "Trouve la syllabe entendue."
        method = letter ? "Redis le mot et écoute le son demandé." : "Redis la syllabe, puis lis chaque carte de gauche à droite."
        skill(title, method, "Chaque lettre a sa place dans le son que tu lis.", rows) do |cue, names, source|
          card(prompt, method, names.split, audio: "#{prompt} #{cue}.", source: source)
        end
      end

      def dictation(title, rows)
        skill(title, "Touche les lettres une à une, puis relis ce que tu as écrit.",
              "Les mêmes lettres dans un autre ordre ne se lisent pas de la même façon.", rows) do |spoken, word, source|
          prompt = "Écris ce que tu entends."
          card(prompt, "Redis le premier son, pose sa lettre, puis continue.",
               word.chars.permutation.map(&:join).uniq, order: "", audio: "#{prompt} #{spoken}.", source: source)
        end
      end

      def read_label(title, rows)
        skill(title, "Lis le mot tout bas, puis cherche l’image qui va avec.",
              "Une fois les sons réunis, tu peux reconnaître le nom de l’objet.", rows) do |label, names, icons, source|
          card("Quelle image va avec ce mot ?", "Lis le début, puis la fin. Dis le mot en entier.",
               names.split, text: label, pictures: names.split.zip(icons.split).sort, source: source)
        end
      end

      def fill(title, method, why, rows)
        skill(title, method, why, rows) do |sentence, names, source|
          card("Complète la phrase.", method, names.split, text: sentence, source: source)
        end
      end

      def read(title, method, rows)
        skill(title, method, "Les mots du texte te permettent de vérifier ta réponse.", rows) do |text, question, names, source|
          card(question, method, names.split, text: text, source: source)
        end
      end

      def lettres
        unit("L05", "Mes premières lettres",
          sounds("Les lettres a, l, t, o", [
            ["Le premier son du mot ananas", "a l o"],
            ["Le premier son de tomate", "t a l"],
            ["Le premier son de lune", "l t o a"],
            ["Le premier son du mot olive", "o t a l"],
            ["Le dernier son de moto", "o t a l", "CI-READ-05-ASMT-A-01"],
            ["Le premier son du mot ananas", "a o l t", "CI-READ-05-ASMT-B-01"],
            ["Le premier son du mot auto", "o l a t", "CI-READ-05-RET-01"]
          ], letter: true),
          sounds("La syllabe à l’endroit", [
            ["La, comme le début de lapin", "la al ta"],
            ["Al, comme le début du mot album", "al la ol"],
            ["Ta, comme le début de tapis", "ta at la"],
            ["Lo, comme le début de loto", "lo ol to"],
            ["At, comme le début du mot atlas", "at ta ot", "CI-READ-05-ASMT-A-03"],
            ["Al, comme le début du mot alphabet", "al la ol", "CI-READ-05-ASMT-B-03"],
            ["La, comme le début de lavabo", "la ta al", "CI-READ-05-RET-02"]
          ]),
          dictation("De la voix aux lettres", [
            ["La", "la"], ["Ta", "ta"], ["Loto", "loto"], ["Tola", "tola"],
            ["Lota", "lota", "CI-READ-05-ASMT-A-04"], ["Talo", "talo", "CI-READ-05-ASMT-B-04"],
            ["Lato", "lato", "CI-READ-05-RET-03"]
          ]))
      end

      def combiner
        unit("L06", "Les sons de p, i, b et é",
          sounds("Entendre p ou b", [
            ["Pa, comme papa", "pa ba ap"], ["Bo, comme le début de bobo", "bo po ob"],
            ["Pi, comme le début de pile", "pi bi ip"], ["Bé, comme bébé", "bé pé ba"],
            ["Bi, comme le début de bidon", "bi pi ib", "CI-READ-06-ASMT-A-02"],
            ["Pi, comme le début de pirate", "pi bi ip", "CI-READ-06-ASMT-B-02"],
            ["Ap, comme le début du mot aptitude", "ap pa ab", "CI-READ-06-RET-01"]
          ]),
          dictation("Écrire des syllabes", [
            ["Pi", "pi"], ["Bé", "bé"], ["Papi", "papi"], ["Bébé", "bébé"],
            ["Bapi", "bapi", "CI-READ-06-ASMT-A-05"], ["Piba", "piba", "CI-READ-06-ASMT-B-05"],
            ["Lipo", "lipo", "CI-READ-06-RET-05"]
          ]),
          read_label("Du mot à l’image", [
            ["bol", "bol livre bébé", "🥣 📖 👶🏾"],
            ["bébé", "bébé papa télé", "👶🏾 👨🏾 📺"],
            ["papa", "papa bébé bol", "👨🏾 👶🏾 🥣"],
            ["papi", "papi bébé télé", "👴🏾 👶🏾 📺"],
            ["polo", "polo télé bébé", "👕 📺 👶🏾", "CI-READ-06-ASMT-A-06"],
            ["télé", "télé bol polo", "📺 🥣 👕", "CI-READ-06-ASMT-B-06"],
            ["épi", "épi bol papa", "🌽 🥣 👨🏾"]
          ]))
      end

      def formes
        unit("L07", "Petites et grandes lettres",
          skill("La majuscule et la minuscule", "Cherche la même lettre écrite dans l’autre forme.",
                "Une lettre peut s’écrire en majuscule ou en minuscule.", [
            ["a", "A L O"], ["L", "l o t"], ["t", "T A L"], ["A", "a l t"],
            ["o", "O A T", "CI-READ-07-ASMT-A-01"], ["T", "t o a", "CI-READ-07-ASMT-B-01"],
            ["L", "l a t", "CI-READ-07-RET-01"]
          ]) do |shown, names, source|
            card("Retrouve la même lettre.", "Dis le nom de la lettre. Cherche-la dans l’autre écriture.",
                 names.split, text: shown, source: source)
          end,
          sounds("Les syllabes avec m, d et u", [
            ["Mi, comme midi", "mi bi pi", "CI-READ-07-PRAC-01"],
            ["Du, comme le début de duvet", "du bu lu"], ["Ma, comme le début de maman", "ma ba pa"],
            ["Dé, comme le début de déjà", "dé té bé"], ["Lu, comme le début de lune", "lu tu mu"],
            ["Tu, comme le début de tulipe", "tu du lu"], ["De, comme le début de demain", "de te me"]
          ]),
          skill("Le, la ou l’", "Lis le mot et essaie de dire le petit mot juste avant.",
                "Devant une voyelle, le ou la devient l’ dans ces groupes.", [
            ["bol", "le"], ["moto", "la"], ["télé", "la"], ["dé", "le"],
            ["ami", "l’", "CI-READ-07-ASMT-A-05"], ["épi", "l’", "CI-READ-07-ASMT-B-05"],
            ["polo", "le", "CI-READ-07-RET-02"]
          ]) do |noun, article, source|
            card("Quel petit mot va devant ?", "Regarde la première lettre, puis essaie de dire le groupe.",
                 [article, "le", "la", "l’"].uniq, text: "___ #{noun}", source: source)
          end)
      end

      def phrases
        unit("L08", "De petits mots dans la phrase",
          sounds("Nouveaux sons et accent grave", [
            ["Na, comme le début de navire", "na ma an"], ["Sa, comme le début de savon", "sa fa as"],
            ["Fi, comme le début de filet", "fi si if"], ["Fè, comme le début de fête", "fè fé tè"],
            ["Mu, comme le début de musique", "mu nu du", "CI-READ-08-ASMT-A-01"],
            ["Tu, comme le début de tunnel", "tu du lu", "CI-READ-08-ASMT-B-01"],
            ["Tè, comme le début de terre", "tè té dè", "CI-READ-08-RET-01"]
          ]),
          fill("Un, une, a ou est", "Essaie chaque petit mot et relis la phrase entière.",
               "Le petit mot indique par exemple ce que quelqu’un a ou comment il est.", [
            ["Ali ___ un bol.", "a est une"], ["Papa a ___ moto.", "une un est"],
            ["Le bébé ___ né.", "est a une", "CI-READ-08-IND-02"], ["Ali a ___ dé.", "un une a"],
            ["Toto ___ poli.", "est a un", "CI-READ-08-ASMT-A-04"],
            ["Le bol ___ sali.", "est a un", "CI-READ-08-ASMT-B-04"],
            ["Papa a ___ polo.", "un une est", "CI-READ-08-RET-02"]
          ]),
          read("Lire sur deux lignes", "Lis la ligne du haut puis reprends à gauche sur la ligne du bas.", [
            ["Ali a un dé.\nLili a une moto.", "Qui a une moto ?", "Lili Ali Papa"],
            ["Papa a un bol.\nToto a un fil.", "Qui a un bol ?", "Papa Toto Lili"],
            ["Lili a un dé.\nAli a une télé.", "Qui a un dé ?", "Lili Ali Toto"],
            ["Toto a un bol.\nPapa a un épi.", "Qui a un épi ?", "Papa Toto Ali"],
            ["Toto a un dé.\nAli a un bol.", "Qui a un dé ?", "Toto Ali Lili"],
            ["Lili a un bol.\nToto a un fil.", "Qui a un fil ?", "Toto Lili Ali"],
            ["Ali a un fil.\nPapa a un polo.", "Qui a un fil ?", "Ali Papa Toto"]
          ]))
      end

      def consonnes
        unit("L09", "Les lettres qu’on entend",
          sounds("Distinguer v, f, g et j", [
            ["Vi, comme le début de vide", "vi fi bi", "CI-READ-09-PRAC-01"],
            ["Fa, comme le début de famille", "fa va ba"], ["Ga, comme le début de gâteau", "ga ka ja"],
            ["Ji, comme le début de girafe", "ji vi fi"], ["Va, comme le début de valise", "va fa ba", "CI-READ-09-ASMT-A-01"],
            ["Ju, comme jus", "ju vu gu", "CI-READ-09-ASMT-B-01"], ["Vo, comme le début de voler", "vo fo bo"]
          ]),
          skill("La lettre muette", "Lis le mot tout bas, puis vérifie sa dernière lettre.",
                "Certaines lettres s’écrivent sans se prononcer.", [
            ["pot", "t"], ["dos", "s"], ["lit", "t"], ["colis", "s"],
            ["tapis", "s", "CI-READ-09-ASMT-A-02"], ["nid", "d", "CI-READ-09-ASMT-B-02"],
            ["salut", "t"]
          ]) do |word, letter, source|
            card("Quelle lettre ne s’entend pas ?", "Compare ce que tu dis et ce que tu vois.",
                 [letter, *word.chars].uniq, text: word, source: source)
          end,
          read_label("Les mots avec c et k", [
            ["le sac", "sac bol lune", "🎒 🥣 🌙"], ["le café", "café lait eau", "☕ 🥛 💧"],
            ["le coco", "coco kiwi poire", "🥥 🥝 🍐"], ["le cube", "cube rond étoile", "🧊 🟢 ⭐"],
            ["le képi", "képi sac vélo", "🧢 🎒 🚲"], ["le colis", "colis livre sac", "📦 📖 🎒"],
            ["le lac", "lac banane citron", "🌊 🍌 🍋"]
          ]))
      end

      def personnages
        unit("L10", "Il ou elle ?",
          fill("Le petit e de la fin", "Regarde si tu lis un ou une avant le mot.",
               "Le e de amie se voit à l’écrit, même si tu ne l’entends pas.", [
            ["Lili a un ___.", "ami amie jolie"], ["Fati a une ___.", "amie ami joli"],
            ["Toto a une ___.", "amie ami joli", "CI-READ-10-IND-01"], ["Lola a un ___.", "ami amie polie"],
            ["Ali est un ___ de Fati.", "ami amie jolie", "CI-READ-10-ASMT-A-01"],
            ["Mila est une ___ de Lili.", "amie ami joli", "CI-READ-10-ASMT-B-01"],
            ["Toto est un ___ de Lola.", "ami amie jolie"]
          ]),
          skill("Les lettres r, h et qu", "Lis le mot et regarde les lettres qui vont ensemble.",
                "Dans ces mots, qu se lit d’un seul son et h reste silencieux.", [
            ["rue", "Quel est le début du mot ?", "ru lu vu"], ["habit", "Quelle lettre du début est muette ?", "h a b"],
            ["pique", "Quelles lettres font le premier son de kilo ?", "qu pi ue"], ["héros", "Quelle lettre du début est muette ?", "h é r"],
            ["tunique", "Quelles lettres font le premier son de kilo ?", "qu tu ni"],
            ["coq", "Quelle lettre à la fin fait le même son que le début ?", "q c o"],
            ["radis", "Quel est le début du mot ?", "ra la va"]
          ]) do |word, question, names|
            rule = case word
            when "rue", "radis" then "La lettre r et la voyelle qui suit donnent le début du mot."
            when "habit", "héros" then "Le h au début de ce mot ne se prononce pas."
            when "pique", "tunique" then "Les lettres qu se lisent ensemble et font le premier son de kilo."
            when "coq" then "Le q final fait le même son que le c du début."
            end
            card(question, "Dis le mot lentement en suivant les lettres du doigt.", names.split, text: word).merge(principle: rule)
          end,
          read("Retrouver le personnage", "Remplace il ou elle par un prénom et relis les deux phrases.", [
            ["Ali salue Lili. Il lave le bol.", "Qui lave le bol ?", "Ali Lili Toto"],
            ["Mila salue Toto. Elle vide le sac.", "Qui vide le sac ?", "Mila Toto Fati"],
            ["Fati salue Ali. Il lave le képi.", "Qui lave le képi ?", "Ali Fati Toto"],
            ["Toto salue Lili. Elle répare le vélo.", "Qui répare le vélo ?", "Lili Toto Mila"],
            ["Mila salue Ali. Il lave le bol.", "Qui lave le bol ?", "Ali Mila Toto"],
            ["Fati salue Toto. Elle répare le vélo.", "Qui répare le vélo ?", "Fati Toto Lili"],
            ["Lola salue Ali. Elle lave le képi.", "Qui lave le képi ?", "Lola Ali Toto", "CI-READ-10-RET-01"]
          ]))
      end

      def liaisons
        unit("L11", "Des lettres et des liens",
          skill("Les lettres w, z, y et x", "Lis le mot tout bas et suis chaque lettre du doigt.",
                "Dans boxe, une seule lettre, le x, fait entendre deux sons.", [
            ["kiwi", "Retrouve la lettre double vé.", "w v m"],
            ["zéro", "Retrouve la lettre zède.", "z s e"],
            ["yoyo", "Retrouve la lettre i grec.", "y i j"],
            ["taxi", "Retrouve la lettre qui fait les sons k et s ensemble.", "x t i"],
            ["boxe", "Retrouve la lettre ixe.", "x o e", "CI-READ-11-ASMT-A-03"],
            ["papaye", "Retrouve la lettre i grec.", "y p e", "CI-READ-11-ASMT-B-03"],
            ["bazar", "Retrouve la lettre zède.", "z a r"]
          ]) do |word, question, names, source|
            letter = names.split.first
            sound = { "w" => "double vé", "y" => "i grec", "z" => "zède", "x" => "ixe" }.fetch(letter)
            card(question, "Observe une lettre à la fois.", names.split, text: word, source: source)
              .merge(principle: "Dans #{word}, la lettre #{letter} s’appelle #{sound}.")
          end,
          dictation("L’accent circonflexe", [
            ["Tête", "tête"], ["Même", "même"], ["Rêve", "rêve", "CI-READ-11-IND-02"], ["Être", "être"],
            ["Fête", "fête", "CI-READ-11-ASMT-A-02"], ["Bête", "bête", "CI-READ-11-ASMT-B-02"],
            ["Prêt", "prêt"]
          ]),
          fill("Et ou est", "Essaie de dire « et aussi » pour relier deux choses.",
               "Et relie deux éléments. Est sert à dire comment est quelqu’un ou quelque chose.", [
            ["Ali a le dé ___ le bol.", "et est un"], ["La moto ___ jolie.", "est et un"],
            ["Le vélo de Yaya ___ sali.", "est et une"], ["Mila lave le bol ___ le dé.", "et est une"],
            ["Ali ramène le dé ___ le bol.", "et est un"], ["La tunique ___ sale.", "est et un"],
            ["Awa a le gari ___ le radis.", "et est une"]
          ]))
      end

      def ecrire
        unit("L12", "Ma première histoire",
          skill("Deux lettres pour un son", "Redis le mot. Cherche les deux lettres qui vont ensemble.",
                "Deux lettres peuvent former un seul son, comme ou dans roue.", [
            ["poule", "p___le", "ou eu au"], ["feu", "f___", "eu au ou"],
            ["jaune", "j___ne", "au ou eu"], ["joue", "j___e", "ou eu au"],
            ["jeu", "j___", "eu ou au"], ["paume", "p___me", "au eu ou"],
            ["roue", "r___e", "ou au eu"]
          ]) do |word, frame, names|
            prompt = "Trouve les deux lettres qui manquent."
            card(prompt, "Redis le mot en écoutant bien la voyelle.", names.split, text: frame, audio: "#{prompt} Écoute. #{word}.")
          end,
          skill("Le son on", "Regarde la lettre juste après le son on.",
                "Dans ces mots, devant b ou p, le son on s’écrit om.", [
            ["ballon", "ball___", "on"], ["ombre", "___bre", "om"], ["savon", "sav___", "on"],
            ["bombe", "b___be", "om"], ["pompe", "p___pe", "om", "CI-READ-12-ASMT-A-02"],
            ["tombe", "t___be", "om", "CI-READ-12-ASMT-B-02"], ["salon", "sal___", "on", "CI-READ-12-RET-02"]
          ]) do |word, frame, pair, source|
            card("Comment s’écrit le son entendu ?", "Regarde si la lettre qui suit est b ou p.",
                 [pair, "on", "om", "ou"].uniq, text: frame, audio: "Complète ce mot. #{word}.", source: source)
          end,
          read("Qui fait quoi ?", "Cherche la phrase qui parle de l’action et relis-la depuis le début.", [
            ["Ali a un vélo. Mila lave le vélo. Toto le répare.", "Qui répare le vélo ?", "Toto Ali Mila"],
            ["Lili a une boule. Fati la roule. Ali la lave.", "Qui roule la boule ?", "Fati Lili Ali"],
            ["Fati a un bidon. Toto lave le bidon. Fati tire le bidon.", "Qui lave le bidon ?", "Toto Fati Ali", "CI-READ-12-IND-01"],
            ["Ali a un savon. Mila le pose. Lili lave le bol.", "Qui pose le savon ?", "Mila Ali Lili"],
            ["Ali a une boule. Fati lave la boule. Lili roule la boule.", "Qui lave la boule ?", "Fati Lili Ali"],
            ["Toto coupe le taro. Ali salue Mila. Mila lave le bol.", "Qui coupe le taro ?", "Toto Mila Ali"],
            ["Mila a un melon. Ali coupe le melon. Yaya lave le bol.", "Qui coupe le melon ?", "Ali Yaya Mila", "CI-READ-12-RET-01"]
          ]),
          skill("Écrire une phrase", "Écoute la phrase, puis touche ses mots dans l’ordre.",
                "Une phrase commence par une majuscule et finit ici par un point.", [
            ["Mila lave le bol."], ["Lili vide le sac."], ["Ali roule la boule."], ["Toto ramène le vélo."],
            ["Ali lave le képi."], ["Le képi est jaune."], ["Toto répare le vélo."]
          ]) do |sentence|
            prompt = "Écris la phrase entendue."
            card(prompt, "Cherche le premier mot, puis celui qui vient juste après.",
                 sentence.split.permutation.map { |p| p.join(" ") }, order: " ", audio: "#{prompt} #{sentence}")
          end)
      end
    end
  end
end
