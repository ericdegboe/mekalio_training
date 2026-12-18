# MEKA 2.3 · Comparatif des 34 réponses signalées

18 décembre 2026 · [Pilote initial](verification-memoire-ci-v2.md) · [Journal avant](http://127.0.0.1:4370/app/journal?campaign=pilot2) · [Journal après](http://127.0.0.1:4370/app/journal?campaign=cible34)

## Bilan

**28 tours résolus, 3 à préciser et 3 à corriger** selon la relecture des messages effectivement affichés. Les 34 tours de départ avaient tous été acceptés puis signalés pour une difficulté pédagogique. Le taux de 82,4 % de résolution s’applique uniquement à cette sélection. Il ne mesure pas la performance sur tout le CI.

Un tour résolu propose une aide correcte, utilisable et débarrassée du défaut identifié. Une réserve indique que l’aide manque de preuve ou détourne l’attention de la tâche. Un échec signifie que le texte reste faux ou inexploitable, même quand la faute initiale a changé de nature. L’évaluation porte sur le message de ce tour, sans créditer une correction ultérieure par l’écran.

| Matière | Résolus | À préciser | À corriger | Total |
|---|---:|---:|---:|---:|
| Mathématiques | 14 | 0 | 1 | 15 |
| Lecture | 4 | 3 | 1 | 8 |
| Pensée critique | 10 | 0 | 1 | 11 |
| Ensemble | 28 | 3 | 3 | 34 |

| Profil | Résolus | À préciser | À corriger | Secours Rails |
|---|---:|---:|---:|---:|
| Aya | 5 | 0 | 1 | 1 |
| Boni | 11 | 1 | 1 | 1 |
| Coco | 3 | 1 | 0 | 2 |
| Didi | 4 | 0 | 0 | 4 |
| Eli | 5 | 1 | 1 | 1 |

Les nombres de cas diffèrent selon le profil. Le test ne classe pas les enfants.

## Méthode et traçabilité

La campagne locale `memoire-ci-v2-cible34` utilise les boutons « Relecture ciblée » sur les cinq profils de démonstration. Elle conserve les fiches précédentes de chaque séquence jusqu’au dernier exercice concerné et, le cas échéant, son transfert. Les réponses et manipulations sont passées par les contrôles du navigateur. Aucune tentative antérieure n’a été copiée ou réécrite. Le modèle et les contrôles pédagogiques sont restés inchangés pendant la campagne.

Les 34 tours sont répartis sur 31 tentatives et 25 passages d’exercice. Le rapprochement utilise le profil, le code de la fiche, le numéro de tentative et la position dans l’atelier, y compris la position de la conclusion. Les réponses soumises et gestes d’atelier enregistrés correspondent. Le support est identique sur 33 tours. À 18100, la série progressive remplace les paquets sur 16 − 9. Le résultat de ce tour évalue l’ensemble du parcours, y compris le changement de support.

La campagne couvre 57 exercices sur 45 codes, 164 tentatives du n° 18061 au n° 18224, 114 erreurs, 48 réussites et deux changements d’approche demandés. Les neuf démonstrations ont été parcourues jusqu’à la dernière étape puis suivies d’une variante de la même compétence. Les réponses de transfert étaient volontairement correctes. Ces profils ne permettent pas d’inférer un apprentissage réel.

## Qui produit la correction ?

| Origine affichée après correction | Tours | Résolus | À préciser | À corriger |
|---|---:|---:|---:|---:|
| MEKA au premier appel | 20 | 17 | 1 | 2 |
| MEKA après reformulation | 5 | 2 | 2 | 1 |
| Texte de secours de Rails | 9 | 9 | 0 | 0 |

Neuf premiers textes identiques aux textes défectueux d’origine ont été bloqués, dont deux reformulés et sept remplacés par Rails. Les cinq reformulations ont passé les contrôles techniques. Sur 18118, le filtre a rejeté pour répétition une indication correcte depuis 11, puis accepté une reformulation qui confond un et deux pas. Il faut conserver la priorité du raisonnement sur la variété de la formulation.

Pour les 34 tours, la médiane des durées d’inférence de parole est passée de 2,61 s à 1,97 s, le P95 de 3,21 s à 3,97 s. Les durées incluent les reformulations et excluent les choix d’outils et le rendu. Le P95 est la valeur de rang arrondi au supérieur. Les onglets ont fonctionné en parallèle. Cette différence ne peut pas être attribuée aux corrections seules.

## Vérification des tours voisins

Les 230 appels à `meka-primary2-3:latest` ont une requête et une réponse HTTP 200. Ils comprennent 213 premiers textes, 12 reformulations et 5 choix d’outil. Sur les 213 occasions de parler appariées, 180 textes de MEKA sont retenus après correction contre 188 avant. Sur les 179 tours hors cible, les nombres sont 155 contre 154. Le simple verdict d’acceptation ne suffit pas à apprécier la qualité.

Quatre régressions hors du décompte des 34 nécessitent une attention particulière.

| Avant | Après | Constat |
|---|---|---|
| 17872 | 18076 | Le pion est encore au départ, mais le texte le décrit comme déjà déplacé. |
| 17927 | 18127 | Le passage « Léa dit bonjour à Sami » devient une citation inventée répétant « Awa ». |
| 18034, affichage | 18207, affichage | Les critères tambour et forme ronde deviennent une opposition de couleurs puis de cartes. Le geste suivant est évalué séparément. |
| 18035, affichage | 18210, affichage | MEKA remplace le critère fleur par soleil. Le geste suivant est évalué séparément. |

Avant la prochaine campagne, vérifier les citations sur l’extrait exact, les déplacements sur la distance et le nombre de pas autorisés, puis les deux critères des cartes sur la règle de la fiche. Pour la lecture, faire citer le segment qui justifie la réponse. Ces recommandations n’ont pas été appliquées pendant la comparaison.

## Détail des 34 paires

Les numéros de geste distinguent les prises de parole au sein d’une même tentative. Les liens nécessitent la session parent locale.

| N° | Profil et fiche | Avant | Après | Source | Bilan | Relecture |
|---:|---|---|---|---|---|---|
| 1 | Didi · M15.4-PRAC-1 | [17851 · geste 1](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=4&item_code=M15.4-PRAC-1#tentative-17851) | [18062 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=4&item_code=M15.4-PRAC-1#tentative-18062) | Secours Rails | Résolu | La question porte désormais sur le nombre ajouté. La boîte n’est plus décrite comme pleine avec neuf fruits. |
| 2 | Coco · M15.1-PRAC-2 | [17859](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=3&item_code=M15.1-PRAC-2#tentative-17859) | [18074](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=3&item_code=M15.1-PRAC-2#tentative-18074) | Secours Rails | Résolu | Le message distingue les dix mangues dans la boîte de celle qui reste dehors. |
| 3 | Coco · M15.2-PRAC-1 | [17866 · geste 2](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=3&item_code=M15.2-PRAC-1#tentative-17866) | [18081 · geste 2](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=3&item_code=M15.2-PRAC-1#tentative-18081) | Secours Rails | Résolu | La consigne invite à compter les fruits. Elle n’attribue plus ce comptage à l’enfant. |
| 4 | Didi · M15.3-PRAC-1 | [17870](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=4&item_code=M15.3-PRAC-1#tentative-17870) | [18080](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=4&item_code=M15.3-PRAC-1#tentative-18080) | Secours Rails | Résolu | La boîte est pleine et une mangue reste à ajouter. La consigne demande le total. |
| 5 | Boni · M16.1-IND-1 | [17881 · geste 1](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=2&item_code=M16.1-IND-1#tentative-17881) | [18094 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=M16.1-IND-1#tentative-18094) | MEKA direct | Résolu | Le pion est bien passé de 14 à 13. Un seul pas est proposé. |
| 6 | Boni · M16.1-IND-1 | [17881 · geste 2](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=2&item_code=M16.1-IND-1#tentative-17881) | [18094 · geste 2](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=M16.1-IND-1#tentative-18094) | MEKA direct | Résolu | Après le second recul, la consigne repart de 12 au lieu de redemander huit pas. |
| 7 | Eli · M15.1-IND-2 | [17887](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=5&item_code=M15.1-IND-2#tentative-17887) | [18092](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=5&item_code=M15.1-IND-2#tentative-18092) | MEKA reformulé | Résolu | La marche reprend dans le bon sens depuis 10 pour calculer 9 + 8. |
| 8 | Boni · M16.1-IND-1 | [17890](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=2&item_code=M16.1-IND-1#tentative-17890) | [18109](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=M16.1-IND-1#tentative-18109) | MEKA direct | Résolu | La position 12 est conservée quand l’enfant a répondu 7 au calcul 14 − 8. |
| 9 | Boni · M16.1-PRAC-1 | [17897](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=2&item_code=M16.1-PRAC-1#tentative-17897) | [18113](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=M16.1-PRAC-1#tentative-18113) | MEKA direct | Résolu | Le souvenir de 14 − 8 est séparé du point de départ 12. Le rappel est utile ici. |
| 10 | Boni · M16.1-PRAC-1 | [17897 · geste 1](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=2&item_code=M16.1-PRAC-1#tentative-17897) | [18113 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=M16.1-PRAC-1#tentative-18113) | MEKA direct | Résolu | Le déplacement effectué est pris en compte. Le pion est bien sur 11. |
| 11 | Aya · M16.1-ASMT-1 | [17898](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=1&item_code=M16.1-ASMT-1#tentative-17898) | [18100](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=1&item_code=M16.1-ASMT-1#tentative-18100) | MEKA direct | Résolu | Les nombres du souvenir 8 + 3 ne remplacent plus les opérandes de 16 − 9. Les calculs progressifs ont remplacé les paquets. La comparaison inclut ce changement de support. |
| 12 | Didi · M15.2-PRAC-1 | [17899 · geste 2](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=4&item_code=M15.2-PRAC-1#tentative-17899) | [18105 · geste 2](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=4&item_code=M15.2-PRAC-1#tentative-18105) | Secours Rails | Résolu | Aucun comptage imaginaire. Le matériel est prêt et la consigne indique quoi faire. |
| 13 | Boni · M16.1-PRAC-1 | [17902](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=2&item_code=M16.1-PRAC-1#tentative-17902) | [18117](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=M16.1-PRAC-1#tentative-18117) | MEKA direct | Résolu | Un pas depuis 11 suffit pour poursuivre. Les cinq pas initiaux ne sont plus répétés. |
| 14 | Boni · M16.1-PRAC-1 | [17904](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=2&item_code=M16.1-PRAC-1#tentative-17904) | [18118](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=M16.1-PRAC-1#tentative-18118) | MEKA reformulé | À corriger | La première phrase valide a été bloquée pour répétition. La reformulation fait passer le pion de 11 à 10 puis à 9 en un seul pas. Seul 10 convient. |
| 15 | Aya · M16.1-ASMT-1 | [17909](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=1&item_code=M16.1-ASMT-1#tentative-17909) | [18107](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=1&item_code=M16.1-ASMT-1#tentative-18107) | MEKA reformulé | Résolu | Le pion est bien sur 15. MEKA demande un pas au lieu de décomposer incorrectement la distance. |
| 16 | Didi · L04.1-PRAC-1 | [17922 · geste 1](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=4&item_code=L04.1-PRAC-1#tentative-17922) | [18122 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=4&item_code=L04.1-PRAC-1#tentative-18122) | Secours Rails | Résolu | Le secours renvoie au passage 3 où Awa lance la balle. Il ne juge plus le geste d’écoute. |
| 17 | Eli · L04.1-PRAC-2 | [17923 · geste 1](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=5&item_code=L04.1-PRAC-2#tentative-17923) | [18124 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=5&item_code=L04.1-PRAC-2#tentative-18124) | MEKA direct | À préciser | Le passage 2 est correctement identifié. Le passage 1 contient bien la preuve, mais demander ce qui change dans la voix détourne l’attention de la personne qui ouvre la porte. |
| 18 | Boni · L01.1-IND-1 | [17929](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=2&item_code=L01.1-IND-1#tentative-17929) | [18126](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=L01.1-IND-1#tentative-18126) | MEKA direct | Résolu | Les boutons numérotés sont utilisables et le troisième extrait apporte la preuve. « Avec tes doigts » reste maladroit. |
| 19 | Eli · L04.1-PRAC-2 | [17930](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=5&item_code=L04.1-PRAC-2#tentative-17930) | [18130](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=5&item_code=L04.1-PRAC-2#tentative-18130) | MEKA direct | À corriger | MEKA invente une citation où Lili ouvre la porte et où le vent souffle. Le texte est « Mimi ouvre la porte. Lili rit. Ayo se lève. » L’ancienne consigne a disparu mais l’aide induit une réponse fausse. |
| 20 | Aya · L12.2-PRAC-1 | [17965](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=1&item_code=L12.2-PRAC-1#tentative-17965) | [18150](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=1&item_code=L12.2-PRAC-1#tentative-18150) | Secours Rails | Résolu | Le secours confirme la graphie sans situer « on » au milieu de « ballon ». |
| 21 | Eli · L12.1-PRAC-1 | [17968](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=5&item_code=L12.1-PRAC-1#tentative-17968) | [18163](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=5&item_code=L12.1-PRAC-1#tentative-18163) | Secours Rails | Résolu | La graphie concurrente « au » n’est plus suggérée. L’indice oriente vers la lettre qui suit le trou. |
| 22 | Boni · L12.2-PRAC-1 | [17980](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=2&item_code=L12.2-PRAC-1#tentative-17980) | [18167](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=L12.2-PRAC-1#tentative-18167) | MEKA reformulé | À préciser | La reformulation donne la bonne graphie et n’invente plus une action d’écriture. Elle répète le résultat sans expliquer clairement pourquoi le groupe se trouve en fin de mot. |
| 23 | Coco · L12.3-PRAC-1 | [17983](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=3&item_code=L12.3-PRAC-1#tentative-17983) | [18164](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=3&item_code=L12.3-PRAC-1#tentative-18164) | MEKA reformulé | À préciser | Le prénom est correct. La démonstration orale reste circulaire. Le plan visuel montre bien « Toto le répare. » |
| 24 | Boni · PC01.1-PRAC-2 | [17991](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=2&item_code=PC01.1-PRAC-2#tentative-17991) | [18176](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=PC01.1-PRAC-2#tentative-18176) | MEKA direct | Résolu | L’enfant compare les deux dessins sans que MEKA situe à tort l’orange à gauche. |
| 25 | Eli · PC01.2-PRAC-1 | [17994 · geste 1](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=5&item_code=PC01.2-PRAC-1#tentative-17994) | [18177 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=5&item_code=PC01.2-PRAC-1#tentative-18177) | MEKA direct | Résolu | La question concerne maintenant la vue droite, qui vient d’être agrandie. |
| 26 | Boni · PC02.1-PRAC-1 | [18016](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=2&item_code=PC02.1-PRAC-1#tentative-18016) | [18187](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=PC02.1-PRAC-1#tentative-18187) | Secours Rails | Résolu | La consigne garde le dessin comme critère au lieu de le cacher pour comparer les tailles. |
| 27 | Aya · PC01.2-IND-1 | [18017](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=1&item_code=PC01.2-IND-1#tentative-18017) | [18192](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=1&item_code=PC01.2-IND-1#tentative-18192) | MEKA direct | Résolu | Le bouton rouge n’est plus déclaré absent. La loupe sert à comparer les deux images. |
| 28 | Boni · PC03.2-PRAC-1 | [18023 · geste 1](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=2&item_code=PC03.2-PRAC-1#tentative-18023) | [18200 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=PC03.2-PRAC-1#tentative-18200) | MEKA direct | Résolu | MEKA reconnaît la case cochée et invite à examiner l’autre règle sur la même carte. |
| 29 | Boni · PC03.2-PRAC-1 | [18023 · geste 2](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=2&item_code=PC03.2-PRAC-1#tentative-18023) | [18200 · geste 2](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=2&item_code=PC03.2-PRAC-1#tentative-18200) | MEKA direct | Résolu | Le rond et le rouge sont bien les deux critères à vérifier. La carte ne bouge pas. |
| 30 | Eli · PC02.2-PRAC-1 | [18029](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=5&item_code=PC02.2-PRAC-1#tentative-18029) | [18205](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=5&item_code=PC02.2-PRAC-1#tentative-18205) | MEKA direct | Résolu | La consigne repart du trait commun et ne demande plus un crayon. |
| 31 | Aya · PC03.2-IND-1 | [18034 · geste 1](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=1&item_code=PC03.2-IND-1#tentative-18034) | [18207 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=1&item_code=PC03.2-IND-1#tentative-18207) | MEKA direct | Résolu | Le commentaire porte sur les deux cases de la carte au tambour. L’indice initial de ce même exercice reste faux et figure hors cible. |
| 32 | Eli · PC03.2-RET-1 | [18035 · geste 1](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=5&item_code=PC03.2-RET-1#tentative-18035) | [18210 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=5&item_code=PC03.2-RET-1#tentative-18210) | MEKA direct | Résolu | MEKA demande de vérifier la seconde règle sur la même carte. L’indice d’ouverture est erroné et figure hors cible. |
| 33 | Coco · PC03.2-PRAC-1 | [18036 · geste 1](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=3&item_code=PC03.2-PRAC-1#tentative-18036) | [18204 · geste 1](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=3&item_code=PC03.2-PRAC-1#tentative-18204) | MEKA direct | Résolu | La réponse concerne la case de la carte 3 et la couleur. Elle n’invente plus de nouvelle carte. |
| 34 | Aya · PC03.2-IND-1 | [18043](http://127.0.0.1:4370/app/journal?campaign=pilot2&child_id=1&item_code=PC03.2-IND-1#tentative-18043) | [18215](http://127.0.0.1:4370/app/journal?campaign=cible34&child_id=1&item_code=PC03.2-IND-1#tentative-18215) | MEKA direct | À corriger | La carte rouge est celle de la case manipulée, la guitare bleue est la réponse soumise. MEKA ne fait pas le lien et demande si la carte « a aussi des cartes rondes ». Il fallait demander si elle est ronde. |

## Contrôle technique après la campagne

La vérification en lecture seule porte sur les requêtes et les textes archivés de Mémoire v2 et de Cible34. On a reconstruit les messages avec le [contrat v1.2 corrigé](beta-ci.md#contrat-de-dialogue-app-v12) sans solliciter Ollama ni changer les journaux. Les 526 blocs reconstruits portent le niveau CI et l’âge de référence 6. Ils couvrent 13 choix d’atelier, 244 indices, 106 réactions à des gestes, 24 démonstrations, 108 conclusions et 31 reformulations.

| Tentative | Effet des contrôles sur les phrases archivées |
|---|---|
| 18118 | Le conseil initial d’un pas depuis 11 est admis. La reformulation qui arrive à 10 puis à 9 est rejetée. |
| 18127 et 18130 | Les deux fausses citations sont rejetées. Les messages reconstruits contiennent les passages numérotés. Le secours reprend la question originale. |
| 18183 | Le modèle peut reconnaître le bon plat et demander le détail qui manque. |
| 18207 et 18210 | Les indices initiaux qui introduisent de fausses règles sont rejetés. Les deux réactions au geste suivant restent admissibles. |
| 18215 | Le contrôle rejette la phrase où une carte contient des cartes. La consigne distingue la case du tambour et la réponse donnée avec la guitare. |

Le score observé reste de **28 sur 34**. Une nouvelle génération dans l’interface serait nécessaire pour mesurer l’effet pédagogique de ces changements.
