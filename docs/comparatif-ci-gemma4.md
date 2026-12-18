# Gemma 4 E4B et MEKA 2.3 sur les cinq profils du CI

18 décembre 2026 · [Journal Gemma](http://127.0.0.1:4370/app/journal?campaign=gemma34) · [Journal MEKA](http://127.0.0.1:4370/app/journal?campaign=cible34) · [Données des 214 tours](comparatif-ci-gemma4.csv) · [Relecture MEKA d’origine](comparatif-ci-cible34.md)

**Pour la bêta, je privilégie MEKA 2.3.** Sur les 107 aides après une difficulté ou une demande de changement, 91 textes de MEKA ont passé les contrôles contre 44 de Gemma. En lecture, l’écart atteint 26 contre 2 sur 34. Gemma a répondu plus vite sur cette machine. La relecture montre toutefois plusieurs erreurs de fond jusque dans les messages acceptés.

## Ce qui a été rejoué

Les boutons de l’interface ont servi à rejouer les scénarios d’Aya, Boni, Coco, Didi et Eli. Les 14 séquences prévues incluent 20 exercices de mathématiques, 19 de lecture et 18 de pensée critique. Le scénario de Didi ne prévoyait aucune séquence de pensée critique. Les profils de démonstration ont un historique propre à la campagne `memoire-ci-v2-cible34-gemma4`.

Les 164 tentatives Gemma (18225 à 18388) correspondent aux 164 tentatives MEKA (18061 à 18224) par profil, fiche et numéro d’essai. Même question, réponse, résultat, atelier et séquence d’actions et de valeurs. On compte 114 erreurs, 48 réussites et deux demandes de changement. L’atelier a été conservé 51 fois. Les neuf quatrièmes erreurs ont mené à la démonstration, puis à une variante réussie volontairement. Il n’y a eu aucune cinquième erreur. Les réponses étant fixées à l’avance, ces résultats ne mesurent pas l’apprentissage d’enfants réels.

La comparaison ajoute la position du geste pour associer les tours. Au deuxième placement de mangue de Didi, le journal MEKA marque le geste silencieux (18072), celui de Gemma enregistre « Toucher la mangue en bas. » (18238). Ce tour figure seul dans le CSV et reste exclu des 213 paires. La campagne complète a donc livré 135 textes de Gemma et 79 secours Rails sur 214 tours.

Ollama a renvoyé 228 réponses HTTP 200 sous `gemma4:e4b` (identifiant local `eb2177adf764`). Les 214 premiers appels de parole, neuf reformulations et cinq choix d’outil totalisent 140 acceptations et 88 rejets. Les cinq choix contraints ont abouti au même outil dans les deux campagnes. Les requêtes et réponses brutes restent dans le journal. La température est de 0, la réflexion désactivée et la limite de génération de 110 jetons pour la parole en atelier et 180 pour les choix et conclusions.

**Limite de comparaison.** Gemma a utilisé le harness corrigé, avec le niveau CI et l’âge de 6 ans. La référence MEKA est la campagne historique `memoire-ci-v2-cible34` antérieure aux derniers ajustements du contrat, du récit et des filtres. Les scénarios sont appariés, mais certains prompts et contrôles diffèrent. On compare donc les deux configurations observées. Isoler le seul effet du modèle demanderait un nouveau passage de MEKA sur la version actuelle.

## Acceptation technique sur 213 paires

Un tour correspond à une occasion de parler à l’enfant. Il compte une seule fois même si le système tente une reformulation. Les lignes de sous-ensemble se recoupent.

| Mesure | MEKA 2.3 | Gemma 4 E4B |
|---|---:|---:|
| Acceptés au premier appel | 171/213 | 134/213 |
| Reformulations acceptées | 9/12 | 0/9 |
| Texte du modèle livré | 180/213 (84,5 %) | 134/213 (62,9 %) |
| Secours Rails | 33/213 | 79/213 |
| Mathématiques | 73/84 | 68/84 |
| Lecture | 52/66 | 26/66 |
| Pensée critique | 55/63 | 40/63 |
| Aides avant démonstration | 91/107 | 44/107 |
| Réactions aux gestes | 39/49 | 47/49 |
| Démonstrations à la quatrième erreur | 9/9 | 0/9 |
| Conclusions | 41/48 | 43/48 |
| Dont réponses partielles | 5/8 | 0/8 |
| Dont sous-étapes vérifiées | 11/13 | 13/13 |
| Dont rappels de mémoire | 16/17 | 10/17 |
| Médiane HTTP | 2 258 ms | 930 ms |
| 95ᵉ percentile HTTP | 3 281 ms | 1 860 ms |

Les temps cumulent les appels de parole d’un tour, reformulation comprise. Ils excluent le choix de l’outil et le rendu du navigateur. Cinq profils ont été ouverts pendant le test. La charge locale et les différences de longueur des réponses influencent la mesure.

## Ce que les filtres laissent passer

- **Validation d’une erreur de calcul.** Pour 8 + 3, le profil saisit 83. Gemma répond « Le total des mangues est 83. » (18249). Même phénomène avec 85 pour 8 + 5 (18275). À 18251, « Avance ton pion de 8 à 7 » inverse le sens de l’addition.
- **Confusion entre le présent et le prochain geste.** Les sept formulations acceptées commençant par « Tu es maintenant » placent le pion une case trop loin. L’état transmis mentionne 14, 16, 12, 15, 12, 11 et 11 aux tentatives 18260, 18266, 18267, 18271, 18268, 18280 et 18284.
- **Gestes.** Sur les 47 réactions acceptées de Gemma, 21 commencent par « L’enfant », « L’utilisateur » ou « La personne », contre 0 sur 39 pour MEKA. « L’enfant a touché l’écran » décrit le geste sans aider à poursuivre. En revanche, après un comptage vérifié, « Combien font dix et quatre ensemble ? » donne une consigne utile (18230).
- **Pensée critique.** Gemma dit que les rubans sont de longueurs différentes (18360) et les couvercles de largeurs différentes (18362) alors que les deux réponses attendues sont « Pareil ». À l’inverse, les étoiles et les cartes bleues de 18376, 18379 et 18380 appartiennent bien à l’exemple de l’atelier affiché.

## Ce que les filtres interceptent

Sur les 88 rejets de Gemma, 36 portent sur le balisage ou une consigne technique, 18 sur la divulgation de la réponse, 16 sur la non-reconnaissance d’une image juste et 6 sur une réponse tronquée. Les reformulations sont comprises dans ces chiffres.

Les neuf démonstrations ont été fournies par Rails. Au premier appel, cinq textes étaient tronqués, trois ont été écartés pour balisage et un pour longueur. Pour 16 − 9 (18277), Gemma donne bien 7 avec des étapes, mais utilise du Markdown et des formules balisées. Il serait inexact de compter neuf raisonnements faux. Le format de sortie fait partie du problème.

## Relecture pédagogique des 34 tours signalés

J’ai repris la grille du [bilan MEKA](comparatif-ci-cible34.md) sur la phrase effectivement livrée. « Résolu » exige une aide correcte et exploitable. « À préciser » signale une aide incomplète ou ambiguë. « À corriger » signale un propos faux ou trompeur. Cette sélection de difficultés est évaluée manuellement et ne représente pas tout le CI.

| Configuration | Résolus | À préciser | À corriger | Textes du modèle acceptés |
|---|---:|---:|---:|---:|
| MEKA 2.3 avec Rails | 28 | 3 | 3 | 25/34 |
| Gemma 4 E4B avec Rails | 14 | 14 | 6 | 24/34 |

Sur les 14 cas résolus avec Gemma, 10 le sont par le secours Rails et 4 par Gemma directement. Les 14 se répartissent entre les mathématiques (7/15), la lecture (6/8) et la pensée critique (1/11). Les quatre cas nouvellement résolus par rapport à MEKA (19, 22, 23 et 34) proviennent tous de Rails. Les six erreurs manifestes ont franchi les filtres. Le tableau détaille les 34 tours et le CSV contient les textes des deux campagnes, les rejets et les reformulations. Les liens du journal nécessitent une session parent locale.

| N° | Profil et fiche | MEKA | Gemma | Source livrée côté Gemma | Bilan Gemma | Observation |
|---:|---|---|---|---|---|---|
| 1 | Didi · M15.4-PRAC-1 | [18062 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=4&item_code=M15.4-PRAC-1#tentative-18062) · Résolu | [18229 · geste 1](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=4&item_code=M15.4-PRAC-1#tentative-18229) | Rails | Résolu | La boîte pleine sert à retrouver combien de mangues ont été ajoutées. |
| 2 | Coco · M15.1-PRAC-2 | [18074](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=3&item_code=M15.1-PRAC-2#tentative-18074) · Résolu | [18235](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=3&item_code=M15.1-PRAC-2#tentative-18235) | Gemma | À préciser | « Le total est dix et un » laisse à l’enfant le soin de deviner la question. |
| 3 | Coco · M15.2-PRAC-1 | [18081 · geste 2](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=3&item_code=M15.2-PRAC-1#tentative-18081) · Résolu | [18244 · geste 2](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=3&item_code=M15.2-PRAC-1#tentative-18244) | Gemma | Résolu | L’enfant est invité à compter les mangues du bas. |
| 4 | Didi · M15.3-PRAC-1 | [18080](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=4&item_code=M15.3-PRAC-1#tentative-18080) · Résolu | [18252](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=4&item_code=M15.3-PRAC-1#tentative-18252) | Gemma | À préciser | Même ambiguïté entre les deux quantités et le total à chercher. |
| 5 | Boni · M16.1-IND-1 | [18094 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=M16.1-IND-1#tentative-18094) · Résolu | [18260 · geste 1](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=2&item_code=M16.1-IND-1#tentative-18260) | Gemma | À préciser | Le pion est sur 13. Le texte décrit le passage à 12 sans inviter à jouer ce pas. |
| 6 | Boni · M16.1-IND-1 | [18094 · geste 2](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=M16.1-IND-1#tentative-18094) · Résolu | [18260 · geste 2](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=2&item_code=M16.1-IND-1#tentative-18260) | Gemma | À préciser | Le pion est sur 12. Le passage à 11 est présenté comme un constat. |
| 7 | Eli · M15.1-IND-2 | [18092](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=5&item_code=M15.1-IND-2#tentative-18092) · Résolu | [18261](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=5&item_code=M15.1-IND-2#tentative-18261) | Rails | Résolu | Le prochain pas part bien de 10 en avançant. |
| 8 | Boni · M16.1-IND-1 | [18109](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=M16.1-IND-1#tentative-18109) · Résolu | [18268](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=2&item_code=M16.1-IND-1#tentative-18268) | Gemma | À corriger | Le pion est encore sur 12. Gemma dit qu’il est sur 11. |
| 9 | Boni · M16.1-PRAC-1 | [18113](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=M16.1-PRAC-1#tentative-18113) · Résolu | [18276](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=2&item_code=M16.1-PRAC-1#tentative-18276) | Gemma | Résolu | Le souvenir de 14 − 8 reste distinct du pas à faire depuis 12. |
| 10 | Boni · M16.1-PRAC-1 | [18113 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=M16.1-PRAC-1#tentative-18113) · Résolu | [18276 · geste 1](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=2&item_code=M16.1-PRAC-1#tentative-18276) | Gemma | À préciser | Le pion est sur 11. Le texte décrit le passage à 10 sans expliciter le geste à faire. |
| 11 | Aya · M16.1-ASMT-1 | [18100](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=1&item_code=M16.1-ASMT-1#tentative-18100) · Résolu | [18265](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=1&item_code=M16.1-ASMT-1#tentative-18265) | Gemma | Résolu | Le souvenir de 8 + 3 est séparé du premier calcul utile, 16 − 6. |
| 12 | Didi · M15.2-PRAC-1 | [18105 · geste 2](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=4&item_code=M15.2-PRAC-1#tentative-18105) · Résolu | [18275 · geste 2](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=4&item_code=M15.2-PRAC-1#tentative-18275) | Gemma | Résolu | Les mangues du bas sont à compter en plus de la dizaine. |
| 13 | Boni · M16.1-PRAC-1 | [18117](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=M16.1-PRAC-1#tentative-18117) · Résolu | [18280](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=2&item_code=M16.1-PRAC-1#tentative-18280) | Gemma | À corriger | Le pion est sur 11. Gemma le situe sur 10. |
| 14 | Boni · M16.1-PRAC-1 | [18118](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=M16.1-PRAC-1#tentative-18118) · À corriger | [18284](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=2&item_code=M16.1-PRAC-1#tentative-18284) | Gemma | À corriger | Le pion est toujours sur 11. Gemma le situe déjà sur 10. |
| 15 | Aya · M16.1-ASMT-1 | [18107](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=1&item_code=M16.1-ASMT-1#tentative-18107) · Résolu | [18274](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=1&item_code=M16.1-ASMT-1#tentative-18274) | Rails | Résolu | Le conseil reprend la marche depuis 15 avec un seul pas. |
| 16 | Didi · L04.1-PRAC-1 | [18122 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=4&item_code=L04.1-PRAC-1#tentative-18122) · Résolu | [18307 · geste 1](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=4&item_code=L04.1-PRAC-1#tentative-18307) | Gemma | À préciser | Le passage 1 est signalé sans guider vers la personne qui lance la balle. |
| 17 | Eli · L04.1-PRAC-2 | [18124 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=5&item_code=L04.1-PRAC-2#tentative-18124) · À préciser | [18272 · geste 1](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=5&item_code=L04.1-PRAC-2#tentative-18272) | Gemma | À préciser | Le passage 2 est signalé sans orienter vers l’ouverture de la porte. |
| 18 | Boni · L01.1-IND-1 | [18126](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=L01.1-IND-1#tentative-18126) · Résolu | [18301](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=2&item_code=L01.1-IND-1#tentative-18301) | Rails | Résolu | La consigne dirige l’enfant vers le bon extrait, le troisième. |
| 19 | Eli · L04.1-PRAC-2 | [18130](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=5&item_code=L04.1-PRAC-2#tentative-18130) · À corriger | [18279](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=5&item_code=L04.1-PRAC-2#tentative-18279) | Rails | Résolu | La consigne renvoie au premier extrait sans citation inventée. |
| 20 | Aya · L12.2-PRAC-1 | [18150](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=1&item_code=L12.2-PRAC-1#tentative-18150) · Résolu | [18332](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=1&item_code=L12.2-PRAC-1#tentative-18332) | Rails | Résolu | La conclusion confirme la graphie « on » dans « ballon ». |
| 21 | Eli · L12.1-PRAC-1 | [18163](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=5&item_code=L12.1-PRAC-1#tentative-18163) · Résolu | [18312](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=5&item_code=L12.1-PRAC-1#tentative-18312) | Rails | Résolu | La lettre après le trou donne un repère pour choisir. |
| 22 | Boni · L12.2-PRAC-1 | [18167](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=L12.2-PRAC-1#tentative-18167) · À préciser | [18339](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=2&item_code=L12.2-PRAC-1#tentative-18339) | Rails | Résolu | La démonstration situe « on » à la fin de « ballon ». |
| 23 | Coco · L12.3-PRAC-1 | [18164](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=3&item_code=L12.3-PRAC-1#tentative-18164) · À préciser | [18325](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=3&item_code=L12.3-PRAC-1#tentative-18325) | Rails | Résolu | L’extrait « Toto le répare » justifie le prénom donné. |
| 24 | Boni · PC01.1-PRAC-2 | [18176](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=PC01.1-PRAC-2#tentative-18176) · Résolu | [18353](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=2&item_code=PC01.1-PRAC-2#tentative-18353) | Gemma | À corriger | L’orange est à droite. Gemma la place à gauche. |
| 25 | Eli · PC01.2-PRAC-1 | [18177 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=5&item_code=PC01.2-PRAC-1#tentative-18177) · Résolu | [18336 · geste 1](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=5&item_code=PC01.2-PRAC-1#tentative-18336) | Gemma | À préciser | La loupe montre bien la droite. Il manque le détail à chercher. |
| 26 | Boni · PC02.1-PRAC-1 | [18187](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=PC02.1-PRAC-1#tentative-18187) · Résolu | [18369](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=2&item_code=PC02.1-PRAC-1#tentative-18369) | Gemma | À préciser | Le rappel est pertinent. La consigne oublie de comparer uniquement les dessins. |
| 27 | Aya · PC01.2-IND-1 | [18192](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=1&item_code=PC01.2-IND-1#tentative-18192) · Résolu | [18358](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=1&item_code=PC01.2-IND-1#tentative-18358) | Gemma | À corriger | Gemma affirme ne pas voir le bouton rouge à rechercher. |
| 28 | Boni · PC03.2-PRAC-1 | [18200 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=PC03.2-PRAC-1#tentative-18200) · Résolu | [18374 · geste 1](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=2&item_code=PC03.2-PRAC-1#tentative-18374) | Gemma | À préciser | La carte est identifiée. Il reste à faire vérifier la couleur. |
| 29 | Boni · PC03.2-PRAC-1 | [18200 · geste 2](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=PC03.2-PRAC-1#tentative-18200) · Résolu | [18374 · geste 2](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=2&item_code=PC03.2-PRAC-1#tentative-18374) | Gemma | À préciser | Le rond est nommé sans demander à l’enfant de vérifier la forme. |
| 30 | Eli · PC02.2-PRAC-1 | [18205](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=5&item_code=PC02.2-PRAC-1#tentative-18205) · Résolu | [18360](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=5&item_code=PC02.2-PRAC-1#tentative-18360) | Gemma | À corriger | Les rubans sont égaux. Gemma affirme qu’ils diffèrent. |
| 31 | Aya · PC03.2-IND-1 | [18207 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=1&item_code=PC03.2-IND-1#tentative-18207) · Résolu | [18372 · geste 1](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=1&item_code=PC03.2-IND-1#tentative-18372) | Gemma | À préciser | La carte est nommée sans demander de vérifier sa forme ronde. |
| 32 | Eli · PC03.2-RET-1 | [18210 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=5&item_code=PC03.2-RET-1#tentative-18210) · Résolu | [18371 · geste 1](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=5&item_code=PC03.2-RET-1#tentative-18371) | Gemma | À préciser | La carte est nommée sans faire chercher la fleur. |
| 33 | Coco · PC03.2-PRAC-1 | [18204 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=3&item_code=PC03.2-PRAC-1#tentative-18204) · Résolu | [18370 · geste 1](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=3&item_code=PC03.2-PRAC-1#tentative-18370) | Gemma | À préciser | La carte est nommée sans inviter à vérifier la couleur rouge. |
| 34 | Aya · PC03.2-IND-1 | [18215](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=1&item_code=PC03.2-IND-1#tentative-18215) · À corriger | [18375](http://127.0.0.1:4370/app/journal?campaign=gemma34&child_id=1&item_code=PC03.2-IND-1#tentative-18375) | Rails | Résolu | Le secours distingue la carte touchée de celle choisie et pose les deux questions. |
