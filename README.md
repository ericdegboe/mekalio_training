# MEKA Primary V2

Cette branche utilise exclusivement les bases locales `meka_v2_development` et `meka_v2_test`. Voir le [rapport de construction et de rejeu](docs/RAPPORT_BDD_V2_IMPORT.md) et le [protocole de contre-vérification](docs/PROMPT_GEMINI_BDD_V2.md). Le catalogue reste interne. L’accès passe par `/login` puis `/admin`.

## Relecture de l’admin sur ordinateur

L’interface interne `/admin` se contrôle dans Chrome à **1 280 px de large**, en clair et en sombre. Chaque vague utilise son périmètre explicite. Les contrôles à 360 et 320 px concernent uniquement les écrans ou composants élève visés par une mission, ou une demande explicite de vérification mobile lors d’une refonte de la mise en page.

Pour [Maths CI V2-2](docs/MEKA-V2-revue-V2-2.md), lancer depuis `meka_admin/` avec Chrome et le module Node `playwright` déjà installés sur la machine.

```sh
NODE_PATH="$HOME/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules" \
  MEKA_MATH_SCOPE=V2-2 bin/rails test test/system/meka_v2_admin_test.rb
```

Le [test Rails](test/system/meka_v2_admin_test.rb) importe uniquement N01, N05, P01 et P05 dans une transaction de `meka_v2_test`. Le [contrôle Chrome](script/check_meka_admin.cjs) ouvre un profil temporaire, vérifie les cours dépliés, les exercices, les gestes et les onglets PDF, puis ferme le navigateur. Toute erreur de console, requête externe, vignette manquante ou sortie du cadre fait échouer le test. Avec `MEKA_MATH_SCOPE=V2-2`, l’entrée `RAILS_ENV=test bin/rails runner script/check_meka_browser.rb` lance ce même test desktop. Le parcours historique sans périmètre concerne l’application élève sous `/app`.

---

## Documentation historique V1

Les commandes ci-dessous concernent l’ancienne branche et ne doivent pas être exécutées sur V2.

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

## Du CP2 au CM2 et arbre depuis le CI

> Catalogue archivé le 19 décembre 2026. Les commandes d’import ci-dessous servent à l’historique. Les anciens exercices ont été retirés des séances enfants. Voir le [dossier de revue](docs/meka-v2/PROMPT_GEMINI.md).

[Contrats V2, atelier interne et contrôles Rails](docs/meka-v2/README.md) · [Historique du chantier 1](docs/chantier-1/README.md)

Le [catalogue primaire](../meka_01/programme/primaire/README.md) contient le manifeste, les cours et les fiches. La première année reste gérée par le service CI. Les imports suivants s’appuient sur ses 46 unités. Les trois matières et le CI doivent donc déjà exister dans la base cible. Le répertoire frère `meka_01` est utilisé par défaut. La variable `MEKA01_ROOT` permet de choisir un autre emplacement.

Dans **Catalogue → Arbre des connaissances**, choisir une classe pour afficher uniquement ses notions et les liens entre elles. **Toutes les classes** rétablit les liens entre années. **Voir la fiche complète** ouvre la fiche de la notion sélectionnée. Depuis une unité, **Acquis et suites** permet de revenir aux liens. Les notions CP2 à CM2 ont des codes préfixés par la classe pour conserver séparément les anciens essais.

La [carte interactive](../meka_01/programme/primaire/README.md#explorer-les-points) reprend les données du dernier lot terminé. La vue **3D** s’ouvre par défaut. Faire glisser pour tourner, choisir un point pour zoomer, puis **Isoler les liens** pour étudier ses voisins. Les points sont bleu ciel en mathématiques, roses en lecture et jaunes en pensée critique. Les flèches blanches indiquent les prérequis, les tirets vert menthe les passerelles et les pointillés rouges les réemplois. La pointe désigne la notion qui mobilise l’acquis.

La vue **2D** permet de déplacer la carte à plat. **Liens directs** permet de remonter à un acquis antérieur par un chemin de prérequis. **Proximité** compare les vecteurs d’acquis par l’indice de Jaccard pondéré. Les calculs s’effectuent dans le navigateur. Le programme `outils/visualiser.py` intègre `knowledge_space.js`, `knowledge_map.js` et leur feuille de style à la version hors ligne.

Dans les [fiches relues du CP au CM2](../meka_01/programme/primaire/REVUE_CP_CM2.md), les réponses attendues et les conseils sont regroupés dans un volet réservé à l’adulte. Les vignettes montrent la première étape. Dans la fiche, le bouton de suite révèle la seconde situation après une première réponse. Pour une restitution, masquer le texte avant de poser la question, puis le rouvrir. Les intitulés de matériel décrivent le support à préparer.

En développement local, après reconstruction et contrôle du manifeste, ces deux commandes importent le catalogue et contrôlent le rendu.

```sh
bin/rails runner script/import_primary_local.rb
bin/rails runner script/check_primary_rendering.rb
```

La première commande vérifie le contenu des documents et des fiches dans la transaction puis répète l’import. Une révision locale conserve les versions précédentes. Un brouillon généré et non attribué est archivé si une nouvelle version de la même unité le remplace. Un avis ou une affectation existante bloque ce remplacement automatique. Le reçu local conserve les lots antérieurs. La seconde commande ne fait que lire la base.

La tâche générique `mekalio:import_primary` appelle le service transactionnel seul. Elle ne réalise pas les contrôles supplémentaires du script local ni l’archivage de ses anciens brouillons. Les fiches de vérification, rappel et bilan sont isolées de l’entraînement de l’enfant. Les objets complets comprennent les réponses et les indications destinées aux adultes. Utiliser uniquement la projection de scène publique pour l’enfant. L’import ne produit aucune affectation, notification ou validation pédagogique.

## Interface élève MEKA V2

L’espace local s’ouvre sur [Mon primaire](http://127.0.0.1:3001/eleve). Après les migrations, `bin/rails runner script/seed_eleve_demo.rb` crée ou retrouve le compte local `famille.demo@meka.test` avec le mot de passe `Cahier-vivant-2026` et un profil de démonstration par classe. Le seed refuse de s’exécuter hors de la base locale de développement.

Les exercices utilisent la correction Rails et un état par enfant, unité et tour. Pour les lecteurs CP2–CM2, Chrome et Playwright sont nécessaires sur la machine hôte. Ils ouvrent les fichiers signés dans un navigateur privé sans accès au réseau. L’application récupère les dessins SVG de la planche et les commandes de manipulation autorisées. Le lecteur de relecture lui-même reste dans l’espace admin.

La voix du navigateur accompagne le texte affiché. En développement sur macOS, les 12 unités de Lecture avec texte français complet utilisent temporairement la voix Thomas de `/usr/bin/say` à la demande. La transcription reste côté serveur. Les 12 unités de phonèmes API seuls restent masquées.

Pour revenir au mode strict, définir `MEKA_LOCAL_TEXT_TTS=0` et redémarrer le serveur. Le mode strict exige une autorisation explicite du catalogue et s’applique par défaut hors développement. `MEKA_LOCAL_TEXT_TTS=1` permet d’activer le mode local si `/usr/bin/say` est exécutable.
