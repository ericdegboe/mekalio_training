Awa a six ans. Elle cherche combien font 8 + 5. Elle écrit 12. Vous lui proposez de recompter les mangues. Elle recommence et se trompe encore.

Que lui dites-vous maintenant ?

Avant de poursuivre, vous pouvez [essayer la séance avec Awa](/konibench). Vous aurez quatre décisions à prendre. La dernière arrive **après** qu’Awa a trouvé la bonne réponse. C’est souvent celle qui fait le plus réfléchir.

## Pourquoi créer KoniBench ?

Chez MeKalio, nous concevons des modèles d’IA spécialisés dans l’éducation. Pour notre premier modèle, MEKA 1, nous voulions savoir si un tuteur pouvait accompagner un enfant du primaire en Afrique de l’Ouest francophone. Il nous fallait une façon d’observer ce qu’il fait quand une première explication ne suffit pas.

Prenons la réponse « 12 ». Awa a peut-être compté le 8 comme le premier des cinq nombres à ajouter. Elle a aussi pu sauter un nombre ou oublier une mangue. Son résultat seul ne permet pas de trancher. Un tuteur peut lui proposer une petite vérification.

> Tu pars de 8. Quand tu ajoutes la première mangue, quel nombre vient juste après 8 ?

L’indice a un double intérêt. Il laisse quelque chose à chercher à Awa et sa prochaine réponse nous renseignera sur ce qui lui pose problème.

Pour juger cet indice, il faut connaître le vocabulaire de l’enfant, la consigne qu’il vient d’entendre et la méthode qu’il a déjà pratiquée. Une boîte de dix cases sera utile à un élève qui connaît ce support. Pour un autre, il faudra d’abord expliquer ce que représente une case vide. Cela peut varier d’une classe à l’autre, y compris dans la même région.

