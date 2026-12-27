# MEKA V2 · Construction PostgreSQL et premier import

**Résultat local** — 3 arbres actifs, 549 unités, 125 cours en brouillon, 400 familles d’erreurs et 750 exercices. Les 750 contenus résolus ont été reproduits à l’identique. Le second passage a conservé tous les compteurs et toutes les empreintes agrégées des lignes. Aucune autorisation de diffusion ou d’entraînement.

Travail dans `meka_admin/`, branche `feat/meka-v2-db`, créée depuis `main` propre à `c82416e`. La branche principale avait déjà un commit local d’avance. Aucun commit ni envoi distant effectué pour ce chantier. Référence de conception [v1.2](../../docs/MEKA-V2-schema-base-de-donnees.md). Ruby 3.4.4, Rails 8.0.5.2, PostgreSQL local et Python 3.12.2 avec `jsonschema`.

## Périmètre et décisions

- Les deux bases créées sont `meka_v2_development` et `meka_v2_test`. La [configuration](../config/database.yml) refuse les URL de connexion susceptibles de remplacer les cibles locales. La migration et l’import vérifient le nom de la base. Aucune configuration de déploiement en production.
- L’unique compte administrateur actif de V1 a été repris par connexion PostgreSQL indépendante, en lecture seule, avec son empreinte de mot de passe. Aucune coordonnée ni empreinte de mot de passe n’est reproduite ici. Ce compte était marqué comme compte de démonstration dans V1. Cette colonne n’existe plus en V2. Les sessions V2 utilisent une clé distincte.
- Les deux articles `konibench` et `meka-primary-1` proviennent de leurs fichiers Ruby et Markdown. La comparaison des deux corps au caractère près a réussi. Les deux postes proviennent des définitions locales V1. Aucune ancienne candidature, inscription, conversation ou donnée élève n’a été copiée.
- Les six niveaux ont 18 libellés chacun. Les 16 pays suivent le référentiel local `TeachingCatalog`, complété par FR et QC. Le Burkina Faso utilise CP1 conformément aux pièces pédagogiques et à ce référentiel, alors que l’exemple de la spécification mentionne CI. Les âges indicatifs couvrent 6–7 à 11–12 ans.
- La consigne de gouvernance prime sur le sens de `curriculum_units.status` dans la section 3.3. Cette colonne vaut `draft`. Le classement d’origine est conservé sous `metadata.curriculum_status`. Les verrous sans colonne dédiée résident dans `metadata` pour les unités, `autonomy_contract` pour les cours et `provenance.media_available` pour les exercices. Les scripts portent aussi `media_available: false`. Les trois arbres seuls sont actifs.
- Les codes des unités et des prérequis suivent M-, R- et CT-. Les identifiants des fiches et des modèles restent ceux des témoins pour conserver leurs correspondances, y compris les références CT qui commencent par la classe. Le compilateur [MekaV2](../app/services/meka_v2/document.rb) valide via le moteur d’origine puis rétablit l’alignement canonique et recalcule le digest du contrat. La révision du témoin reste dans `provenance.revision`. Les fichiers `app/services/meka/` et `config/meka/` n’ont pas changé.
- Les tâches, migrations, ancien schéma, seeds et 34 fichiers de tests spécifiques aux fonctionnalités V1 retirées sont conservés sous [legacy/v1](../legacy/v1). Les routes élèves, missions, invitations, entraînement et synchronisation V1 restent hors de la phase 1. Les tests compatibles du moteur, du site et des services CI restent dans la suite active. Les anciennes suites dépendantes des tables supprimées du périmètre V2 n’ont pas été exécutées sur l’archive.

## Schéma et volumes

La [migration](../db/migrate/20261221000000_create_meka_v2.rb) produit [20 tables métier](../db/schema.rb). PostgreSQL contient aussi deux tables techniques Rails, `schema_migrations` et `ar_internal_metadata`, soit 22 tables physiques dans `public`. Le test compare les noms des 20 tables métier avec le schéma Ruby.

| Table | Premier import consolidé | Rejeu |
|---|---:|---:|
| `beta_signups` | 0 | 0 |
| `contact_messages` | 0 | 0 |
| `curriculum_trees` | 3 | 3 |
| `curriculum_units` | 549 | 549 |
| `error_families` | 400 | 400 |
| `exercises` | 750 | 750 |
| `grade_levels` | 6 | 6 |
| `import_batches` | 125 | 125 |
| `job_applications` | 0 | 0 |
| `job_positions` | 2 | 2 |
| `lessons` | 125 | 125 |
| `lexical_entries` | 61 | 61 |
| `lineage_groups` | 125 | 125 |
| `publication_authors` | 1 | 1 |
| `publication_authors_publications` | 2 | 2 |
| `publication_categories` | 2 | 2 |
| `publications` | 2 | 2 |
| `unit_relations` | 1908 | 1908 |
| `users` | 1 | 1 |
| `variable_banks` | 30 | 30 |

Les 1 908 relations se répartissent entre 718 prérequis, 958 recommandations et 232 liens associés. Les 56 enrichissements facultatifs se répartissent entre 21 en maths, 10 en lecture et 25 en pensée critique.

