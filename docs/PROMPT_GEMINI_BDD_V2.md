# Contre-vérification indépendante · MEKA V2

Éric demande un avis indépendant sur la branche locale `feat/meka-v2-db` de `meka_admin/`, y compris les fichiers non suivis. Lis la [spécification v1.2](../../docs/MEKA-V2-schema-base-de-donnees.md). Établis les résultats à partir du code, des sources et de PostgreSQL avant de les comparer au [rapport](RAPPORT_BDD_V2_IMPORT.md).

## Limites

- Tout travail doit rester local dans `meka_admin/`. Aucune transmission, aucune demande à un service externe, aucun pilote, entraînement ou média. Ne copie ni identifiant, ni empreinte de mot de passe, ni donnée personnelle dans la réponse.
- Les bases `meka_admin_development` et `meka_admin_test` sont des archives. Accès limité aux comptages en lecture seule. Ne jamais les sélectionner comme cibles de Rails. Ne rien supprimer, réinitialiser ou migrer. Ne pas utiliser `db:reset`, `db:drop`, `db:setup` ou `db:schema:load`.
- L’ensemble `audit_documentaire_meka/` est strictement en lecture seule. Toujours utiliser Python avec `-B` et `PYTHONDONTWRITEBYTECODE=1`. Aucun `--seal`, `--write` ou fichier temporaire dans ce répertoire. Seul `meka_admin/tmp/` reçoit les sorties intermédiaires.
- Les tests d’édition et essais négatifs sont réservés à `meka_v2_test` sous transaction annulée. Seul le rejeu idempotent déjà autorisé peut écrire dans `meka_v2_development`. Si le périmètre scellé, les cibles ou la base ont évolué depuis le rapport, s’en tenir aux contrôles de lecture et signaler l’écart. Ne jamais importer le lot Lecture CP2.

## Travail attendu

1. Vérifier `git status --short --branch`, Ruby 3.4.4, les fichiers de configuration, la migration unique et les protections de cible. Comparer les fichiers du moteur et les exemples à la branche de départ `c82416e`. Examiner les tests V1 déplacés et signaler toute couverture encore applicable à la phase 1 qui aurait disparu.
2. Établir l’inventaire réel des tables, colonnes, types, limites, valeurs par défaut, nullabilité, clés, index et contraintes. Comparer la migration, le schéma Ruby et PostgreSQL. Distinguer les deux tables techniques Rails. Vérifier que la FK composite s’appuie sur une clé unique et que les deux colonnes sont ordonnées de la même façon.
3. Rejouer les tests Rails. Vérifier que les essais négatifs passent bien par SQL et contrôlent les causes PostgreSQL, y compris les deux sens du croisement apprentissage/évaluation, la photo sans lignée et l’interdiction d’entraînement hors apprentissage. Contrôler le rejet des deux erreurs de stratégie, des auto-liens, des doublons et du deuxième arbre actif. Vérifier les quatre index GIN.
4. Vérifier chaque manifeste actif et les trois arbres. Pour Lecture, reconstituer les lignes triées `empreinte + deux espaces + chemin + saut de ligne` depuis `members`, comparer au SHA CI donné par Éric, puis contrôler chaque membre avec `archived_tools`. Distinguer le SHA de l’enveloppe JSON de celui du manifeste CI. Vérifier le registre 0.2, la liaison des notions à chaque arbre et les sources des banques.
5. Recompter indépendamment les cours, familles et fiches depuis les `pedagogy.json` des trois périmètres. Comparer les codes et les répartitions par classe, les prérequis et leurs raisons, les relations recommandées et associées, les enrichissements, les représentations, les paliers, les indices, les sondes, la démonstration et les analogues. Vérifier que les 36 nœuds Lecture CP2 du référentiel restent dépourvus de cours et de fiches. Rechercher toute banque, tout fichier et tout reçu 2C CP2 Lecture.
6. Vérifier les 750 alignements canoniques et les révisions de référence, puis la régénération intégrale sans sauvegarde. Contrôler les scripts oraux, les rôles, les identifiants de famille et les garde-fous. Les cours et unités stockent certains verrous en JSON. Vérifier explicitement les valeurs manquantes autant que les valeurs vraies. Distinguer l’activation des arbres du statut éditorial. Aucune validation humaine ne doit être déduite d’un succès technique.
7. Sur test, changer un prénom, une position en Lecture, un contexte CE2 et une graine. Essayer un genre incompatible, une affectation hors domaine, une modification concurrente et une écriture par un relecteur. Vérifier le retour arrière, la mise à jour cohérente du support, des réponses, des sondes, des versions et des données vocales. Pour une question à choix multiples, comparer les messages pour deux sélections partielles de même taille dont une contient un distracteur. Attendre le même message, `a_preciser` et zéro pénalité. Contrôler aussi une réponse complète fausse, une réponse complète juste et le comportement historique par défaut.
8. Vérifier l’accès anonyme, les droits admin et reviewer, l’absence de corrigé public, les deux articles et leurs crédits, la déduplication des candidatures par poste et des inscriptions bêta par adresse. Vérifier que les anciennes données et fonctionnalités hors périmètre n’ont pas été réintroduites.
9. Comparer les compteurs et les empreintes avant et après un second passage. Vérifier l’absence de doublon de reçus, de familles, d’exercices, de relations et de lignes de jointure. Comparer les compteurs V1 aux valeurs initiales.

