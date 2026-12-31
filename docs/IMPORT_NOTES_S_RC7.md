# Catalogue RC7 · Import S/1.1

**État au 31 décembre 2026 à 18 h 39 UTC** · 3 294 références notées. Le complément ajoute 37 S1 et 35 S2. Total de 1 054 S1, 2 056 S2 et 184 S3. Les 72 exercices restent bloqués dans le parcours élève. Les relevés des 3 294 exercices et des 3 222 notes antérieures sont identiques avant et après. Les 28 droits d’entraînement demeurent inchangés. Deux tests Rails et 31 assertions réussis, 549 unités vérifiées. [Sauvegarde et contrôles](../../sauvegardes/avant-notes-s-ipa-rc7-20261231-1336/).

## Complément phonétique · Lecture CI

Le [complément S/1.1](../config/meka/s_1_1_rc7_ipa.json) porte sur les seules références des douze unités de lecture CI dont l’audio est bloqué. Empreinte SHA-256 `ee518a0c0e7c4f393814c2a0a0089e6e86d40ec498e409373b740e0c9846efa5`. Le dépôt arbitré des 3 222 autres notes reste intact.

La décision `theoretical_ipa` indique une estimation par Astra sur la consigne, les propositions et les transcriptions phonétiques du catalogue. Les 336 occurrences correspondent aux sons prévus dans les instructions et les choix, avec 334 identifiants distincts. Aucune piste sonore n’a été écoutée. Aucun second évaluateur n’a noté ce complément. Revoir ces estimations lorsque les prises seront disponibles si leur rendu change la tâche. La notation ne lève aucune réserve studio.

Les repères S1 sont le repérage d’un son donné, le comptage direct et la fusion dans un ordre fourni. Plusieurs réponses indépendantes restent S1. S2 correspond notamment à la comparaison de deux dénombrements, à l’extraction d’un son commun suivie de sa localisation, à la transformation d’un mot ou au passage d’une suite de sons à un code de positions. Les tâches examinées n’exigent ni stratégie à concevoir, ni inférence à partir d’indices dispersés, ni contrôle de validité d’une preuve.

| Unité | E01 | E02 | E03 | E04 | E05 | E06 |
|---|---|---|---|---|---|---|
| R-CI-D04 | S1 | S1 | S1 | S1 | S1 | S1 |
| R-CI-D05 | S1 | S1 | S1 | S1 | S1 | S1 |
| R-CI-P01 | S1 | S1 | S1 | S1 | S1 | S1 |
| R-CI-P02 | S1 | S2 | S1 | S2 | S2 | S1 |
| R-CI-P03 | S1 | S2 | S2 | S1 | S1 | S1 |
| R-CI-P04 | S1 | S1 | S2 | S2 | S2 | S1 |
| R-CI-P05 | S1 | S2 | S1 | S1 | S1 | S1 |
| R-CI-P06 | S2 | S2 | S2 | S2 | S2 | S2 |
| R-CI-P07 | S2 | S2 | S2 | S2 | S2 | S2 |
| R-CI-P08 | S2 | S2 | S2 | S2 | S2 | S2 |
| R-CI-P09 | S1 | S1 | S1 | S2 | S2 | S1 |
| R-CI-P10 | S2 | S2 | S2 | S2 | S2 | S2 |

La commande `INCLUDE_IPA=1 bin/rails meka_v2:import_complexity` vérifie les 3 222 notes déjà en place, les révisions, les codes bloqués et les transcriptions ordonnées avant import. Pour reproduire le complément sur une base locale identique, renseigner aussi `CONFIRM_S_SHA256` avec l’empreinte du complément. Après l’import, la commande ordinaire vérifie les deux lots. Toute modification des pistes ou du blocage audio impose de réexaminer ce lot avant réimport.

La requête `ExerciseComplexityRating.current.where(rubric_version: "S/1.1", decision: "theoretical_ipa")` permet d’isoler ces 72 estimations. Pour l’accès élève, garder les contrôles de Programme et Voice. Pour l’entraînement, garder les contrôles de TrainingPolicy indépendamment de la présence d’une note S.

## Premier import · 3 222 notes

Le 31 décembre 2026 à 18 h 19 UTC, la base locale `meka_v2_development` a reçu 3 222 notes dans `exercise_complexity_ratings` par décision d’Éric. Seules les références sont notées. Lors de ce premier import, les 72 exercices CI bloqués par l’audio étaient encore sans note. Aucun droit SFT ne découle de la note.

| Matière | S1 | S2 | S3 | Sans note |
|---|---:|---:|---:|---:|
| Maths | 488 | 1 114 | 30 | 0 |
| Lecture | 487 | 583 | 34 | 72 |
| Pensée critique | 42 | 324 | 120 | 0 |
| Total | 1 017 | 2 021 | 184 | 72 |

## Traçabilité

La [source arbitrée](../../docs/arbitrage_s_catalogue_v1_1/arbitrage_humain/notation_s_3294.candidat.json) reste intacte avec son statut historique antérieur à l’import. Son SHA-256 est `30addd5bd3648abbf972c133fc10a69a49bf87cf36fcfe6aa360407d79b92370`. Voir le [bilan de l’arbitrage](../../docs/arbitrage_s_catalogue_v1_1/arbitrage_humain/BILAN.md) pour la limite d’accord entre évaluateurs. La répartition importée ne constitue pas une validation empirique auprès d’élèves.

Chaque note conserve la version de grille, les empreintes du fichier, de la grille et de la tâche publique, les révisions Rails et catalogue, la version locale de l’exercice, le motif, la date et les identifiants de référence. Les trois votes directs sont distincts des treize décisions par analogie. Les soixante précédents de calibration sont conservés.

Pour retrouver les notes valables, utiliser la portée `current`. Elle écarte les versions dépassées sans effacer leur historique. Vérifier séparément les règles de TrainingPolicy pour toute sélection SFT.

```ruby
ratings = ExerciseComplexityRating.current.where(rubric_version: "S/1.1")
ratings.group(:s_level).count
ratings.find_by(exercise: Exercise.find_by!(code: "M-CE1-C01-TROIS1"))
```

## Contrôles et reprise locale

La tâche `bin/rails meka_v2:import_complexity` effectue un contrôle sans écriture par défaut. Pour reproduire l’import sur une base locale RC7 compatible, la variable `CONFIRM_S_SHA256` doit contenir l’empreinte ci-dessus. Le service vérifie les révisions et les suspensions avant insertion. Un lot identique reste intact et tout lot partiel ou différent est refusé.

- Deux tests Rails, 18 assertions. Vérification après import de toutes les notes et des 72 codes sans note.
- `MekaV2::PrimaryCatalogue.verify!` valide 549 unités, 549 reçus et 3 294 exercices.
- [Sauvegarde PostgreSQL et relevés](../../sauvegardes/avant-notes-s-v11-20261231-1316/) protégés localement. Les relevés avant et après contiennent les droits, les statuts et une empreinte par ligne complète. Ils sont identiques à l’octet, SHA-256 `e952043be09f1205f2fbdf55b7733af3dd708774734c5edb38de7078555ae6d4`.
- 3 259 exercices relus, 28 approuvés et autorisés à l’entraînement, 7 brouillons. Aucune publication autorisée.
