# bin/rails runner db/blog_examples.rb
abort "Exemples réservés au développement local" unless Rails.env.development?

def example(title, category, cover, days, intro, body, sources: nil)
  Publication.find_or_create_by!(slug: title.parameterize) do |article|
    article.title = title
    article.category = PublicationCategory.find_or_create_by!(name: category)
    article.authors = [ PublicationAuthor.find_or_create_by!(name: "MeKalio") ]
    article.cover = cover
    article.summary = intro
    article.body = body
    article.sources = sources
    article.published_at = days.days.ago
    article.featured = days == 1
  end
end

Publication.transaction do
  example "Ce que l’enfant retient de 8 + 5", "Pédagogie", "mathematiques", 1,
    "Deux enfants trouvent treize. Demain, devant un autre calcul, sauront-ils retrouver le chemin tout seuls ?", <<~TEXT, sources: "- [Éduscol, Pour enseigner les nombres, le calcul et la résolution de problèmes au CP, p. 62](https://eduscol.education.gouv.fr/media/3738/download#page=63)\n- [Notre approche pédagogique avec MEKA 1](/meka-1)\n- [Comment KoniBench évalue une intervention](/konibench)"
      Sur la table, il y a huit mangues dans une assiette et cinq dans une autre. Awa les compte une à une. Son voisin déplace deux mangues de la seconde assiette vers la première. Les deux enfants annoncent treize.

      Le geste du voisin dure une seconde. Pour un tuteur, c’est peut-être le moment le plus intéressant de la scène.

      ## Pourquoi en déplacer deux ?

      On pourrait demander à Awa de reproduire le geste. Elle aurait alors dix mangues d’un côté et trois de l’autre. Mais saurait-elle expliquer le choix de son voisin ?

      Essayons de nous arrêter juste avant le geste.

      > Regarde les huit mangues. Combien en manque-t-il pour en avoir dix dans la première assiette ?

      [passage-a-dix]

      Les deux mangues qui changent de place se voient encore à leur couleur. Elles faisaient partie des cinq. Il en reste donc trois dans la seconde assiette. On peut vérifier ensemble qu’aucune mangue n’a disparu.

      ## Mettre des mots sur le geste

      Une fois qu’Awa a essayé, le tuteur peut nommer ce qu’elle vient de faire.

      > Pour additionner, tu peux d’abord compléter la dizaine avec une partie du deuxième nombre, puis ajouter ce qui reste.

      Il y a aussi une idée plus générale derrière cette astuce. On peut regrouper les mêmes objets autrement sans changer leur nombre. C’est elle qui donne du sens au déplacement.

      ## Le lendemain, neuf et quatre

      Imaginons maintenant neuf crayons dans un pot et quatre sur la table. Cette fois, le tuteur attend. Awa déplace un seul crayon, puis explique qu’il lui en manquait un pour arriver à dix.

      Ce petit changement nous intéresse beaucoup. Si Awa avait simplement retenu « prendre deux », elle aurait déplacé deux crayons. En choisissant un, elle nous donne un premier indice sur ce qu’elle a compris.

      C’est le genre de scène que nous voulons examiner avec les enseignants pendant la bêta. À quel moment l’indice aide-t-il l’enfant à voir une relation qu’il pourra retrouver ailleurs ?
    TEXT

  example "Comment évaluer un indice ?", "Évaluation", "konibench-evaluation", 4,
    "Avec KoniBench, nous comparons les interventions d’un tuteur à partir de ce que l’élève a déjà essayé.", <<~TEXT, sources: "- [Méthode d’évaluation de KoniBench](/konibench)"
      Un élève écrit que 8 + 5 font 12. Un autre propose 85. Avant de lire la réponse du tuteur, prenons un instant pour imaginer ce que nous leur demanderions.

      ## Deux pistes à explorer

      Pour le premier élève, on peut proposer de repartir de huit et de marquer chaque ajout avec un doigt. Pour le second, on pourrait demander de représenter huit objets, puis cinq autres, et de les réunir.

      | Essai | Question possible |
      | --- | --- |
      | 12 | Quel nombre dis-tu au premier doigt levé ? |
      | 85 | Que représente le signe + entre les deux groupes ? |

      L’essai seul ne suffit pas à connaître la cause de l’erreur. Une bonne question permet aussi de vérifier notre intuition.

      ## Ce qu’on peut observer

      Dans une évaluation, nous pouvons examiner si l’indice est exact, si l’élève peut le comprendre et si le tuteur lui laisse une étape à réaliser. Pour chacune de ces décisions, il faut pouvoir montrer le passage qui justifie notre jugement.

      ## Ce qu’il reste à vérifier

      L’enfant pourrait très bien réussir avec un indice et se retrouver bloqué demain. Pour étudier ce qu’il a appris, il faudra l’observer face à un nouvel exercice et lui laisser le temps d’essayer seul.
    TEXT

  example "Dans les coulisses de MEKA 1", "Modèles", "eleve-tablette", 7,
    "Comment l’application et le modèle se partagent le travail quand un élève du primaire hésite.", <<~TEXT
      Dans la première version que nous préparons pour le primaire en Afrique de l’Ouest, l’élève peut simplement taper un nombre et valider son essai.

      ## Une réponse à vérifier

      Pour un calcul du catalogue, l’application connaît le résultat attendu. Elle compare la saisie de l’enfant à ce résultat. Elle sait aussi combien de fois il a essayé et quelle aide il a déjà reçue.

      ## Une explication à choisir

      C’est ici que MEKA 1 intervient. L’élève a-t-il besoin de revoir les quantités ? Une question plus courte pourrait-elle suffire ? Si la première piste a échoué, le modèle peut en proposer une autre parmi les outils disponibles.

      ## Une nouvelle occasion d’essayer

      Prenons huit objets à compléter pour arriver à dix. L’application peut dessiner un cadre de dix places et en remplir huit. Le tuteur peut alors attirer l’attention sur les places vides. L’enfant garde la main pour écrire sa réponse.

      [Découvrir MEKA 1](/meka-1)
    TEXT

  example "Une phrase, deux lectures", "Pédagogie", "lecture", 11,
    "Un pronom de quatre lettres peut nous apprendre beaucoup sur la façon dont un enfant lit une histoire.", <<~TEXT
      « Mariam retrouve sa sœur devant la bibliothèque. Elle porte un grand sac bleu. »

      Qui porte le sac ? Dans un groupe de lecteurs, on pourrait entendre deux réponses différentes, chacune défendue avec conviction.

      ## Revenir aux mots

      Un tuteur peut demander à l’enfant de remplacer « elle » par le prénom de Mariam. Puis de relire la phrase en remplaçant « elle » par « sa sœur ». Les deux histoires se tiennent. Il manque un indice pour choisir.

      ## Une phrase de plus

      Ajoutons maintenant une réplique.

      > Mariam dit à sa sœur « Ton sac bleu a l’air très lourd. Tu veux que je t’aide ? »

      Que change cette phrase ? Laissons l’enfant montrer le mot qui l’a décidé. Ici, le petit mot « ton » relie le sac à la personne à qui Mariam s’adresse.

      ## Accepter le doute

      Reconnaître qu’il manque une information est une vraie compétence de lecture. Nous voulons que le tuteur sache accueillir cette hésitation et aider l’enfant à chercher ce qui lui permettrait de trancher.
    TEXT

  example "Que nous apprend une cour mouillée ?", "Recherche", "pensee-critique", 16,
    "Une situation familière pour explorer la différence entre ce que l’on voit et ce que l’on en déduit.", <<~TEXT
      En arrivant à l’école, un enfant voit la cour mouillée. « Il a plu cette nuit », dit-il. Que pourrait lui demander un tuteur ?

      ## Chercher une autre explication

      Une première relance tient en quelques mots. « Comment la cour pourrait-elle être mouillée autrement ? » L’enfant imagine que quelqu’un l’a lavée. Voilà deux explications pour une seule observation.

      ## Choisir un indice

      L’enfant propose d’aller regarder derrière l’école. Si le sol y est mouillé aussi, l’idée de la pluie gagne en crédibilité. Si seule l’entrée est humide, on peut chercher qui était là ce matin.

      ## Garder la question ouverte

      Ce qui nous intéresse dans cet échange, c’est le moment où l’enfant invente un moyen de départager deux hypothèses. Un tuteur qui énumère d’emblée toutes les explications lui enlève précisément cette occasion.
    TEXT

  example "Ce que nous voulons observer pendant la bêta", "Actualités", "beta-famille", 21,
    "Trois moments d’une séance qui nous aideront à améliorer les explications de MEKA 1.", <<~TEXT
      Un commentaire comme « il a réussi » fait plaisir à entendre. Pour améliorer le tuteur, nous aimerions aussi comprendre ce qui s’est passé dans les quelques secondes qui ont précédé la réponse.

      ## Le premier essai

      L’enfant a-t-il compris la consigne ? Savait-il où écrire sa réponse ? Une hésitation devant le clavier peut ressembler à une difficulté de calcul.

      ## Le changement d’explication

      Après un premier indice, l’enfant essaie de nouveau. S’il se trompe encore, nous voudrions savoir à quel moment un dessin, une question ou un autre exemple l’a aidé à reprendre le fil.

      ## L’exercice suivant

      Quand une situation proche se présente, quelle partie de l’aide l’enfant réutilise-t-il de lui-même ? Une description de son geste, sans donnée personnelle, peut nous aider à choisir les prochains exemples à travailler avec les enseignants.

      [Participer au programme bêta](/beta)
    TEXT
end
