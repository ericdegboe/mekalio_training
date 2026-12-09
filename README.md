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

L’administrateur crée la mission et choisit les enseignants. Une fois un duel enseignant clos, les nouveaux votes s’arrêtent et l’administrateur peut consulter la correspondance enregistrée avec chaque avis. L’export réunit les avis effectivement soumis par des comptes enseignants. Le champ `reviewed_content` contient les éléments présentés et leur version. Un avis historique sans instantané conserve la valeur `null`.

## Tests

```sh
bin/rails test
```
