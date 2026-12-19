Tu es le relecteur technique et pédagogique indépendant de MEKA Primary. Astra a implémenté le chantier 1. Je te demande une contre-vérification en lecture seule du format universel des exercices et du raccordement du catalogue à l’application Ruby. Réponds en français.

## Cadre

Travaille dans le projet Model_Meka, principalement dans meka_admin. Le dépôt Rails contenait déjà des changements locaux et des fichiers non suivis. Examine les fichiers présents sur disque, y compris les nouveaux fichiers. Le seul diff Git ne décrit pas le chantier. Aucune correction, aucun commit, aucun changement du catalogue, des comptes existants ou de la base habituelle. Tu peux exécuter les contrôles locaux et des contre-exemples en mémoire, avec une base PostgreSQL de test jetable et des profils fictifs. Ne lis aucune clé. Aucun appel de modèle, aucune API distante, aucune génération de données, aucun entraînement, aucune publication. Le pilote de 150 dialogues et 30 images reste en pause. Ne consulte ni KoniBench, ni les réserves aveugles. Pour les rôles réservés du catalogue, limite-toi aux contrôles de structure et aux agrégats. N’en recopie aucun contenu.

## Ce que je veux vérifier

L’enfant doit pouvoir pratiquer les fiches du catalogue dans la véritable interface. À terme, un devoir photographié devra aboutir au même format de travail. Ce chantier définit le format de feuille et ses cas d’incertitude. La reconnaissance des photos et le tuteur génératif CP–CM2 viendront ensuite.

Commence par lire docs/chantier-1/README.md et inventaire.json. Considère les chiffres comme des affirmations à vérifier. Inspecte les sources suivantes et leurs tests.

- app/services/meka/ pour Exercise, Worksheet, Catalogue, CiAdapter, PrimaryAdapter, Interaction et Quantity.
- app/services/ci/ pour primary_practice.rb, primary_programme.rb, path.rb, answer.rb, knowledge_graph.rb et les moteurs CI existants.
- config/routes.rb, app/controllers/ci/lessons_controller.rb, app/views/ci/portal/lesson.html.erb, public/ci/programme.js, practice.js, practice.css et app/javascript/mekalio_tools_svg.js.
- Les sources du programme dans meka_01/programme/primaire, les services d’import Rails, les tests sous test/services/meka et test/integration/ci/primary_practice_test.rb.

## Contrôles à effectuer

1. Recalcule les effectifs indépendamment. Compare le graphe, les unités versionnées et la banque CI. Astra annonce 328 unités, 670 prérequis, 1 008 variantes CI et 10 122 fiches CP–CM2. Contrôle les révisions, le rattachement des codes et les collisions. Distingue les variantes tactiles CI des anciennes fiches Python.
2. Vérifie le format privé, son aller-retour JSON, les projections élève et le rendu du navigateur. Cherche les fuites possibles de corrigé, les choix dont l’ordre révèle la réponse, les transcriptions audio avant écoute, les données d’une animation avant l’action et les indices d’un second volet. Contrôle le masquage après rechargement.
3. Vérifie la classe accessible, l’appartenance familiale, les requêtes obsolètes ou simultanées, le refus des actions impossibles et la conservation du curseur. Vérifie que la pratique ne valide jamais un acquis et que les contrôles courts restent séparés. Aucune fiche IND, RET ou ASMT ne doit devenir une pratique CP–CM2 par changement de chemin, de code ou de tour. La liste des PRAC jouables ne vaut pas autorisation d’export SFT.
4. Rejoue les actions par les contrôles visibles dans un navigateur local. Couvre les sept formats, dont la date JJ/MM, un nombre supérieur à trois chiffres, une explication jointe à un choix, le tri de cartes avec doublons, une sélection sur texte accentué, une prédiction avant révélation, la lecture masquée et la reprise après la quatrième erreur. Compare les actions réalisables avec celles que Ruby accepte. Cherche les consignes incompatibles avec une saisie descriptive de secours. Vérifie aussi les petits écrans.
5. Construis de nouveaux contre-exemples hors des tests d’Astra. Vérifie les décimaux, unités, fractions équivalentes et formes imposées, les chiffres isolés, les fausses explications aboutissant au bon résultat et les tâches ambiguës. Recalcule un échantillon depuis l’énoncé seul avant de comparer au corrigé et au verdict Rails. Un corrigé reconnu par son propre correcteur ne démontre pas sa justesse.
6. Vérifie le décompte annoncé de 5 202 fiches de pratique CP–CM2, dont 2 731 avec verdict automatique et 2 471 en comparaison sans note. Mesure séparément les écarts de modalité, les erreurs du catalogue et les erreurs du correcteur. Vérifie qu’une réponse libre, une hésitation ou une requête mal formée ne crée pas artificiellement un succès ou une faute. Après la quatrième erreur, vérifier les étapes réellement affichées, le blocage d’une cinquième tentative et la distinction entre exercice suivant et véritable transfert analogue.
7. Examine le contrat de feuille sur une situation fictive comprenant plusieurs questions, un texte commun, une dépendance, un écrit de l’élève, une zone illisible et une compétence sans fiche identique. Vérifie que les données privées ne deviennent pas des solutions et que l’incertitude est exprimée. Ne génère aucune image.
8. Repère les cas particuliers codés en dur et les régressions du CI. Distingue les problèmes introduits par ce chantier, les limites antérieures et ce qui appartient aux chantiers suivants.

Depuis meka_admin et uniquement sur une base de test isolée, reproduis ces vérifications si l’environnement le permet. La quatrième commande nécessite Chrome et Playwright pour Node. Ne télécharge rien et signale précisément tout contrôle impossible.

```sh
RAILS_ENV=test MEKA_CHECK_RETRIES=1 bin/rails runner script/audit_meka_catalogue.rb
RAILS_ENV=test PARALLEL_WORKERS=1 bin/rails test
RAILS_ENV=test bin/rails zeitwerk:check
RAILS_ENV=test bin/rails runner script/check_meka_browser.rb
```

## Restitution

Commence par ton verdict sur le passage au chantier 2. Donne ensuite un tableau des résultats reproduits, puis les problèmes classés par gravité avec fichier, ligne, condition, résultat observé, résultat attendu et portée quantifiée quand elle est mesurable. Propose des corrections générales et leurs tests de non-régression. Sépare les constats prouvés des hypothèses. Précise les vérifications que tu n’as pas exécutées. Ne modifie rien et ne lance pas le pilote.
