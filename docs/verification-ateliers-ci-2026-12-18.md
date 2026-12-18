# Vérification des ateliers du CI avec MEKA 2.3 · 18 décembre 2026

Les dix profils de démonstration ont terminé les trois matières de la [relecture guidée](http://127.0.0.1:4370/app/journal?campaign=replay). Les **1 008 variantes** des 46 niveaux et 149 acquis ont chacune reçu **entre une et quatre réponses fausses**. Les 1 163 erreurs ont entraîné 1 163 appels distincts à Ollama. Les 993 autres réponses sont des réussites avec aide. Les 15 séries de quatre erreurs se terminent par une démonstration.

## Quatre séquences à ouvrir dans le journal

Déverrouiller l’espace parent de la famille de démonstration si demandé. Le journal présente les essais les plus récents en tête. Ouvrir les lignes en commençant par le bas pour suivre le raisonnement.

| Séquence | Ce que montrent les traces |
|---|---|
| [Ido · 9 + 5](http://127.0.0.1:4370/app/journal?campaign=replay&child_id=9&item_code=M15.1-PRAC-1) | Après 85, MEKA choisit la boîte de dix. Une mangue est déplacée. Après 3, la boîte est retirée des choix et MEKA sélectionne la série 9 + 2, 9 + 3, 9 + 4. Trois mini-calculs sont manipulés, puis 14 est validé. L’ancienne consigne de la deuxième étape mentionne encore la boîte. |
| [Eli · 8 + 7](http://127.0.0.1:4370/app/journal?campaign=replay&child_id=5&item_code=M15.2-ASMT-2) | MEKA passe de la boîte à la série puis à la droite numérique. Après la quatrième erreur, l’application explique le passage par dix. « On prend 2 pour aller de 8 à 10. Il reste 5. Donc 10 + 5 = 15. » |
| [Gabi · Ordre du récit](http://127.0.0.1:4370/app/journal?campaign=replay&child_id=7&item_code=L04.2-IND-1) | La frise est suivie de cartes à ordonner. Le navigateur a confirmé trois placements et un retrait. L’écoute ralentie précède le retour à la frise avec la solution. |
| [Ido · Vérification d’une hypothèse](http://127.0.0.1:4370/app/journal?campaign=replay&child_id=9&item_code=PC09.1-ASMT-2) | L’enfant peut refaire l’expérience avec le vent. Deux essais sont enregistrés. Le quatrième appel est écarté et Rails fournit la démonstration. |

## Périmètre de la campagne

Les réponses ont été données par clics sur les contrôles de l’application dans le navigateur intégré et Chrome, avec plusieurs onglets en parallèle. Les profils se sont partagé le catalogue par paires d’exercices voisins. Chaque variante a été jouée par un seul profil. Les réponses n’ont été ni postées directement à l’API ni injectées dans la base. Les tests automatisés ont une base distincte.

La campagne locale `ateliers-ci-v1` reprend les énoncés en mode guidé, y compris les copies de bilans et de rappels. Cela permet de provoquer plusieurs erreurs sur un même énoncé sans modifier les règles du parcours habituel. Les 4 497 interactions et les 259 appels du [parcours précédent](verification-ci-2026-12-17.md) sont séparés de ces chiffres. Les dix profils ont conservé tous leurs niveaux validés.

Les colonnes de 1 à 4 indiquent le nombre d’exercices ayant reçu exactement ce nombre d’erreurs.

| Matière | Exercices | 1 | 2 | 3 | 4 | Appels à MEKA | Réponses saisies |
|---|---:|---:|---:|---:|---:|---:|---:|
| Mathématiques | 616 | 549 | 52 | 7 | 8 | 706 | 1 314 |
| Lecture | 259 | 224 | 24 | 6 | 5 | 310 | 564 |
| Pensée critique | 133 | 126 | 2 | 3 | 2 | 147 | 278 |
| **Total** | **1 008** | **899** | **78** | **16** | **15** | **1 163** | **2 156** |

| Profil | Exercices | Erreurs | Réponses saisies |
|---|---:|---:|---:|
| Aya | 102 | 121 | 220 |
| Boni | 102 | 124 | 225 |
| Coco | 102 | 117 | 219 |
| Didi | 102 | 134 | 232 |
| Eli | 102 | 122 | 223 |
| Fifi | 102 | 107 | 209 |
| Gabi | 101 | 113 | 212 |
| Hana | 100 | 107 | 206 |
| Ido | 98 | 106 | 203 |
| Jojo | 97 | 112 | 207 |

## Ce que MEKA a choisi et ce que l’enfant a vu

Le modèle local `meka-primary2-3:latest` a répondu en HTTP 200 aux 1 163 appels. La durée médiane était de 1 744 ms et le 95e centile de 2 391 ms pendant ces essais en parallèle.

| Décision | Nombre | Détail |
|---|---:|---|
| [Atelier choisi par MEKA](http://127.0.0.1:4370/app/journal?campaign=replay&origin=meka) | 1 119 | Un seul appel de fonction valide, parmi les outils proposés |
| [Atelier choisi par Rails](http://127.0.0.1:4370/app/journal?campaign=replay&origin=rails) | 39 | 38 appels écartés et une réponse textuelle après blocage |
| [Indice seul](http://127.0.0.1:4370/app/journal?campaign=replay&origin=text) | 5 | Réponse textuelle sans changement d’atelier |

Sur 1 125 réponses acceptées, 1 105 contenaient un appel d’outil sans phrase. Dans ces cas, l’application a rédigé la consigne à partir de l’activité. **20 textes du modèle** ont été utilisés directement. Les [38 réponses écartées](http://127.0.0.1:4370/app/journal?campaign=replay&exchange=rejected) comprennent 36 appels avec paramètres inattendus et deux choix d’outils absents de la liste. Le journal conserve le contenu brut, le motif et le message effectivement servi.

Le navigateur a confirmé **1 158 affichages**. 141 ateliers ont reçu au moins une manipulation, soit 272 gestes supplémentaires. Sur 67 outils disponibles, 63 ont été affichés et 47 manipulés. Quatre outils de pensée critique n’ont jamais été affichés pendant cette campagne. Il s’agit de `montrer_fente_regle_unique`, `rejouer_film_3_temps`, `separer_photo_et_bulles` et `comparer_positions_temoins`. Les tests de code vérifient les choix disponibles pour les 1 008 variantes. Ces quatre interfaces restent à vérifier par clics.

## Mémoire et corrections

- Pour 949 décisions, la mémoire contenait déjà des observations sur au moins un outil proposé. Dans 154 requêtes, MEKA a reçu un message de rôle `tool` résumant un atelier précédemment confirmé. La mémoire sépare l’affichage, la manipulation, la réussite sur un autre exercice et la réussite différée.
- Avant correction, 143 décisions incluaient dans leur contexte un indicateur de transfert influencé par des erreurs volontaires. Les traces historiques restent inchangées. Le calcul actuel exclut la relecture des mesures d’autonomie et de rétention. Le contrôle des dix profils dans les trois matières l’a confirmé.
- Les essais ont conduit à préciser que les fonctions n’acceptent aucun paramètre et à ajuster les consignes aux ateliers réellement affichés. Les séries progressives conservent l’étape précédente. La boîte de dix détaille désormais la décomposition finale.
- Le dernier contrôle a repéré [une consigne qui demandait de rendre la monnaie](http://127.0.0.1:4370/app/journal?campaign=replay&child_id=2&item_code=M22.6-PRAC-2) pour un paiement exact de 8 francs. Ce changement de tâche est maintenant bloqué. Un rappel sur les jours de la semaine a aussi été corrigé. Les dernières corrections ont été vérifiées par tests automatisés, sans deuxième passage complet par clics.

Les erreurs sont délibérées. Elles permettent de vérifier les changements de support et l’enregistrement des gestes. Elles ne mesurent pas l’efficacité pédagogique auprès d’enfants. Le rappel à trois jours a été testé avec une horloge contrôlée. La qualité sonore de toutes les consignes reste à évaluer sur les appareils visés.

## Refaire les contrôles

Depuis le dossier Rails, la première commande lit le journal de la famille locale de démonstration n° 1 dans une transaction en lecture seule. Elle vérifie la couverture, l’ordre des essais, les verdicts, les appels, la conformité des choix, les confirmations d’affichage et la fin des parcours. La seconde exécute les tests de code avec un transport Ollama contrôlé.

```sh
bin/rails runner script/audit_ci_replay.rb 1
PARALLEL_WORKERS=1 bin/rails test
```

Résultat de la suite Rails du 18 décembre 2026 — **169 tests, 39 784 assertions, aucun échec, aucune erreur, aucun test ignoré**.