| Matière | Classe | Unités dans l’arbre | Cours | Familles | Exercices | Sondes | Spécifications vocales des exercices |
|---|---|---:|---:|---:|---:|---:|---:|
| CT | CI | 10 | 10 | 20 | 60 | 594 | 2660 |
| CT | CP2 | 11 | 11 | 27 | 66 | 768 | 2522 |
| CT | CE1 | 14 | 14 | 34 | 84 | 900 | 3384 |
| CT | CE2 | 14 | 14 | 31 | 84 | 762 | 3204 |
| CT | CM1 | 15 | 0 | 0 | 0 | 0 | 0 |
| CT | CM2 | 17 | 0 | 0 | 0 | 0 | 0 |
| MATH | CI | 34 | 34 | 103 | 204 | 1116 | 612 |
| MATH | CP2 | 36 | 0 | 0 | 0 | 0 | 0 |
| MATH | CE1 | 38 | 0 | 0 | 0 | 0 | 0 |
| MATH | CE2 | 48 | 0 | 0 | 0 | 0 | 0 |
| MATH | CM1 | 55 | 0 | 0 | 0 | 0 | 0 |
| MATH | CM2 | 61 | 0 | 0 | 0 | 0 | 0 |
| READ | CI | 42 | 42 | 185 | 252 | 1660 | 853 |
| READ | CP2 | 36 | 0 | 0 | 0 | 0 | 0 |
| READ | CE1 | 29 | 0 | 0 | 0 | 0 | 0 |
| READ | CE2 | 28 | 0 | 0 | 0 | 0 | 0 |
| READ | CM1 | 30 | 0 | 0 | 0 | 0 | 0 |
| READ | CM2 | 31 | 0 | 0 | 0 | 0 | 0 |
| **Ensemble** | **6 classes** | **549** | **125** | **400** | **750** | **5 800** | **13 235** |

**Lecture CP2** — les 36 unités du référentiel sont présentes. Aucun cours, exercice ou lot 2C de cette classe et aucune banque CP2 Lecture n’ont été intégrés. Les six unités D01 à D06 restent exclues. La lecture du témoin historique sous `shared/cp2_1/` sert uniquement au contrôle.

**Analogues** — 102 paires Maths et 147 paires CT, avec exactement deux fiches chacune. En Lecture, 252 références ont chacune une graine analogue distincte pour le même modèle. Le `pair_code` y identifie la référence et `template_defaults.analogue_seed` la variante. Aucun faux jumelage entre deux familles. Les 20 800 entrées de `lessons.speech_scripts` et les 13 235 entrées de `exercises.speech_specs` sont des spécifications textuelles, potentiellement partagées. Aucun fichier audio produit. Les nombres lus en lettres en maths sont reliés par les empreintes des textes avant oralisation. Ce rapprochement a été corrigé sur V2 avant les relevés comparatifs et vérifié sur un import neuf de test.

## Import, banques et édition

L’[importeur](../app/services/meka_v2/importer.rb) prend un verrou transactionnel PostgreSQL partagé avec l’éditeur, puis charge le site, les classes, les arbres, les banques et les lots. Un reçu par unité associe matière, lot, code, empreintes du registre, des données et du manifeste. Les clés uniques et le contrôle des reçus protègent les relectures. Un reçu incomplet bloque le rejeu. Les modifications éditoriales déjà enregistrées sont conservées.

Les 61 entrées lexicales regroupent 50 entrées Maths et 17 CT avec six recouvrements. Le genre source `u` d’Adama devient `n` en base et est reconverti pour les moteurs historiques. Les 30 banques comprennent 6 Maths, 21 Lecture et 3 CT. Les cinq jeux d’unités Maths sont tirés des dimensions d’`arithmetic.py` sous le nom local `meka.unit-preset/1`. Aucun des 204 modèles Maths CI n’utilise encore de variable typée `unit` ou `unit_pair`.

L’interface locale est accessible par `/login` puis `/admin` après démarrage de Rails. Le compte repris conserve son mot de passe. Les relecteurs peuvent inspecter le catalogue. Seuls les administrateurs peuvent modifier les valeurs, lire les candidatures ou consulter les messages. Les fiches présentent les versions, le modèle, le contenu résolu et le corrigé privé. Aucun point d’accès élève n’est ouvert.

1. Dans **Exercices**, ouvrir une référence et développer **Modifier les variables par défaut**. Changer un champ de `reference_inputs` ou soumettre uniquement `{"reference_seed":1}`. Une graine doit appartenir au domaine fini.
2. Dans **Lexique**, ajouter ou modifier un mot Maths ou CT. L’édition régénère les fiches rattachées, met à jour les banques et annule l’ensemble en cas d’échec.
3. Dans **Banques de variables**, modifier les paramètres par référence. Il est possible de limiter le JSON aux références à changer. Pour CT CE1 et CE2, les six contextes scellés de chaque famille peuvent aussi être réordonnés. Le septième contexte est réservé au cours. L’éditeur conserve les textes et les viviers phonologiques fermés. Les valeurs de banque sont appliquées aux fiches lors de la sauvegarde. Une surcharge ultérieure par fiche est possible.
4. L’[adaptateur Python](../script/meka_v2_resolve.py) charge les outils 2C locaux en lecture seule avec `-B`. Il rétablit l’ordre de déclaration des paramètres après le passage par JSONB. Le [résolveur](../app/services/meka_v2/resolver.rb) recompile et rejoue les sondes. Une édition validée modifiant la fiche incrémente sa version. Le digest couvre le contenu résolu. Un changement de paramètres sans effet visible peut conserver le même digest.

Les contrôles portent sur les 750 références et les modifications exercées en test. Le chantier ne refait pas l’audit exhaustif de tous les domaines de graines de 2C. Le moteur dépend du dépôt documentaire frère et de ses outils Python. Les futures classes exigent l’ajout de leurs témoins et domaines autorisés. Un filtre seul ne déverrouille aucune source.

## Supports visuels et contenus parlés · 21 décembre 2026 (UTC)