## Contre-vérification des rendus

- Repartir des deux `index.html` du dossier documentaire et des studios `meaning_studio.cjs` et `story_studio.cjs`. Comparer les fonctions, les styles et les dictionnaires nécessaires avec les cinq modules de `app/javascript/meka_renderers/generated/`. Vérifier séparément les 90 entrées de `vendor/meka_v2/ct_ce2.zip` contre le manifeste CI à CE2. La branche CM1 du fichier de travail et les ajouts de lecture CP2 restent exclus.
- Comparer les entrées publiques de référence aux objets JSON montés par Stimulus. Contrôler le choix de l’outil, le sens de lecture, les cases manquantes et l’ordre des alternatives. Chercher toute fuite de corrigé, de texte de studio ou de paramètres privés dans ces objets. Le HTML de l’administration comporte par ailleurs une zone adulte de relecture clairement identifiée.
- Recompter les 66 grilles et les 33 familles, les 132 tableaux et les 6 tâches numériques sans support fixe. Pour les 294 planches de pensée critique, vérifier les positions, formes, dimensions, couleurs, motifs, bandes de signes et tableaux. Comparer chaque feuille et chaque planche avec sa référence, indépendamment du résultat du test Rails.
- Reconstituer les 54 ensembles de `scenes` dans les 9 unités de lecture à partir de `review.json`. Vérifier les empreintes `scene_set`, les codes `READ-CI-6-RENDERING` et `READ-CI-7-RENDERING`, l’ordre des 248 vignettes et leurs 3 702 tracés. Comparer les 513 stimuli aux étiquettes des 126 fiches concernées. Vérifier que les 14 références sans texte ni notation phonétique restent signalées. Examiner les 97 sélections multiples, les 42 cours de lecture et l’absence de duplication du support sur plusieurs étapes.
- Sur `meka_v2_test`, modifier une quantité, une couleur et une graine de lecture. Contrôler les dessins et les stimuli après sauvegarde, puis après rejeu. Simuler un reçu antérieur et une planche absente. Vérifier que les paramètres déjà édités sont préservés.
- Dans Chrome local, en clair et sombre à 360 et 1 280 px, contrôler [Ibrahim](http://127.0.0.1:3001/admin/catalogue/exercises/3) puis les fiches `7`, `125`, `139`, `67`, `73`, `97`, `205`, `209`, `343`, `367`, `379` et `637`. Tester les deux modes, le zoom, les gestes au clavier, le retour Turbo, deux aperçus ouverts simultanément et l’absence de dépendance réseau externe. Relever les contrastes et tout débordement.

## Commandes de contrôle

Inspecter les scripts avant exécution. Utiliser une session locale sans URL de base imposée.

```sh
set -eu
export PYTHONDONTWRITEBYTECODE=1
git status --short --branch
git diff c82416e -- app/services/meka config/meka
ruby -v
sh script/v1_counts.sh > tmp/gemini-v1-a.txt
sh script/v2_sources.sh
python3 -B script/extract_meka_renderers.py
bin/rails runner script/v2_verify_atlas.rb
node --test test/javascript/catalogue_renderers_test.mjs test/javascript/knowledge_space_test.js test/javascript/konibench-session.test.mjs
bin/rails test test/integration/meka_v2_test.rb test/integration/meka_v2_rendering_test.rb
bin/rails zeitwerk:check
bin/rails test
bin/rails runner script/v2_verify.rb > tmp/gemini-v2-a.txt
bin/rails meka_v2:import
REPLAY=1 bin/rails runner script/v2_verify.rb > tmp/gemini-v2-b.txt
diff -u tmp/gemini-v2-a.txt tmp/gemini-v2-b.txt
sh script/v1_counts.sh > tmp/gemini-v1-b.txt
diff -u tmp/gemini-v1-a.txt tmp/gemini-v1-b.txt
```

Exécuter aussi ces requêtes indépendantes sur les deux bases **V2**. Les requêtes de volume concernent uniquement le développement, les tests Rails étant transactionnels.

```sql
BEGIN READ ONLY;
SELECT current_database(), count(*) AS business_tables
FROM pg_tables WHERE schemaname='public'
AND tablename NOT IN ('schema_migrations','ar_internal_metadata');

SELECT conrelid::regclass, conname, pg_get_constraintdef(oid)
FROM pg_constraint WHERE connamespace='public'::regnamespace
ORDER BY 1,2;

SELECT tablename,indexdef FROM pg_indexes WHERE schemaname='public' ORDER BY 1,2;

SELECT u.subject,g.code,count(DISTINCT u.id) AS units,count(DISTINCT l.id) AS lessons,
       count(DISTINCT f.id) AS families,count(DISTINCT e.id) AS exercises
FROM curriculum_units u JOIN grade_levels g ON g.id=u.grade_level_id
LEFT JOIN lessons l ON l.curriculum_unit_id=u.id
LEFT JOIN error_families f ON f.curriculum_unit_id=u.id
LEFT JOIN exercises e ON e.curriculum_unit_id=u.id
GROUP BY u.subject,g.code,g.position ORDER BY u.subject,g.position;

SELECT code FROM exercises
WHERE training_allowed OR publication_allowed OR status <> 'draft'
   OR review_levels->>'pedagogy_and_language' IS DISTINCT FROM 'pending'
   OR provenance->'media_available' IS DISTINCT FROM 'false'::jsonb
   OR payload::text LIKE '%{{%' OR template_payload IS NULL
   OR template_defaults = '{}'::jsonb OR speech_specs = '[]'::jsonb;
SELECT bundle_name FROM import_batches GROUP BY bundle_name HAVING count(*) <> 1;
SELECT e.code FROM exercises e JOIN lineage_groups g ON e.lineage_group_id=g.id WHERE g.role<>e.role;

SELECT e.vision_sheet->>'rendering_bank' AS atlas,
       count(DISTINCT e.id) AS exercises, count(*) AS groups_count,
       sum(jsonb_array_length(t.tiles)) AS tiles
FROM exercises e
CROSS JOIN LATERAL jsonb_each(e.vision_sheet->'scenes') AS t(field, tiles)
WHERE e.template_engine='read_material'
GROUP BY 1 ORDER BY 1;

SELECT count(DISTINCT e.id) AS spoken_exercises, count(*) AS stimuli,
       count(s.spec#>>'{stimulus_spec,studio_text}') AS studio_texts,
       count(s.spec#>>'{stimulus_spec,ipa}') AS ipa,
       count(*) FILTER (WHERE s.spec->'media_available' IS DISTINCT FROM 'false'::jsonb
                        OR s.spec->'transcript_visible' IS DISTINCT FROM 'false'::jsonb) AS bad_flags
FROM exercises e
CROSS JOIN LATERAL jsonb_array_elements(e.speech_specs) AS s(spec)
WHERE e.template_engine='read_material' AND s.spec ? 'stimulus_id';
ROLLBACK;
```

## Restitution

Conclure par **conforme**, **conforme avec réserves** ou **à corriger**. Pour chaque écart, indiquer gravité, preuve reproductible, fichier et ligne ou requête, résultat attendu et résultat observé. Séparer les écarts de conception, les anomalies d’import et les limites d’essai. Ne rien corriger et ne rien valider à la place d’Éric. Ne modifier aucun verrou.
