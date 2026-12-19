# MEKA Primary · Contrats V2

[Inventaire de contrôle](inventaire.json) · [Revue Gemini](PROMPT_GEMINI.md) · [Historique du chantier 1](../chantier-1/README.md)

## Archivage du 19 décembre 2026

Le parcours enfant ordinaire ne distribue plus les exercices historiques. L’administration et le journal gardent les anciens essais. L’environnement Rails de test conserve la banque pour les tests de régression. Le [test de retrait](../../test/integration/ci/archived_catalogue_test.rb) vérifie le comportement de l’application hors de ce mode. Les 320 tests Rails après retrait passent avec 63 834 assertions. Les mesures de la section « Vérifications effectuées » décrivent la passe V2 avant archivage.

[Message de revue pour Gemini](PROMPT_GEMINI.md) · [Archive locale et contrôles d’intégrité](../../../sauvegardes/catalogue-historique-2026-12-19/README.md)

Pour les prochains instantanés, exclure entièrement `meka_admin/tmp/**` de la collecte et du manifeste. L’instantané du 19 décembre reste inchangé. La revue y a signalé 46 fichiers temporaires dans `meka_admin/tmp/meka_integration/`.

## Correctifs après la revue de l’archive

- **D1.** Les dates acceptent les espaces de part et d’autre de la barre oblique. Une date impossible demande une nouvelle saisie (HTTP 422) sans décompter d’essai. Dans une activité historique au format jour/mois, un nombre seul reste une réponse incorrecte.
- **D2.** Les QCM natifs envoient le libellé choisi. L’ordre des options dépend du profil, de l’unité, de la position de la fiche, de sa révision et de l’identifiant du champ. Il reste stable aux essais suivants et au rechargement. Les listes explicitement numérotées et les autres champs gardent leur ordre.

Après les deux correctifs, les 323 tests Rails et 64 080 assertions passent. Zeitwerk, l’audit des 11 130 activités historiques et les 36 parcours des témoins dans Chrome passent également. Le [test des QCM](../../test/services/ci/primary_choice_test.rb) utilise 16 profils fictifs et vérifie aussi une fiche à plusieurs champs.

## Essayer les douze fiches

En développement ou en test, ouvrir un profil de la famille ayant accès au CM2. Ajouter `?exemples_v2=1` à l’adresse de la leçon, par exemple `/app/enfants/<id>?exemples_v2=1`. La série « Atelier du CM2 » contient douze créations MEKA. Le bouton « Mes matières » rejoint le profil, dont le parcours ordinaire est vide en développement. La série est inaccessible en production et ne fait partie d’aucun contrôle de passage.

Les [sources originales](../../config/meka/examples.json) restent sur le serveur. La page ne reçoit que les champs nécessaires à l’action en cours. Chaque exercice possède une page logique. Aucune image ou page de manuel ne sert de support aux exemples.

| Fiches | Action observable |
|---|---|
| 1 à 3 | Saisir une longueur décimale puis deux fractions, dont une à réduire |
| 4 et 5 | Écrire une multiplication et son montant, puis calculer une date en année bissextile |
| 6 à 8 | Ordonner quatre temps par indices, remplir deux cases de tableau, compléter un patron de cube |
| 9 et 10 | Retrouver une information dans un texte partagé puis choisir deux actions dans l’ordre |
| 11 et 12 | Sélectionner les affirmations vérifiables puis proposer une explication et une observation en texte libre |

Le dernier exercice demande une comparaison humaine. Les onze autres permettent un verdict structuré. Les champs de démonstration sont remis au navigateur seulement après la fin de la fiche. Les contrôles privés, les notes de correction et les formules restent sur le serveur.

[Tableau sur ordinateur](tableau-1280.png) · [Expression sur mobile](expression-360.png) · [Lecture sur mobile](lecture-320.png)

## Source et migration

Les contrôles du catalogue historique CI–CM2 utilisent ses fichiers de référence et ses empreintes d’intégrité. Les adaptateurs construisent directement `meka.exercise/2` à la lecture. Les anciennes interactions sont représentées par un champ `interaction.fields[0]`, avec un identifiant, un type et les propriétés du geste existant. Le CI conserve son moteur tactile. Les approches pédagogiques imbriquées possèdent des noms anglais. Les libellés et les codes de domaine restent dans leur langue d’origine. Les fichiers historiques et la base ne nécessitent aucune réécriture.

Sur la capture de référence effectuée avant la migration, les 11 130 empreintes privées ont été retrouvées en annulant en mémoire les seuls changements structurels et de noms de clés. La révision V2 est distincte puisqu’elle couvre le nouveau format. Le test courant recharge les 11 130 objets depuis JSON et compare avec égalité stricte chaque enregistrement et sa révision SHA-256. Le service relit aussi les 5 202 fiches de pratique du CP au CM2 pour vérifier le verdict à partir de l’objet reconstruit. Le CI est vérifié séparément sur ses 1 008 variantes.