La [fiche d’Ibrahim](http://127.0.0.1:3001/admin/catalogue/exercises/3) ouvre la feuille avec le rond de départ, les deux carrés qui arrivent, la flèche et les deux boîtes. **Manipuler** permet de déplacer les jetons. **Feuille** conserve la planche en cours. Dans une colonne étroite, **Agrandir** permet de lire la feuille en la faisant défiler. Les gestes restent locaux et se réinitialisent au changement de page.

| Périmètre | Rendu contrôlé |
|---|---|
| 204 exercices de maths CI | 66 grilles couvrant 33 familles, 132 tableaux avec feuille et planche, 6 exercices numériques sans support fixe. La planche s’ouvre d’abord pour les mesures, la géométrie et les problèmes. Le tableau de coordonnées reste replié. [Vues d’un solide](http://127.0.0.1:3001/admin/catalogue/exercises/67), [quadrillage](http://127.0.0.1:3001/admin/catalogue/exercises/73) et [balance](http://127.0.0.1:3001/admin/catalogue/exercises/97). |
| 294 exercices de pensée critique | Les 49 familles utilisent la présentation du catalogue. 216 planches contiennent du SVG et les 78 autres reposent sur le texte et la mise en page d’origine. Tableau conservé et scripts repliés. [Jetons 2 × 2](http://127.0.0.1:3001/admin/catalogue/exercises/637) et [bandes de signes](http://127.0.0.1:3001/admin/catalogue/exercises/679). |
| 252 exercices de lecture CI | 126 fiches dans 21 unités présentent 513 stimuli dans l’ordre. Il y a 177 textes de studio, 322 notations phonétiques et 14 références sans texte ni API. Ces 14 références sont signalées comme telles. [Histoire et quatre choix](http://127.0.0.1:3001/admin/catalogue/exercises/205), [deux sons](http://127.0.0.1:3001/admin/catalogue/exercises/367) et [rimes](http://127.0.0.1:3001/admin/catalogue/exercises/379). |
| 54 fiches illustrées de lecture | 30 utilisent `READ-CI-6-RENDERING` (37 groupes et 142 vignettes) et 24 utilisent `READ-CI-7-RENDERING` (28 groupes et 106 vignettes). Les 65 groupes comptent 248 vignettes. [Bol, mangue, tomate et sac](http://127.0.0.1:3001/admin/catalogue/exercises/343). |
| Libellés et supports | 72 identifiants d’alternatives traduits pour les 42 cours de lecture. Pour les 97 sélections multiples, le champ est prioritaire, puis le paramètre d’étape, présent sur [43 fiches de lecture](http://127.0.0.1:3001/admin/catalogue/exercises/209). Pour 54 champs CT sans paramètre, l’admin extrait uniquement le nombre de réponses du contrôle. L’énoncé et l’aperçu d’unité partagent le même support en dehors de la boucle des étapes. |

### Modules utilisables côté élève

L’[extracteur](../script/extract_meka_renderers.py) copie les fonctions de dessin et de manipulation des deux `index.html`, leurs styles ainsi que `draw` et `paint` des studios de lecture. Les fichiers [générés](../app/javascript/meka_renderers/generated/) portent les empreintes sources et les numéros de lignes. Les blocs de pensée critique correspondent également au fichier de travail actuel. L’index CI à CE2 scellé détermine le périmètre. La nouvelle branche CM1 est exclue. Le [transport SVG](../app/javascript/meka_renderers/reading_svg.js) conserve l’ordre, les dimensions, les couleurs et les coordonnées des quatre primitives de lecture.

La [projection publique](../app/services/meka_v2/visual_material.rb) lit le JSON résolu dans PostgreSQL, le contrat d’autonomie du cours et les limites de la feuille. La [vue de support](../app/views/admin/catalogue/_support.html.erb) se limite au montage et aux tableaux. Le [contrôleur Stimulus](../app/javascript/controllers/exercise_material_controller.js) charge les modules locaux via Importmap. Chaque planche possède ses propres événements, identifiants SVG et styles dans un Shadow DOM. Le fond de papier reste clair dans les deux thèmes pour conserver les pigments pédagogiques.

L’[adaptateur JavaScript](../app/javascript/meka_renderers/material.js) fonctionne aussi sans le contrôleur. Appeler `renderMaterial(data, { canvas, signal })` pour une planche ou `renderMaterial(data, { tiles, atlas, signal })` pour un groupe de lecture. `canvas` est un élément DOM, `tiles` suit l’ordre des cases et `atlas` contient uniquement `drawing` et `atlas` de la banque indiquée. Le signal d’annulation libère la planche lors du démontage. Aucun corrigé, aucun modèle privé et aucune transcription de studio ne sont fournis au module. Le texte adulte est rendu séparément dans l’administration. `media_available` et `transcript_visible` restent à `false`. Aucun fichier audio n’a été produit.

### Scènes et édition des variables

Les unités concernées sont `R-CI-C01` à `C03`, `R-CI-L01` à `L04`, `R-CI-T03` et `R-CI-T05`. Pour chaque référence, [ReadingScenes](../app/services/meka_v2/reading_scenes.rb) contrôle l’empreinte de `review.json` → `references[].scenes` avec le `scene_set` du contenu résolu, les champs, les tailles et les liaisons vocales. `vision_sheet` conserve ces scènes et le code de la banque. Les autres fiches de lecture gardent une planche vide.

Lors du premier complément, seules les colonnes `vision_sheet` et `updated_at` des 54 exercices concernés ont changé. Les autres attributs des 750 exercices ont été comparés avant et après. Aucun changement de schéma, de révision ni de reçu. Un reçu antérieur permet de compléter une planche manquante. Pour une référence éditée, le résolveur réutilise les paramètres sauvegardés, contrôle les scènes et conserve la nouvelle correspondance entre dessins et stimuli. Sur la base de test, le changement de graine vers l’analogue a modifié 34 planches et conservé la disposition de 20 autres. Les tests couvrent aussi la couleur des jetons CT, le nombre de jetons de maths et le rejet d’une liaison vocale incohérente.

### Vérification de cette passe

| Contrôle | Résultat |
|---|---|
| [Tests de rendu](../test/integration/meka_v2_rendering_test.rb) | 10 tests, 3 487 assertions. Le test exécute les modules avec Node.js 22.14.0 et compare le HTML et le SVG produits depuis les données Rails à ceux produits depuis les entrées des catalogues pour les 498 exercices de maths et de pensée critique. |
| [Atlas](../script/v2_verify_atlas.rb) | Les 3 702 tracés relus dans les 248 SVG correspondent exactement aux sorties des deux studios. Les [tests des modules](../test/javascript/catalogue_renderers_test.mjs) rejouent l’extraction sans écriture, vérifient la stabilité des vues de maths et contrôlent le transport des primitives. |
| Rails et graphe | 24 tests V2, 4 047 assertions. Suite complète de **160 tests, 57 064 assertions, sans échec, erreur ni omission**. Zeitwerk et les huit tests JavaScript passent, dont trois pour les rendus, deux pour le graphe et trois pour KoniBench. Aucun écart dans `app/services/meka/` ni `config/meka/`. |
| Parcours HTTP sur test | Les 2 043 fiches répondent en HTTP 200. Vérification des formulaires, contenus, paramètres, scripts et aperçus dans une transaction annulée. |
| Chrome local | 13 références contrôlées en clair et sombre à 360 et 1 280 px, soit 52 configurations. Aucun débordement de page. Rapport de contraste minimal mesuré de 5,67 pour 1 sur 1 312 relevés de texte. Contrôle complémentaire à 360 px sur les 51 outils de maths, les 49 familles CT et les 54 fiches de lecture illustrées. La largeur mobile est simulée dans Chrome. Cette mesure ne constitue pas un audit exhaustif d’accessibilité sur appareil physique. |
| Gestes et navigation | Ajout et remise à zéro, groupement de dix, liaison rond–carré, trajet et annulation d’un pas, pesée et agrandissement. Les touches Tabulation, Entrée et Espace permettent de marquer les traits de géométrie. Les gestes sur deux planches ouvertes dans une même unité restent indépendants. Les six aperçus se rechargent après un retour Turbo. |
| Double import | Différence vide. Les 750 références régénérées, les 54 planches et les 5 800 sondes, dont 97 résultats partiels, sont cohérents. Les 72 compteurs V1 sont inchangés après deux lectures sous transaction en lecture seule. |

Après intégration, le passage de la vue 2D à la vue 3D, la rotation et le retour à l’angle initial conservent les 549 points et les 2 147 liens, dont 239 passerelles.

Le SHA-256 des deux relevés V2 est `8cef29e6e26f9525cd8a5f15a8cbef531cd00a9b13ec3e2cad06b635920e0ad3`. Celui des compteurs V1 est `734d03c17329f75025ed9244265bed79c5a92680c0e994a18c86362bd48bcac9`. Les sections qui suivent conservent les chiffres des passes antérieures. La [contre-vérification indépendante](PROMPT_GEMINI_BDD_V2.md) et la validation pédagogique restent à faire.

## Interface du catalogue et graphe 2D / 3D · 21 décembre 2026 (UTC)

La [vue d’ensemble](http://127.0.0.1:3001/admin) ouvre la matrice des 18 parcours sur les 3 arbres actifs. Les lignes suivent `grade_levels.position`, du CI au CM2. Les colonnes présentent les mathématiques, la lecture et la pensée critique. Six parcours ont des cours en brouillon. Les douze autres portent le badge **Arbre seul**, dont [Lecture CP2](http://127.0.0.1:3001/admin/classes/CP2?subject=READ) avec 0 cours sur 36 unités.

### Parcourir et relire

- Le [parcours du CI](http://127.0.0.1:3001/admin/classes/CI) propose les trois matières et la vue **Toutes**. Le tri suit la classe, la matière, le domaine et le code. Les listes affichent 20 résultats par page. Les filtres `subject`, `tab`, `q` et `source` restent dans l’URL. La barre latérale garde les référentiels, le journal des imports et le site. Les routes `/admin/catalogue` et `/admin/catalogue/:kind/:id` restent accessibles.
- Les sept onglets réunissent les unités, les cours, les exercices, les familles d’erreurs, les passages vocaux, les variables et le lexique, puis l’état de la phase 2/3. Cette phase reste fermée, avec 0 dialogue simulé et 0 donnée synthétique générée en V2.
- Pour chaque parcours, le compteur des banques retient les codes actifs distincts cités par `template_defaults.variable_bank_codes`. Une même banque peut être utilisée dans plusieurs classes. Le total général de 30 banques ne se déduit donc pas par addition des cellules. Les mots proposés sont les entrées françaises actives des matières reliées au lexique modifiable.
- Toutes classes confondues, l’onglet [Discours & Voix](http://127.0.0.1:3001/admin/classes/CI?tab=scripts) donne accès à 20 800 passages de cours et 13 235 d’exercices. Les sources se filtrent avec `source=lessons` ou `source=exercises`. En Lecture, les 513 stimuli sans champ `text` comprennent 177 textes studio, 322 transcriptions phonétiques et 14 références sonores seules. Leur affichage est réservé à l’administration. Aucun son n’est généré.
- Chaque fiche unité rassemble objectif, portée, relations, cours, exercices, erreurs et scripts. Les [exercices de maths CI](http://127.0.0.1:3001/admin/classes/CI?subject=MATH&tab=exercises) donnent accès aux paramètres par le lien **Variables**. Les fiches présentent le support, l’énoncé résolu, les champs, les choix et le corrigé privé. Les données JSON restent repliées sous le formulaire. Le rôle `reviewer` peut consulter les fiches et la carte. Les modifications sont réservées aux administrateurs.

### Deux vues du même graphe

La [vue 2D](http://127.0.0.1:3001/admin/graphe?vue=2d) organise les notions par classe et par matière. La [vue 3D](http://127.0.0.1:3001/admin/graphe?vue=3d) calcule des coordonnées XYZ et les projette en perspective dans le même SVG local. Les prérequis rapprochent les unités d’une même matière. Dans l’orientation de départ, le CI est au premier plan et le CM2 à l’arrière. Les distances à l’écran ne constituent pas une règle pédagogique.

La première visite ouvre la 2D. La préférence est conservée localement sous `meka.admin.graph.view`. Le paramètre `vue` permet d’ouvrir directement l’une des deux vues. On peut faire pivoter le graphe à la souris ou au doigt, utiliser les commandes de rotation par pas de 15°, déplacer la carte, zoomer, recentrer ou agrandir la carte sur toute la fenêtre. Les flèches parcourent les unités, Entrée ouvre la sélection, Maj avec les flèches tourne la caméra en 3D et Échap permet de sortir de la vue agrandie. [Exemple avec M-CI-C01](http://127.0.0.1:3001/admin/graphe?vue=3d&unite=M-CI-C01).

| Éléments affichés | Origine et contrôle |
|---|---|
| 549 nœuds | 272 MATH, 196 READ, 81 CT. Les 125 unités avec cours sont pleines, les 424 autres sont creuses. Un losange signale les 56 enrichissements. |
| 1 908 relations internes | `unit_relations` fournit 718 prérequis, 958 recommandations et 232 liens associés. Les flèches vont du prérequis vers la notion dépendante. La raison est celle de la relation en base. |
| 72 passerelles Lecture → Maths | `curriculum_units.planned_bridges` avec `target_unit_id` identifiant une unité de maths active. |
| 167 passerelles Maths ↔ Pensée critique | Les paires `math_id` et `unit_id` de `curriculum_trees.metadata.math_bridge_review` sont distinctes. Il y a 120 correspondances `partial` et 47 `shared_operation`. |
| 437 intentions sans cible | Elles restent textuelles dans les fiches et le panneau. Aucune arête n’est extrapolée, notamment entre Pensée critique et Lecture. |

Les 239 passerelles sont non bloquantes. Le panneau indique les prérequis, les suites, l’intention et l’usage des passerelles, la couverture et les compteurs. Les filtres de classe, de matière, de couverture et de type de lien fonctionnent avec la recherche par code ou titre. La sélection et les filtres restent actifs lors de la bascule 2D / 3D.

### Périmètre des sources pendant les travaux parallèles

Lecture reste limitée aux 745 membres de `shared/cp2_1/frozen_ci_7.json`. L’adaptateur charge en priorité les cinq modules archivés de `tools/prior_ci` indiqués par ce témoin. La préparation du CM1 en pensée critique a modifié des registres puis plusieurs outils partagés. La [sélection des sources](../app/services/meka_v2/sources.rb) contrôle les **723 membres CI à CE2** à partir de `compatibility/ce2/SHA256SUMS`, dont l’empreinte reste `0397cbb65cb1a317320a0c1495005c7c5c48bae79448ad39125e0edb49d19354`. Elle vérifie les quatre registres archivés, les 490 JSON des 49 unités, les 139 autres pièces partagées et les 90 fichiers de l’[archive locale CE2](../vendor/meka_v2/ct_ce2.zip).

Les 87 outils, le README et les deux fichiers HTML archivés sont vérifiés individuellement après décompression. Le module `tools/local.py` reconstitué en retirant les ajouts CM1 a exactement l’empreinte CE2 attendue, `714731e04a59ff1cf93884da170d0abec669a6c2c6845c9ad1c5e54e85a90105`. Le [chargeur](../script/ct_ce2_snapshot.py) contrôle aussi le SHA-256 de l’archive `09391309d027348767b9a1b5ccacb4e32efcab38842268a1f6986f6bad0c3d79` avant de charger les outils en mémoire. Le dossier documentaire et les bases V1 restent en lecture seule.

### Vérifications de l’interface

Le thème clair par défaut est appliqué avant les feuilles de style. Le bouton **Clair / Sombre** conserve le choix dans `meka.admin.theme`. Le navigateur local a servi au contrôle de `/`, `/admin`, `/admin/classes/CI`, `/admin/graphe` et des fiches unité et exercice à 1 280 et 493 px, sous les deux préférences. L’accueil public garde sa propre palette. Son titre est blanc et opaque dès le chargement. Le champ « Rechercher dans la liste » est lisible en entier. Les blocs JSON ouverts et les zones de saisie mesurés affichent un contraste de 14,29:1 en clair et 15,89:1 en sombre.

À 375 px, les sept onglets, l’accueil admin, le graphe et les deux types de fiches ne débordent pas horizontalement. Les commandes 3D ont aussi été vérifiées à 320 px. L’essai de rotation a atteint 79° et 48° d’inclinaison, puis le déplacement a décalé la vue de 29 et 23 px. Le filtre CI avec Maths, Pensée critique, prérequis et passerelles conserve 44 unités, 32 prérequis et 11 passerelles. Le trajet du graphe à la fiche de `M-CI-N01` puis le retour ont conservé l’unité. Aucune erreur JavaScript relevée dans les onglets de test.

Les 28 configurations finales couvrent sept vues (accueil public, vue d’ensemble, CI, graphe 2D, graphe 3D, fiche unité et fiche exercice), deux thèmes et deux largeurs de 1 280 et 493 px. Aucun débordement horizontal relevé. Après rotation, les 2 147 tracés, dont 718 fléchés, démarrent aux coordonnées d’un nœud et les 549 unités restent présentes. L’agrandissement, la sortie par Échap et la rotation au clavier ont été vérifiés. Le retour depuis la fiche de `M-CI-C01` conserve la 3D. Les essais mobiles ont utilisé un navigateur redimensionné. Le pincement à deux doigts sur écran physique n’a pas été testé.

Le [test de géométrie hors ligne](../test/javascript/knowledge_space_test.js) couvre 1 120 combinaisons de filtres et de tailles pour les bandes 2D. Il vérifie aussi la reproductibilité des positions 3D, l’ordre des classes en profondeur, le cadrage initial et la projection après rotation. Les contrôles de données ont rapproché les 126 combinaisons classe, matière et onglet de la matrice, puis les 36 décomptes par source des 34 035 passages vocaux.

Un parcours HTTP complémentaire dans une transaction annulée sur `meka_v2_test` a vérifié **2 043 réponses 200**. Il couvre les 750 exercices, 125 cours, 549 unités, 61 mots, 30 banques, 3 arbres, 400 familles d’erreurs et 125 reçus d’import. Les contrôles ont comparé les supports, consignes, champs, corrigés et paramètres des exercices, les listes de scripts des cours ainsi que les décomptes de chaque unité avec la base. Les compteurs vérifiés ont retrouvé leur valeur initiale après l’annulation.

### Validation de la refonte avant ajout des scènes

| Contrôle | Résultat final |
|---|---|
| `git diff c82416e -- app/services/meka config/meka` | Diff vide. Le schéma et la migration conservent leurs empreintes de début de passe. |
| `bin/rails zeitwerk:check` | Chargement complet réussi. |
| `bin/rails test test/integration/meka_v2_test.rb` | 14 tests, 552 assertions, 0 échec, 0 erreur, 0 omission. |
| `bin/rails test` | **150 tests, 53 569 assertions, 0 échec, 0 erreur, 0 omission.** |
| `node --test test/javascript/knowledge_space_test.js` | Les deux tests de géométrie 2D et 3D passent sans dépendance externe. |
| Double import et `REPLAY=1` | 204 exercices de maths, 252 de Lecture, 294 de Pensée critique reproduits à l’identique. Les 5 800 sondes passent, dont 97 réponses partielles. Les 125 reçus sont uniques et terminés. |
| `diff -u tmp/v2-a.txt tmp/v2-b.txt` | Vide. Les deux relevés sont également identiques à celui d’avant la refonte, horodatages inclus. |
| `diff -u tmp/v1-a.txt tmp/v1-b.txt` | Vide. Les 72 compteurs V1 ont été lus en lecture seule. |

Les tests confirment les passages vocaux après modification des trois moteurs, le refus d’un `stamp` périmé et l’annulation du changement de genre incompatible pour `cauri`. La requête SQL de contrôle donne 0 unité bloquante sur 549, y compris `M-CI-G05`, `M-CI-G06` et `M-CI-G07`. Aucune anomalie de brouillon, de publication, d’entraînement ni de disponibilité des médias. Lecture CP2 et Pensée critique CM1 conservent uniquement leurs unités d’arbre. La commande de rejeu détaillée figure [plus bas](#rejeu-local).

## Correctifs précédant la refonte · 21 décembre 2026 (UTC)

Les [tests de non-régression](../test/integration/meka_v2_test.rb) ont reproduit les pertes de métadonnées en Lecture et en CT et les trois blocages en Maths avant les corrections. Après correction, la suite complète sur `meka_v2_test` donne **144 tests, 53 284 assertions, 0 échec, 0 erreur, 0 omission**. Le contrôle Zeitwerk réussit. La comparaison avec `c82416e` reste vide pour `app/services/meka/` et `config/meka/`.

### Passages vocaux après édition

- **CT** — Sur `CE2-CT-ACCOUNTSA`, la graine 1 conserve 29 passages au lieu des 5 produits avant correction. Les constructeurs 2C `task_text` et `speech_ledger` régénèrent les 22 passages de la phase `try` et les 7 de la démonstration. Chaque passage porte `id`, `kind`, `phase`, `text` et les deux verrous. Les cinq choix et la démonstration suivent les nouvelles données. Les 15 aides communes de ce cours restent dans `lessons.speech_scripts`, conformément au registre 2C.
- **Lecture CI** — Le constructeur `autonomy` relie la consigne et les instructions de chaque champ aux scripts enregistrés pour la variante. Les stimuli gardent leur identifiant, leur spécification et leurs restrictions propres. Sur `R-CI-D01-E01`, la position 2 conserve les dix clés de la consigne. Sur `R-CI-D03-E02`, la graine 27 remplace le texte et son identifiant ensemble. Les consignes doubles de `R-CI-D04-E06` et `R-CI-C01-E06` portent aussi `field_id`. Le déclenchement reste explicite et les autorisations d’approbation, de microphone, de publication et d’entraînement restent fermées.
- **Maths** — Les trois passages de `M-CI-C01-TAS1` conservent leurs six clés. Une reconstruction forcée en mémoire des 204 fiches retrouve les 612 identifiants, textes, empreintes sources et verrous. Comme auparavant, les rôles après édition décrivent les trois usages de la fiche (`scene`, `instruction`, `statement`). Le registre importé peut agréger d’autres usages du cours.

L’import et la résolution appliquent ensemble `media_available: false` et `transcript_visible: false` à chaque spécification d’exercice. Une comparaison complémentaire en lecture seule a forcé la reconstruction des passages, y compris quand le contenu résolu était identique. Les **294 références CT et 252 références Lecture** concordent avec les registres 2C après rattachement des champs et des stimuli. Pour **546 variantes distinctes** (une par référence), les passages concordent aussi avec les témoins, y compris les 24 modèles Lecture testés avec changement de consigne. Ces essais en mémoire n’ont pas réécrit les références de développement.

### Accès, annulations et accueil

La politique d’accès direct s’applique à la création et au rejeu de chaque unité. Seul le numéro de lot provient des vagues Maths. Le test simule les trois anciens blocages, vérifie leur correction et compare les horodatages au passage suivant. Les tests d’édition vérifient aussi qu’un formulaire périmé préserve la version enregistrée et que le passage de `cauri` du masculin au féminin, incompatible avec `M-CI-N02-TAS`, annule les changements du mot, de la banque et des six exercices de l’unité.

Sur [l’accueil local](http://127.0.0.1:3001/), le titre blanc héritait d’un fondu démarrant à une opacité de 0. La [règle CSS](../public/lab/landing.css) fixe le titre de l’accueil en blanc sans fondu. Le navigateur a confirmé `rgb(255, 255, 255)`, opacité 1 et aucune animation dès le chargement à **493 × 800** et **1 280 × 800**. Les largeurs 375 et 850 px ont aussi été contrôlées. Le texte et le fichier `test/integration/public_lab_test.rb` sont inchangés.

### Synchronisation et rejeu sur `meka_v2_development`

Le premier `bin/rails meka_v2:import` a corrigé `M-CI-G05`, `M-CI-G06` et `M-CI-G07`. Les empreintes des 20 tables avant et après la passe concordent en excluant uniquement `blocks_access` et `updated_at` sur ces trois lignes. Au second passage, la comparaison complète des lignes, **horodatages inclus**, donne un diff vide.

| Contrôle après le second import | Résultat |
|---|---|
| Rejeu en mémoire avec `REPLAY=1` | 750/750 identiques, dont 204 Maths, 252 Lecture et 294 CT |
| Notation V2 | 5 800/5 800 sondes conformes, dont 97 réponses partielles |
| SQL en lecture seule | `blocks_access = true` sur 0/549 unités, `bad_units = 0`, `bad_lessons = 0`, `bad_exercises = 0` |
| Périmètre Lecture | `read_cp2 = 0`, seuls les 36 nœuds de l’arbre CP2 sont présents. Les 42 reçus CI partagent l’empreinte du témoin figé |
| Reçus et voix | 125 reçus terminés et uniques, 20 800 passages de cours et 13 235 spécifications d’exercices |
| V1 en lecture seule | 36 compteurs par base, 72/72 inchangés, diff vide |

Les deux relevés `tmp/v2-a.txt` et `tmp/v2-b.txt` ont le même SHA-256 `d1a2fab86a3a8f5b9af0decf2a5e6920261a3964ae2f74a293d765aa180abe15`. Celui des deux relevés V1 est `734d03c17329f75025ed9244265bed79c5a92680c0e994a18c86362bd48bcac9`. Les unités, cours et exercices restent en brouillon. Aucun média généré, aucune publication, aucun entraînement et aucun envoi externe.

## Résultats du contrôle initial

- `bin/rails test` sur `meka_v2_test` avec Ruby 3.4.4 a donné **140 tests, 53 142 assertions, 0 échec, 0 erreur, 0 omission**. La suite comprend un import des 125 unités puis son rejeu sous transaction de test. `bin/rails zeitwerk:check` est passé.
- Les [tests SQL](../test/integration/meka_v2_test.rb) contournent les validations Rails et contrôlent les exceptions PostgreSQL. Les deux rôles d’évaluation ont été refusés sur une lignée d’apprentissage, ainsi que l’inverse. La FK observée est `FOREIGN KEY (lineage_group_id, role) REFERENCES lineage_groups(id, role)`. L’absence de lignée est rejetée hors photo. L’entraînement est rejeté sur les deux évaluations et la photo. Sont également rejetés une auto-relation, une relation en double, les deux incohérences action/stratégie, un second arbre actif de même matière et un doublon lexical de casse différente. Les quatre GIN sont présents.
- Les versions résolues de 204 fiches Maths, 252 Lecture et 294 CT ont été régénérées en mémoire avec leurs paramètres de référence. Zéro différence. Les 5 800 sondes sont conformes au mode V2. Pour les 97 choix multiples incomplets testés, le résultat est `a_preciser`, pénalité 0, avec le même encouragement pour un début juste ou faux. Les verdicts historiques différents sont conservés en `source_expected`. Le mode d’origine continue de donner les verdicts scellés.
- Zéro tag résiduel dans les 750 `payload`, zéro doublon de reçu, zéro exercice autorisé pour publication ou entraînement. Les 549 unités, 125 cours et 750 exercices sont en brouillon avec pédagogie et langue en attente. Le pilote, les médias, la publication élève et l’entraînement restent suspendus.
- Tests HTTP Rails des sept rubriques et de l’inspection des arbres, du formulaire de modification, du refus d’écriture pour un relecteur et des formulaires publics. Les essais d’édition ont utilisé la base de test. L’inspection graphique de l’accueil a été réalisée lors de la passe de correctifs.
- Les 20 compteurs et les empreintes agrégées des lignes, horodatages compris, sont identiques avant et après rejeu sur développement. La comparaison utilise MD5 comme indicateur de changement local. Les preuves documentaires utilisent SHA-256.

## Sources en lecture seule du premier import

| Manifeste actif | Fichiers conformes |
|---|---:|
| Étape 0 | 23/23 |
| Étape 1 | 32/32 |
| Arbre Maths | 40/40 |
| Arbre Lecture | 46/46 |
| Arbre CT | 53/53 |
| Catalogue Maths | 487/487 |
| Catalogue Lecture au premier import | 855/855 |
| Catalogue CT | 723/723 |
| **Total** | **2 259/2 259** |

Les trois vérificateurs d’arbres passent. Le dossier historique CT `history/2A` est une archive différentielle. Une tentative de contrôle depuis ce sous-dossier seul a signalé des chemins absents. Le vérificateur officiel `arbre_critique/tools/verify.py` retrouve les éléments partagés dans la racine, valide la chaîne des gels et passe. Le manifeste actif CT couvre les fichiers archivés.

Le validateur `etape_1/tools/validate.py` termine avec le code 0, structure et Ruby V2 réussis, huit calculs vérifiés, aucun sans contrôle. Les contrôles complémentaires des catalogues portent sur le manifeste reconstruit Maths, Lecture en mode rapide et les empreintes et enregistrements CT. Les vérifications ont été effectuées sans option d’écriture ni scellement.

| Preuve | SHA-256 |
|---|---|
| Arbre Maths | `77ddf3ca7ab7385c1d3e45e77d398fe3ba6c3f8fc771917972585288a5abeff4` |
| Arbre Lecture | `f46e4c64707b1b24301f8e68f9fcfe20ce706bf2c8ff13dd72e8d7b4760e25ac` |
| Arbre CT | `36273f5f175fc3f2d961b725d672e41ece97da0559ac3246831c4b3d1d87d4fd` |
| Manifeste Maths | `1e1e3d8b19c17894099b38a07d439a6cd7595f18d2c059ce986cfa2ca73aea04` |
| Manifeste Lecture CI reconstitué | `3f7c3d91cfe430b20f1c77742d4d4ffbcb11d62270ae42da1803271aff316d09` |
| Manifeste CT | `0397cbb65cb1a317320a0c1495005c7c5c48bae79448ad39125e0edb49d19354` |

Le SHA du fichier `frozen_ci_7.json` lui-même vaut `19063829f5ebc5d81ec44fad1ca829f8d76b1c0c27839db4116ac1ce773aa7b4`. L’empreinte demandée est son champ `manifest_sha256`, vérifié par reconstruction triée des 745 membres, dont les 420 JSON d’unités CI. Le manifeste global Lecture valait `c54db3b2e169fe2a02f318b688b02a5e8cb6f2cdf6c8fc81508b0a7aec004ee8` lors du premier import. La passe de correctifs et le rejeu ci-dessous utilisent exclusivement le témoin `shared/cp2_1/frozen_ci_7.json` pour le catalogue Lecture.

## Rejeu local

Depuis `meka_admin/` avec PostgreSQL local, sans `DATABASE_URL` ni `PRIMARY_DATABASE_URL`. Les commandes de création initiale étaient `bin/rails db:create db:migrate` et `RAILS_ENV=test bin/rails db:migrate`. Elles ont déjà été exécutées. En l’absence d’archive accessible, le premier amorçage accepte les variables locales confidentielles `MEKA_ADMIN_EMAIL` et `MEKA_ADMIN_PASSWORD`. Ne pas placer leur valeur dans Git ou dans un rapport.

```sh
set -eu
export PYTHONDONTWRITEBYTECODE=1
ruby -v
git diff c82416e -- app/services/meka config/meka
git diff --exit-code c82416e -- app/services/meka config/meka
sh script/v2_sources.sh
python3 -B script/extract_meka_renderers.py
bin/rails runner script/v2_verify_atlas.rb
node --test test/javascript/catalogue_renderers_test.mjs test/javascript/knowledge_space_test.js test/javascript/konibench-session.test.mjs
bin/rails test test/integration/meka_v2_test.rb test/integration/meka_v2_rendering_test.rb
bin/rails zeitwerk:check
bin/rails test
sh script/v1_counts.sh > tmp/v1-a.txt
bin/rails meka_v2:import
bin/rails runner script/v2_verify.rb > tmp/v2-a.txt
bin/rails meka_v2:import
REPLAY=1 bin/rails runner script/v2_verify.rb > tmp/v2-b.txt
diff -u tmp/v2-a.txt tmp/v2-b.txt
sh script/v1_counts.sh > tmp/v1-b.txt
diff -u tmp/v1-a.txt tmp/v1-b.txt
```

Les deux comparaisons doivent rester vides. Le contrôle chiffré de développement vise la photographie initiale avant édition. Les filtres sont cumulables. `LOT` accepte un nom de lot ou un code d’unité.

```sh
SUBJECT=MATH GRADE=CI LOT=2C-CI-5b bin/rails meka_v2:import
SUBJECT=READ GRADE=CI LOT=R-CI-D01 bin/rails meka_v2:import
SUBJECT=CT GRADE=CE2 bin/rails meka_v2:import
```

## Archive V1

Les 36 compteurs par base ont été comparés avant et après. Aucune différence dans les 72 comparaisons. La preuve est limitée aux comptages et aux accès en lecture seule. Aucun relevé nominatif. Les deux colonnes ci-dessous donnent chacune la valeur commune avant et après.

| Table | meka_admin_development | meka_admin_test |
|---|---:|---:|
| `api_tokens` | 1 | 0 |
| `ar_internal_metadata` | 1 | 2 |
| `beta_signups` | 0 | 0 |
| `blind_duel_items` | 426 | 0 |
| `blind_duels` | 14 | 0 |
| `chapters` | 27 | 0 |
| `ci_attempts` | 18402 | 0 |
| `ci_children` | 10 | 0 |
| `ci_exchanges` | 22020 | 0 |
| `ci_families` | 1 | 0 |
| `contact_messages` | 0 | 0 |
| `curriculum_unit_versions` | 996 | 0 |
| `dataset_versions` | 115 | 0 |
| `exercise_versions` | 32396 | 0 |
| `exercises` | 12101 | 0 |
| `expert_applications` | 0 | 0 |
| `grade_levels` | 6 | 0 |
| `import_batches` | 65 | 0 |
| `mission_assignments` | 63 | 0 |
| `mission_notions` | 61 | 0 |
| `missions` | 915 | 0 |
| `model_predictions` | 2718 | 0 |
| `model_versions` | 24 | 0 |
| `notions` | 334 | 0 |
| `publication_authors` | 1 | 0 |
| `publication_authors_publications` | 8 | 0 |
| `publication_categories` | 5 | 0 |
| `publication_images` | 0 | 0 |
| `publications` | 8 | 0 |
| `schema_migrations` | 20 | 20 |
| `simulated_dialogues` | 3605 | 0 |
| `subjects` | 3 | 0 |
| `teacher_reviews` | 40 | 0 |
| `training_examples` | 12727 | 0 |
| `training_runs` | 24 | 0 |
| `users` | 6 | 0 |
