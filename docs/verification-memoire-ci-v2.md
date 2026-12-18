# MEKA 2.3 · Vérification du pilote Mémoire v2

18 décembre 2026 · [Journal des cinq profils](http://127.0.0.1:4370/app/journal?campaign=pilot2) · [Démonstrations](http://127.0.0.1:4370/app/journal?campaign=pilot2&errors=4) · [Reformulations](http://127.0.0.1:4370/app/journal?campaign=pilot2&stage=repair) · [Rejets](http://127.0.0.1:4370/app/journal?campaign=pilot2&exchange=rejected)

## Décision pour la bêta

Conserver la démonstration guidée après quatre erreurs, la continuité de l’atelier et le choix contraint pour les cas ambigus. Laisser la reformulation expérimentale limitée au pilote. Le principal problème qui reste à mesurer concerne les erreurs de raisonnement acceptées, notamment lorsqu’un geste modifie la quantité à traiter. Refaire une vérification ciblée des nouveaux contrôles avant de figer les données pour MEKA 2.4.

## Protocole

Cinq profils de la famille de démonstration, cinq onglets du navigateur, clics sur les contrôles visibles, modèle local `meka-primary2-3:latest`. Aucun scénario du pilote n’a été injecté en base ou envoyé directement aux routes de réponse. Les tests automatisés Rails utilisent une base distincte. Les entrées et sorties du modèle ont été relues à partir de la base en lecture seule.

Du n° 17849 au n° 18060, chacun a eu un exercice à une, deux, trois et quatre erreurs par matière, puis une autre variante de la compétence démontrée. Les 60 scénarios ont atteint leur cible. Ces 75 passages représentent 50 codes d’exercice, dont les 20 codes du premier pilote. Les 30 codes supplémentaires incluent des variantes de compétences déjà testées. Les 1 008 variantes des 46 unités sont couvertes structurellement par les tests Rails du catalogue et du plan, sans prétendre qu’elles ont toutes été jouées.

Les clics ont enregistré 150 réponses fausses, 45 réussites assistées, 15 réponses de transfert justes au premier essai et deux demandes de changement. Sur les 15 démonstrations, les étapes ont été parcourues jusqu’à la fin, avec 24 clics pour passer d’une étape à l’autre. Aucune cinquième erreur sur la fiche, aucun transfert à l’identique. Les bonnes réponses ont été choisies par le testeur. Elles ne donnent aucune mesure de la maîtrise d’un enfant.

Les cinq numéros de chaque case sont les dernières tentatives de chaque exercice dans l’ordre du parcours. Le quatrième est la démonstration et le cinquième est le transfert.

| Profil | Maths | Lecture | Pensée critique |
|---|---|---|---|
| Aya | 17855 · 17871 · 17889 · 17910 · 17916 | 17926 · 17948 · 17965 · 17981 · 17989 | 17998 · 18010 · 18027 · 18054 · 18058 |
| Boni | 17867 · 17879 · 17894 · 17911 · 17917 | 17934 · 17942 · 17964 · 17980 · 17987 | 18003 · 18019 · 18039 · 18052 · 18057 |
| Coco | 17863 · 17885 · 17891 · 17912 · 17920 | 17931 · 17947 · 17956 · 17983 · 17986 | 18002 · 18022 · 18030 · 18053 · 18059 |
| Didi | 17857 · 17876 · 17893 · 17913 · 17918 | 17928 · 17949 · 17959 · 17985 · 17988 | 17999 · 18015 · 18031 · 18051 · 18056 |
| Eli | 17856 · 17862 · 17892 · 17915 · 17919 | 17933 · 17944 · 17963 · 17979 · 17990 | 18006 · 18013 · 18033 · 18055 · 18060 |

## Comparaison des textes

Une occasion de parler compte une fois. La réponse finale peut provenir d’une reformulation ou du secours Rails. Un choix d’outil sans parole est compté séparément. Tous les pourcentages ci-dessous mesurent l’acceptation du texte du modèle par l’application.

| Populations | v1, 4 profils | v2, premier appel | v2, après reformulation |
|---|---:|---:|---:|
| Mathématiques | 82/93 · 88,2 % | 89/100 | 89/100 · 89,0 % |
| Lecture | 68/80 · 85,0 % | 70/85 | 71/85 · 83,5 % |
| Pensée critique | 69/86 · 80,2 % | 64/84 | 73/84 · 86,9 % |
| Ensemble | 219/259 · 84,6 % | 223/269 · 82,9 % | 233/269 · 86,6 % |
| Sur les 20 codes communs | 219/259 | 145/178 | 154/178 · 86,5 % |
| Sur les 30 codes supplémentaires | — | 78/91 | 79/91 · 86,8 % |
| Indice d’ouverture ou de reprise | 109/124 | 106/137 | 112/137 |
| Réaction à un geste | 50/63 | 53/57 | 53/57 |
| Démonstration | 3/12 | 9/15 | 13/15 |
| Conclusion après bonne réponse | 57/60 | 55/60 | 55/60 |

Le pilote précédent comptait 13 démonstrations, dont une sans appel vocal exploitable. Seuls les appels enregistrés entrent dans le tableau. À profil et code communs aux deux campagnes, 137/168 textes étaient retenus en v1 et 134/155 en v2. Les gestes, l’ordre et les erreurs diffèrent. Aucune attribution causale ou conclusion statistique sur les apprentissages n’est possible.

| Profil | Textes de MEKA retenus | Reformulations tentées | Démonstrations retenues |
|---|---:|---:|---:|
| Aya | 48/52 | 5 | 3/3 |
| Boni | 50/55 | 4 | 3/3 |
| Coco | 46/56 | 4 | 2/3 |
| Didi | 46/55 | 4 | 2/3 |
| Eli | 43/51 | 2 | 3/3 |

### Coût et rôle de l’application

Les 296 appels HTTP ont une requête et une réponse en base et un statut 200. Il y a eu 8 choix contraints acceptés, 269 premiers textes et 19 reformulations. Sur l’ensemble des appels, 241 sont acceptés et 55 rejetés. Les 55 rejets comprennent les 46 premiers textes écartés et 9 reformulations écartées. Le secours final concerne donc 36 tours. Parmi les 152 sélections, Rails a décidé 144 fois et MEKA 8 fois. Sur les reprises, 60 ateliers ont été conservés avant démonstration, 15 ont changé après blocage et 2 à la demande. Les 11 démonstrations rattachées au même atelier repartent de l’énoncé.

La durée est la somme des durées Ollama sur un même tour de parole, en incluant le second essai et en excluant le choix d’outil, l’affichage et le réseau du navigateur. Le P95 est la valeur de rang arrondi au supérieur. Le lancement parallèle des cinq profils peut influer sur les temps.

| Mesure | Médiane | P95 |
|---|---:|---:|
| v1 | 1,60 s | 3,23 s |
| v2, premier texte | 2,50 s | 3,13 s |
| v2, reformulation comprise | 2,54 s | 4,58 s |
| 19 tours avec reformulation | 5,22 s | 6,68 s |

Sur les 19 reformulations, 10 ont été acceptées. Six concernent des acquisitions partielles et quatre des démonstrations. Elles incluent une phrase de référence calculée par Rails et ne constituent donc pas une nouvelle résolution autonome du modèle. Aucune phrase rejetée n’a été réinjectée. Les 18 reformulations de pensée critique et l’unique reformulation de lecture ne permettent pas de prédire le rendement futur en maths.

## Relecture pédagogique

- **Mathématiques.** Les cinq démonstrations ont été acceptées directement. [17910](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=1&item_code=M16.1-ASMT-1#tentative-17910) a bien repris 16 − 6 = 10 puis 10 − 3 = 7 malgré le pion sur 15. Les étapes vérifiables réellement manipulées incluent 15 gestes sur la boîte et 2 sur les calculs progressifs, dont trois erreurs intermédiaires. Les états conservés à l’affichage sont exclus du comptage. Sur 17853, le passage de 3 à 4 mangues restantes conduit au total. En revanche, 17897 et 17898 réemploient des nombres du souvenir. Aux tours 17881 et 17904, MEKA redemande le déplacement complet malgré les pas déjà effectués. À 17859 et 17870, il confond une mangue restante avec une case libre.
- **Lecture.** À 17981, une première explication inversait la place du groupe « om » et du « b ». La reformulation est correcte. À 17965, la conclusion situe « on » au milieu de « ballon ». Les réactions 17922 et 17923 inventent un changement visuel pendant une réécoute. Les explications sur « ballon » et « Toto » donnent la réponse mais racontent des actions que l’enfant n’a pas effectuées. L’explication doit s’appuyer sur la lettre voisine ou la phrase qui apporte la preuve.
- **Pensée critique.** Sur 14 réponses partiellement justes, une phrase est passée directement, six après reformulation et sept ont reçu un secours. Les 14 textes livrés reconnaissent l’image et demandent la preuve. Les 14 réactions aux gestes ont été acceptées techniquement, mais cinq décrivent le déplacement d’une carte quand seule une case a changé. À 18043, le modèle invente un bâton. Les cinq démonstrations ont d’abord été rejetées. Trois sont passées après reformulation et deux ont reçu le texte du plan. À 18054 et 18055, les descriptions en français étaient suffisantes sans emoji.
- **Mémoire.** Les 24 rappels viennent du même profil que la tentative et 23 textes associés ont été acceptés directement. L’identité de la source ne garantit pas une bonne réutilisation. Le lien entre le récit du bonjour et la recherche du personnage qui agit est utile. Pour les calculs, transmettre l’ancienne suite de nombres a nui à la consigne courante.

## Corrections après les clics

Les indicateurs ci-dessus sont ceux du pilote enregistré. Après correction, une relecture en lecture seule des réponses déjà reçues par les contrôles de contenu et d’état signale 34 textes précédemment acceptés à réexaminer, dont 15 en maths, 8 en lecture et 11 en pensée critique. Sept rejets sont potentiellement trop stricts, dont des reformulations. Ce contrôle partiel ne rejoue ni l’inférence ni l’ensemble des contrôles de transport. Il ne produit pas un nouveau taux d’acceptation.

La version corrigée tient compte des pas restants, protège les quantités de la boîte pleine, retire les valeurs intermédiaires anciennes du souvenir envoyé à MEKA, vérifie la place des lettres et distingue les cases cochées des cartes déplacées. Elle reconnaît davantage de preuves exprimées en français. Le compteur d’essais visible exclut désormais les demandes d’aide. Les traces historiques restent intactes.

Les 138 tests Rails ciblés CI passent. La suite générale compte 234 succès sur 235, avec un échec de classement dynamique dans `test/integration/admin_benchmarks_test.rb:25`. La prochaine vérification en interface devrait reprendre les exemples signalés, en particulier le recul après plusieurs pas, les comparaisons de cartes, la lecture de mots terminés et la qualité des démonstrations. Ne pas inclure sans relecture les textes acceptés dans un corpus d’entraînement.
