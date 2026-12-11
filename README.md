# Mekalio Lab

Le laboratoire Rails relie les données préparées sur le Mac, les expériences, les décisions et les avis enseignants. Les observateurs consultent les résultats. Les enseignants accèdent aux missions qui leur sont attribuées.

## Reprendre une installation existante

Avec Ruby 3.4.4 et PostgreSQL, appliquer les migrations puis actualiser les données historiques depuis les archives du Mac.

```sh
bin/rails db:migrate
MEKA01_ROOT=/chemin/vers/meka_01 bin/rails mekalio:refresh_evidence
```

## Initialiser une installation

La tâche `mekalio:import_all` utilise un administrateur actif. Pour un premier import, définir `MEKALIO_ADMIN_EMAIL` et `MEKALIO_ADMIN_PASSWORD` dans l’environnement. L’option `MEKALIO_DEMO=1` crée les comptes et les missions de démonstration en environnement local. Leurs avis restent identifiés comme essais. Les comptes marqués « démonstration » sont désactivés en production.

## Relecture du programme CI

La tâche ci-dessous importe les 46 unités du programme, de N01 à N22 en mathématiques, de L01 à L12 en lecture et de PC01 à PC12 en pensée critique. Dans le catalogue, chaque version porte le statut **À relire** et sa mission réunit le cours, les exercices et l’évaluation. Les versions et missions déjà importées par le pilote sont réutilisées si leurs textes sont identiques.

```sh
MEKA01_ROOT=/chemin/vers/meka_01 bin/rails mekalio:import_ci_curriculum
```

La tâche `mekalio:import_ci_pilot` reste disponible pour limiter l’import à N02, L01 et PC01. Ajouter `DEMO_TEACHER_CODE=ENS-01` pour attribuer les missions au compte enseignant de démonstration local.

Les trois rubriques de N01 réunissent ses six fiches historiques. Le cours reprend la carte des notions et les méthodes (01 et 02), les exercices reprennent la banque d’entraînement (03), et l’évaluation rassemble les vérifications réservées, le bilan et le tableau de couverture (04 à 06). Les chemins de chaque source sont conservés avec la version.

Un nouvel import des mêmes textes retrouve les mêmes versions. Si un texte change, une nouvelle version et une nouvelle mission sont créées. Les enseignants affectés à la première mission continuent de travailler sur son contenu. Dans **Missions**, l’administrateur peut attribuer la même version à plusieurs enseignants. Dans **Catalogue**, la fiche de chaque version affiche ensemble les trois documents et les avis enseignants correspondants.

Pour transférer une unité, exporter sa notion puis envoyer le JSON depuis **Imports & Sync**. Le code de chapitre distingue le parcours de lecture de son ancienne amorce.

```sh
NOTION=N02 SUBJECT=maths CHAPTER=BLOC-1 bin/rails mekalio:export_bundle > n02.json
NOTION=L01 SUBJECT=lecture CHAPTER=LECTURE-CI bin/rails mekalio:export_bundle > l01.json
NOTION=PC01 SUBJECT=critical_thinking CHAPTER=PENSEE-CRITIQUE-CI bin/rails mekalio:export_bundle > pc01.json
```

Sur la destination, commencer avec le catalogue CI initialisé. L’import JSON retrouve ou crée les entrées des parcours de lecture et de pensée critique. L’administrateur y choisit les destinataires des missions.

## Envoyer un lot puis récupérer les avis

Depuis la base Rails du Mac, exporter une notion dans un fichier JSON. La notion et son chapitre doivent exister dans le catalogue de destination. Le lot contient les correspondances privées des candidats avant publication. Le transférer par l’espace administrateur **Imports & Sync** ou par l’API avec un jeton administrateur.

```sh
NOTION=N02 bin/rails mekalio:export_bundle > n02.json
python3 scripts/sync_local.py push --url "$MEKALIO_URL" --token "$MEKALIO_TOKEN" --file n02.json
python3 scripts/sync_local.py pull-reviews --url "$MEKALIO_URL" --token "$MEKALIO_TOKEN" --out avis.json
```

Le reçu indique les lignes envoyées, enregistrées et rejetées pour chaque catégorie. Un lot refusé est annulé en entier. Un renvoi du même fichier accepté retrouve son reçu.

### Captures du simulateur

Une capture est une image PNG ou JPEG sous forme d’URI de données, par exemple `data:image/png;base64,…`. Pour une nouvelle notion, le préparateur peut joindre les images suivantes au JSON.

| Emplacement | Image |
|---|---|
| `exercises[].metadata.capture_scene` | Scène présentée à l’enfant |
| `exercises[].metadata.captures_gestes[case_code]` | Dernier geste enregistré pour ce cas |
| `blind_duel_items[].candidate_payloads[lettre].capture_effet` | Scène après l’exécution de l’outil de ce candidat |

La lettre, par exemple `A`, correspond à l’affectation scellée de ce cas. Utiliser des captures sans nom de modèle. Les captures affichées sont conservées dans la copie du contenu accompagnant l’avis. Quand une scène historique possède uniquement une description, l’interface distingue la reconstitution d’une capture. La lecture à voix haute utilise la voix française disponible sur l’appareil.

### Relectures

Depuis **Missions → Créer une mission**, l’administrateur choisit un type, décrit le travail et sélectionne les unités ou notions. Une mission de relecture conserve la version choisie pour chaque unité. Le titre sert à retrouver le travail dans la file de l’enseignant. Un titre est proposé si le champ reste vide. La fiche de la mission permet ensuite de l’attribuer à un ou plusieurs enseignants. Chacun avance et rend ses propres avis. Les duels se rattachent à une seule comparaison à l’aveugle. Une fois un duel enseignant clos, les nouveaux votes s’arrêtent et l’administrateur peut consulter la correspondance enregistrée avec chaque avis. L’export réunit les avis effectivement soumis par des comptes enseignants. Le champ `reviewed_content` contient les éléments présentés et leur version. Un avis historique sans instantané conserve la valeur `null`.

## Tests

```sh
bin/rails test
```