| Mesure | Résultat |
|---|---:|
| Unités du CI au CM2 | 328 |
| Exercices CI | 1 008 |
| Exercices CP à CM2, tous rôles | 10 122 |
| Pratique CP à CM2 avec verdict automatique | 2 731 |
| Pratique CP à CM2 avec comparaison | 2 471 |
| Parcours de quatre erreurs vérifiés en mémoire | 2 731 |

Les champs de lecture qui demandent de repérer un son sans désigner un unique mot restent en comparaison. Cela évite de compter une autre sélection plausible comme erreur. Le contenu des phrases historiques n’a pas été réécrit. Une comparaison réussie avec la clé attendue ne garantit pas la qualité pédagogique de cette clé.

## Contrat et frontières

- [Exercise](../../app/services/meka/exercise.rb) et [Worksheet](../../app/services/meka/worksheet.rb) sont immuables. `from_record` est réservé aux données internes. La sérialisation automatique est refusée. `record` contient les données privées. `public_step` et `public_question` sélectionnent les mêmes éléments de support visibles, grille comprise. Un rappel masqué retire aussi le support.
- [Document](../../app/services/meka/document.rb) compile les questions dans l’ordre des dépendances puis les regroupe en feuilles. Les révisions des parents sont incluses dans celles des descendants. Une feuille isolée vérifie ses parents locaux. La vérification inter-pages demande la compilation du document entier. Une empreinte ne donne aucune autorisation de lecture.
- [Proofs](../../app/services/meka/proofs.rb), [Units](../../app/services/meka/units.rb), [Input](../../app/services/meka/input.rb) et [Grading](../../app/services/meka/grading.rb) servent également au banc documentaire hors Rails. Les évaluations sur support impossible ou cellule occupée sont refusées. Le texte libre ne reçoit aucune note automatique.
- [PrimaryPractice](../../app/services/ci/primary_practice.rb) conserve le curseur par enfant et par unité, sous verrou. Le jeton lie enfant, unité, révision et séquence. Les commandes impossibles ou incomplètes ne consomment aucune tentative. Une réponse mathématiquement fausse consomme une tentative. Après quatre erreurs, les étapes restent affichées et le cinquième essai est refusé. Une révision obsolète réinitialise seulement la fiche concernée. Aucun mécanisme de reprise des anciennes séances V1 n’a été ajouté.
- Le parcours historique en test filtre le rôle `PRAC`. La série interne vérifie séparément famille, niveau et environnement. Le serveur ignore toute prétention du client à fournir son propre corrigé. Les contrôles de passage et les rôles `IND`, `RET` et `ASMT` restent séparés.
- La bibliothèque documentaire reste extérieure à l’application. Le contrôle hors ligne charge les classes Ruby en mémoire, sans import, sans connexion aux comptes et sans ligne en base. Les deux rappels CM2 litigieux sont isolés dans le registre documentaire.

## Vérifications effectuées

| Contrôle | Résultat |
|---|---|
| Rails et chargement Zeitwerk | 318 tests, 63 773 assertions, aucun échec, erreur ou test ignoré |
| Chrome | 12 fiches à trois tailles, soit 36 parcours, et contrôle des sept interactions historiques |
| Audit hors Rails | 36 tests Ruby, 796 assertions et 10 tests Python |
| Compatibilité documentaire en mémoire | 52 exercices et 27 feuilles, 40 aperçus accessibles et 12 bloqués ou indisponibles |

Les 34 alertes du fonds d’essai restent suivies séparément des problèmes du moteur. Les rapprochements documentaires ne donnent aucun droit de publication. L’enchaînement de deux réponses sur des pages différentes est testé par changement de pagination en mémoire.

## Reproduire

Depuis `meka_admin/`, dans l’environnement Ruby du projet, avec PostgreSQL de test disponible, Chrome et Playwright locaux, utiliser les commandes suivantes. La suite de navigation crée une famille temporaire dans la base de test et la retire en fin d’essai.

```sh
RAILS_ENV=test bin/rails zeitwerk:check
RAILS_ENV=test PARALLEL_WORKERS=1 bin/rails test
RAILS_ENV=test MEKA_CHECK_RETRIES=1 bin/rails runner script/audit_meka_catalogue.rb
NODE_PATH="$HOME/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules" RAILS_ENV=test bin/rails runner script/check_meka_browser.rb
(cd ../audit_documentaire_meka && PDF_PYTHON="$HOME/.cache/codex-runtimes/codex-primary-runtime/dependencies/python/bin/python3" sh commun/check.sh)
```

Les chemins vers Playwright et l’interpréteur PDF sont ceux du poste de validation. Les omettre si les dépendances figurent déjà dans l’environnement par défaut. Le navigateur est testé à 1 280 × 860, 320 × 568 et 360 × 640. Les deux petites tailles utilisent l’émulation tactile de Chrome. La couverture des 11 130 fiches est structurelle. Le navigateur joue les douze exemples et une sélection des gestes historiques.

Le pilote, la génération de dialogues et d’images, l’extraction en masse et l’entraînement restent suspendus.