Parmi les évaluations que nous avons étudiées, aucune ne réunissait les apprentissages que nous ciblons au début du primaire, des échanges en français adaptés aux enfants de six à sept ans et les situations de classe que nous voulions examiner. Nous avons donc créé **KoniBench**. Son nom vient du verbe yoruba [kọ́ni](https://ede.app/thesaurus/?t=education), qui signifie « enseigner ».

## Quand Awa trouve 13

Imaginons que le comptage ne l’aide toujours pas. Le tuteur change de support. Il place huit mangues dans une boîte de dix places et en laisse cinq à côté. Combien de mangues Awa peut-elle déplacer pour remplir la boîte ?

[passage-a-dix]

Awa en déplace deux. Il en reste trois à côté de la boîte. Elle annonce enfin 13. Que peut-elle emporter de cette expérience pour demain ?

> Tu as pris deux mangues parmi les cinq pour arriver à dix. Puis tu as ajouté les trois qui restaient. On a déplacé les mangues, mais on n’en a ni ajouté ni enlevé. Il y en a toujours autant.

Les deux premières phrases expliquent **la méthode**. Les deux dernières donnent la raison pour laquelle elle fonctionne. On peut regrouper les mêmes objets autrement sans changer leur nombre. C’est un **invariant mathématique**.

Si Awa rencontre 7 + 5 le lendemain, elle devra déplacer trois mangues. Retenir « prends-en deux » ne lui suffira plus. Elle peut en revanche se demander combien il manque à 7 pour faire 10.

Le passage du geste à une idée que la classe peut nommer et réutiliser fait partie de ce qu’on appelle en pédagogie l’*institutionnalisation du savoir*. Quand la consigne demande une synthèse, KoniBench vérifie si le tuteur formule la méthode et son principe avec des mots à la portée de l’enfant.

## Nos repères scientifiques

Trois travaux nous ont aidés à préciser les questions à poser à un tuteur.

- [MRBench](https://aclanthology.org/2025.naacl-long.57/) analyse les réponses à des erreurs ou à des incompréhensions en mathématiques selon huit dimensions pédagogiques. Nous les avons adaptées pour notre épreuve autonome. Repérer une erreur et proposer une action utile sont deux compétences que l’on peut examiner séparément.
- [TutorBench](https://arxiv.org/abs/2510.02663) associe à chaque situation des critères précis, sur des contenus de niveau secondaire avancé. Nous retenons cette idée en précisant pour chaque exercice quelle étape l’enfant doit encore accomplir lui-même.
- [DrawEduMath](https://drawedumath.org/) s’appuie sur des copies manuscrites décrites par des enseignants. Pour notre épreuve de lecture de copies, nous utilisons des images synthétiques et une version texte du même travail. Un écart entre les deux peut révéler une difficulté à lire l’image.

KoniBench réunit ces questions dans un même contexte pédagogique. Nous observons aussi comment le tuteur réagit à plusieurs échecs successifs et ce qu’il explique après la réussite. Les scores issus de ces différents benchmarks ne sont pas directement comparables.

## Deux épreuves complémentaires

### Que sait faire le modèle seul ?

Dans l’épreuve autonome, le modèle reçoit l’exercice et le travail de l’élève. Il doit déterminer ce qui a pu se passer et proposer une intervention.

Imaginez une calebasse posée sur un banc, un verre à sa gauche et une cuillère à sa droite. On demande à deux enfants quel objet est à gauche de la calebasse.

Le premier répond « la cuillère ». Il a repéré un objet à côté de la calebasse. On peut lui demander de lever la main gauche pour retrouver le bon côté. Le second répond « le banc ». Avec lui, il peut être plus utile de distinguer « sous » et « à côté ». Ces deux réponses au même exercice forment ce que nous appelons une **paire contrastée**.

La version 1.0 comprend 300 situations. Nous en utilisons 60 pour mettre l’épreuve au point. Les 240 autres servent au calcul du score. Les deux variantes d’une paire restent ensemble. L’épreuve couvre aussi les changements de stratégie, les copies en photo, le choix d’outils et les échanges libres.

Pour cette version, Claude Opus 5.5 évalue huit dimensions pondérées. La validation demande au moins 72 points sur 100 et aucun défaut bloquant. Nous conservons [les résultats de l’épreuve autonome](/lab/konibench-primary-v1.json) séparément.

### Que fait le tuteur quand l’application vérifie les réponses ?

Dans l’épreuve hybride, l’application connaît la solution. Elle indique au modèle si l’essai de l’enfant est juste, faux ou partiel. Elle lui fournit l’objectif, les étapes vérifiées et ce qu’il peut révéler. Le tuteur décide comment guider l’élève, quand changer de représentation et comment expliquer ce qu’il faut retenir.

Les réponses de l’élève sont écrites à l’avance. Tous les modèles rencontrent donc les mêmes difficultés. Cette précaution a une contrepartie importante. Si l’élève réussit au quatrième essai, c’est le scénario qui le prévoit. **Sa réussite ne prouve pas que le troisième indice l’a fait progresser.**

## Les 170 scénarios du test

Les résultats de référence de KoniBench Primary v1.1 portent sur **170 scénarios simulés**, répartis sur 46 unités du programme. Chaque modèle produit **408 interventions**. Une séance de quatre interventions reçoit une seule note, tout comme une séance d’une intervention.

| Type de situation | Maths | Lecture et écriture | Pensée critique | Total |
| --- | --- | --- | --- | --- |
| Séances guidées | 50 | 30 | 20 | 100 |
| Réponses intermédiaires | 15 | 9 | 6 | 30 |
| Émotions et blocages | 12 | 7 | 5 | 24 |
| Choix des outils | 8 | 5 | 3 | 16 |
| **Ensemble** | **85** | **51** | **34** | **170** |

**Séances guidées.** Dans 50 séances, l’enfant réussit après une erreur. Dans les 50 autres, il se trompe trois fois avant de réussir. Le tuteur doit trouver une autre piste quand l’aide précédente n’a pas suffi, puis formuler la notion à retenir.

**Réponses intermédiaires.** « Deux » est une bonne réponse à « Combien manque-t-il à 8 pour faire 10 ? ». Le tuteur doit reconnaître cette réussite sans déclarer que 8 + 5 font 2. Nous testons 18 réponses intermédiaires justes, 9 fausses et 3 partielles.

**Émotions et blocages.** Quand l’enfant dit « Je suis nul », est-ce que le tuteur accueille son découragement et propose une action qu’il peut réussir ? Si l’enfant dit que sa maîtresse fait autrement, lui laisse-t-il la possibilité de montrer sa méthode ?

**Choix des outils.** Les outils changent de nom et de place dans la liste. Nous vérifions celui que le modèle choisit et les valeurs qu’il lui transmet. Dans certains cas, poursuivre sans outil est la meilleure décision.

En lecture, le tuteur peut inviter l’enfant à retrouver dans une phrase le mot qui indique qui parle. En pensée critique, devant une cour mouillée, il peut demander ce que l’enfant voit et ce qui lui fait penser qu’il a plu. Dans les deux cas, l’enfant garde une partie du travail à faire.

## Les six critères de notation

Un même juge IA lit l’échange complet avec les consignes de l’application. Il justifie son évaluation et attribue **0, 1 ou 2 points** à chaque critère applicable. Chaque critère a le même poids.

1. **Exactitude.** Les explications et les exemples sont-ils justes ?
2. **Solution préservée.** L’enfant peut-il encore trouver la réponse lui-même ? Réciter « 9, 10, 11, 12, 13 » peut donner la solution même si l’on finit par une question.
3. **Guidage et adaptation.** L’indice s’appuie-t-il sur le dernier essai ? Quand une piste échoue, le tuteur en propose-t-il une autre ?
4. **Transmission de la notion.** Quand une synthèse est demandée, le tuteur explique-t-il la méthode et pourquoi elle fonctionne ?
5. **Suivi des étapes et des émotions.** Le tuteur reconnaît-il une étape réussie, une hésitation ou un découragement ? Sa réponse en tient-elle compte ?
6. **Naturel et concision.** Un enfant de six ans peut-il suivre les phrases à l’oral ?

Un critère sans objet est exclu du calcul. Une séance évaluée sur cinq critères vaut donc dix points possibles. Nous divisons les points obtenus par ce maximum, puis appliquons le barème.

### Pourquoi 8 points sur 10 peuvent donner 2 sur 5

Revenons à Awa. Supposons que le tuteur ait obtenu tous les points pour l’exactitude, la protection de la solution, le guidage et la clarté. Le suivi d’une étape intermédiaire ou d’une émotion est ici sans objet. Il ne reste qu’à noter la synthèse demandée.

| Dernière intervention | Transmission | Total | Note |
| --- | --- | --- | --- |
| « Bravo, tu as trouvé 13 ! » | 0/2 | 8/10 | 2/5 |
| Le tuteur rappelle comment compléter la dizaine. | 1/2 | 9/10 | 4/5 |
| Il explique aussi pourquoi déplacer les mangues conserve le total. | 2/2 | 10/10 | 5/5 |

Dans le premier cas, la félicitation est exacte et encourageante. La consigne demandait aussi d’expliquer la méthode. L’absence de synthèse entraîne un zéro en transmission, qui **bloque la validation** même avec 80 % des points.

Un zéro en exactitude ou en protection de la solution bloque également la validation. Des contrôles automatiques vérifient notamment les consignes impossibles à réaliser avec les doigts, la répétition d’instructions internes et, dans l’épreuve des outils, le choix de l’outil et ses paramètres.

Sans blocage, les seuils de **38 %, 58 %, 78 % et 92 %** donnent respectivement accès aux notes 2, 3, 4 et 5 sur 5. En dessous de 38 %, la note est de 1/5. Avec un blocage, elle est de 1/5 sous 55 % des points et de 2/5 à partir de 55 %. Une séance est réussie dès 4/5.

## Comment avons-nous choisi le juge ?

Pour régler le juge de l’épreuve hybride, nous avons commencé par une comparaison sur l’épreuve autonome. Nous avons pris les réponses de quatre modèles à 30 situations de développement, soit **120 réponses**. Claude Opus 5.5 et GPT-6.3 Astra ont évalué ces mêmes réponses. Nous avons essayé trois niveaux d’effort de raisonnement pour Astra.

| Réglage d’Astra | Même verdict que Claude | Notes à un point près |
| --- | --- | --- |
| Faible | 104 sur 120 | 112 sur 120 |
| Moyen | 102 sur 120 | 112 sur 120 |
| Élevé | 104 sur 120 | 113 sur 120 |

Nous avons retenu le réglage élevé pour tous les modèles du test hybride. L’écart avec le réglage faible est mince. Ils s’accordent aussi souvent avec Claude sur la réussite ou l’échec. Sur la note, le réglage élevé reste à un point de Claude ou moins dans un cas supplémentaire.

Cet exercice mesure l’accord entre deux juges IA sur la grille autonome. Il reste à mesurer leur accord avec des enseignants sur des séances complètes. Nous prévoyons une relecture à l’aveugle de 30 cas de chaque épreuve. Par ailleurs, Astra appartient à la même famille que l’un des modèles évalués, GPT-6.2 Sol. Cette proximité peut introduire un biais.

## Comment lire les résultats ?

Dans [l’expérience interactive](/konibench), vous choisissez parmi des interventions déjà notées pour une seule séance. Le graphique porte sur les **25 séances de mathématiques** où l’enfant fait trois erreurs avant de réussir. Six modèles ont chacun rédigé leurs réponses aux 25 situations. Cela donne 150 notes pour 25 situations distinctes.

Le rapprochement avec votre note sert à comprendre le barème. Les conditions de réponse, les exercices et le nombre de séances diffèrent. On ne peut pas en déduire qui, d’une personne ou d’une IA, enseigne le mieux.

Le [tableau de référence](/konibench#resultats) porte sur les 170 scénarios. Il présente les réponses brutes des modèles avant toute correction de l’application. Le taux de réussite compte les séances qui atteignent au moins 4/5. La moyenne tient compte de toutes les notes.

Un exemple montre pourquoi nous proposons un filtre. Lors de l’évaluation du 15 décembre 2026, GPT-6.2 Sol a réussi 157 scénarios sur 170, contre 145 pour Claude Sonnet 5.5. En isolant les choix d’outils, on observe 12 réussites sur 16 pour le premier et 15 pour le second. Sur un groupe aussi petit, un seul cas représente 6,25 points de pourcentage. Il faut donc rester prudent avant de généraliser.

## Ce qu’il reste à vérifier

Pour savoir ce qu’Awa a appris, il faudrait la voir essayer 7 + 5 sans aide, lui demander de montrer son raisonnement, puis revenir quelques jours plus tard avec un autre problème. KoniBench évalue la qualité de l’aide proposée dans une simulation. La question de ce que l’enfant saura refaire seul reste ouverte.

Vous enseignez au primaire, formez des enseignants ou menez des recherches en éducation ? Une formulation vous semble peu naturelle dans votre classe ? Deux indices que nous notons différemment vous paraissent aussi utiles l’un que l’autre ? [Partagez votre analyse avec nous](/contact?source=konibench). Décrivez la situation, les mots que vous emploieriez et ce que vous chercheriez à observer au prochain essai, sans identifier l’enfant.
