# MEKA Primary · Chantier 1

> Archive des essais et limites de la V1. La [documentation V2](../meka-v2/README.md) décrit le contrat et les commandes actuels.

## Essayer le catalogue

Depuis l’espace famille, ouvrir un profil qui a accès au CP ou à une classe supérieure. Dans « Mon primaire », choisir la classe puis **Commencer** dans une matière. Le bouton de programme permet aussi de choisir une notion. « Changer d’exercice » passe au suivant sans validation. « Vérifier mes acquis » ouvre le contrôle court qui gère déjà la progression de classe.

Le parcours du CI conserve son interface et son protocole propres. Le code de classe CP2 est affiché « CP ».

| Exemple joué dans Chrome | Ce que l’enfant peut faire |
|---|---|
| [Mathématiques, CP, notion 1](maths-cp.png) | Saisir une quantité et vérifier le calcul. |
| [Lecture, CP, notion 1 sur mobile](lecture-cp.png) | Demander une écoute et choisir une carte. |
| [Pensée critique, CP, notion 3](tri-cp.png) | Sélectionner plusieurs cartes et expliquer la règle. |

Les captures précédant la revue technique utilisent un profil fictif dans une base temporaire. Le moteur de dessin SVG de l’application réutilise les éléments visibles de la fiche. Aucune illustration externe n’est requise.

## Périmètre

L’[inventaire reproductible](inventaire.json) rassemble les 1 008 variantes interactives de la banque Ruby du CI et les 10 122 fiches des 282 unités CP–CM2. Ce sont 11 130 identifiants d’activité, 328 unités et 670 liens de prérequis. Les anciennes banques de recherche CI, leurs variantes Python et les plans de simulation ne sont pas additionnés à ces chiffres. Les identifiants tactiles du CI gardent leur origine propre. Un rapprochement avec les codes de recherche reste à établir avant tout export.

Le parcours CP–CM2 est alimenté par les fichiers versionnés utilisés par l’importateur Rails. Le chemin provient de la configuration MEKA01_ROOT et du graphe, jamais d’un nom de fichier fourni par le navigateur. Le lecteur vérifie dossier, empreinte du fichier, métadonnées, rattachement des codes, rôles, doublons et effectifs. Il ne demande ni migration, ni réimport, ni modification des brouillons administratifs. Après un changement du graphe, redémarrer le processus Rails pour recharger l’index. Les modifications faites uniquement dans la base de relecture ne remplacent pas le catalogue sur disque.

Seules les 5 202 fiches PRAC du CP–CM2 alimentent le nouveau sélecteur. Les 948 vérifications autonomes, 948 rappels et 3 024 bilans restent isolés. **La pratique d’un élève ne constitue aucune autorisation d’entraînement du modèle.** Il n’existe ici aucun export SFT. Un futur export devra contrôler séparément la liste positive, les familles, les dérivés et les transferts.

## Format versionné

Le contrat Ruby [Meka::Exercise](../../app/services/meka/exercise.rb) est la définition exécutable de `meka.exercise/1`. L’écriture privée passe par `record`, la relecture par `from_record`. Les clés imbriquées sont des symboles Ruby et les valeurs restent sérialisables en JSON. La révision est calculée sur le contenu canonique complet. Une sérialisation Rails directe de l’objet est refusée.

| Partie | Données et usage |
|---|---|
| Identité | code, unité, classe, matière, rôle, origine, référence et révision. |
| Pédagogie | compétence, prérequis, modalité d’origine, méthode, erreurs, aides et représentations disponibles selon la source. |
| Déroulement | suite de scènes et de consignes. Une étape de lecture peut être masquée. La seconde observation attend la réponse à la première. |
| Interaction | commande effectivement disponible, options, bornes des mots sélectionnables, unité affichée, justification éventuelle, comparaison manuelle. |
| Correction privée | réponse, critères, explication, étapes et ordre de référence selon le type. |
| Projection | `public_step(i)` expose l’étape courante. Seul le serveur choisit l’indice. Le navigateur demande séparément le texte à vocaliser. |

Le mode CI conserve les moteurs natifs. `Meka::CiAdapter.browser_item` restitue la scène pour le dessin et l’animation, qui peuvent avoir besoin d’informations futures. Ne jamais envoyer cette structure brute à un agent qui joue l’enfant. La projection commune CI représente le début de l’activité. La capture des actions visibles au fil d’une animation reste du ressort du navigateur.

Le format [Meka::Worksheet](../../app/services/meka/worksheet.rb) regroupe plusieurs questions d’une même feuille et leurs supports communs. Une question peut référencer des questions antérieures et une région normalisée [gauche, haut, largeur, hauteur]. Un devoir inédit peut rester sans unité catalogue. L’écriture préalable de l’élève est séparée du corrigé. Une donnée manquante (`uncertain_field` égal à `datum`) suspend la question. Une incertitude limitée à l’écriture de l’enfant (`student_work`) laisse la consigne lisible. Le champ d’étape `hide_supports` pilote le masquage des supports communs. La feuille et les questions sont immuables. Les références de page et les questions sont fournies par l’appelant. Ce chantier ne lit aucune photo et ne réalise aucune reconnaissance optique. Les [tests de feuille](../../test/services/meka/exercise_test.rb) illustrent un texte partagé, la restitution différée et une question illisible.

## Contrat du parcours CP–CM2

`GET /app/enfants/:id/programme/:unit/pratique` charge la fiche du profil familial autorisé et de la classe accessible. Le POST au même chemin exige le tour courant et une commande. Les commandes sont `answer`, `listen`, `reveal`, `skip` et `advance`. Un tour périmé donne 409 et une action impossible donne 422. Le sélecteur ignore tout code de fiche proposé par le client.

| Contrôle | Réponse envoyée | Fiches |
|---|---|---:|
| Quantité | text, nombres exacts, décimaux ou fractions selon la consigne | 2 330 |
| Date | text, jour et mois au format JJ/MM | 10 |
| Expression libre | text | 2 033 |
| Choix | choice, indice à partir de zéro | 397 |
| Ordre des cartes | order, permutation des indices | 126 |
| Passage sélectionné | start et end en points de code Unicode, fin exclue | 222 |
| Sélection multiple | selected, indices distincts | 84 |

Les dates ont leur propre contrôle. Une date ne participe à aucun calcul de fraction. Le correcteur accepte le point ou la virgule au clavier et tient compte de la forme explicitement demandée. Les grandeurs exprimées avec une unité reconnue mais incorrecte comptent comme erreur. Une entrée illisible ou une requête mal formée renvoie 422 sans pénaliser l’enfant. Les unités doivent pouvoir être identifiées dans les données visibles.

Ruby mélange les choix sans ordre imposé et garde leur disposition pendant les tentatives successives. Le client renvoie l’indice affiché. Les listes déjà représentées par les cartes sont retirées du texte de travail lorsqu’elles se répètent à l’identique. Les passages utilisent un mode mot ou plage, avec modification et effacement de la sélection. Les 18 questions portant sur un son insuffisamment spécifié permettent de pointer un mot et de comparer sans note.

Si `explain` est vrai, le texte justificatif est également obligatoire. Le sélecteur peut proposer une saisie descriptive si la modalité prévue ne comporte pas assez de données pour construire un outil fidèle. Les widgets disponibles dans cette version sont des sélections structurées. La manipulation libre de tous les outils spécialisés reste à développer.

Le résultat automatique porte uniquement sur l’action observable. Une réponse numérique exacte ne prouve pas la démarche. Pour les choix accompagnés d’une justification, MEKA peut commenter le choix si le corrigé identifie une option précise. La justification reste en comparaison sans note.

Après quatre erreurs objectives, le serveur conserve le corrigé et les étapes à l’écran jusqu’au passage explicite à l’exercice suivant de la même unité. La projection élève écarte les directives de correction identifiées et les fragments de ponctuation. Si une seule explication utile est disponible, l’écran présente cette méthode sans inventer d’étapes. Une cinquième réponse est refusée. Un état de reprise incohérent réinitialise uniquement la fiche concernée. Le curseur individuel est conservé dans `ci_children.progress.practice`. Il s’agit d’une reprise de séance avec la dernière réponse terminée, sans historique exhaustif des dialogues. Les trois indices de nouvelle tentative sont génériques. L’équivalence pédagogique de l’exercice suivant, le tutorat adaptatif CP–CM2 et sa mémoire restent à valider séparément.

## Vérification

Depuis le dossier Rails, avec une base PostgreSQL de test isolée. Le contrôle navigateur utilise Playwright pour Node et Chrome local. Si nécessaire, définir NODE_PATH vers le dossier node_modules qui contient Playwright. MEKA_SCREENSHOTS accepte un dossier local déjà créé pour les captures de vérification.

```sh
RAILS_ENV=test MEKA_CHECK_RETRIES=1 bin/rails runner script/audit_meka_catalogue.rb
RAILS_ENV=test PARALLEL_WORKERS=1 bin/rails test
RAILS_ENV=test bin/rails zeitwerk:check
RAILS_ENV=test bin/rails runner script/check_meka_browser.rb
```

Le premier contrôle inspecte les 11 130 enregistrements, leur aller-retour JSON, les liens et les projections. Il fait parcourir les 5 202 fiches de pratique au service Ruby avec un profil en mémoire, y compris les observations, la réponse, le résultat, le passage à la suite et le retour à la première fiche. Les 2 731 réponses de référence reconnues automatiquement mesurent la cohérence du correcteur avec le corrigé. Les 2 471 autres cas affichent une proposition sans score. Ces résultats ne démontrent ni la justesse de toutes les fiches ni une efficacité pédagogique.

L’option `MEKA_CHECK_RETRIES=1` vérifie en plus, sur chaque fiche notée automatiquement et avec un profil de test en mémoire, quatre réponses erronées, la persistance de la correction et le refus d’une cinquième tentative. Les contrôles structurels comparent les enregistrements et leurs révisions après sérialisation ainsi que le rendu natif CI.

Le contrôle Chrome échantillonne les sept interactions du CP au CM2, dont la date de CE2 et les deux horloges de CP, les trois matières, la reprise après quatre erreurs, le masquage du passage, les observations successives et le changement de classe jusqu’au CM2. La qualité auditive sur appareil physique, les essais avec de vrais enfants et les 5 202 parcours complets par clics sont hors de cette mesure.

Après les correctifs techniques, la suite Rails compte 298 tests et 63 336 assertions, sans échec, erreur ni test ignoré. Le chargement Zeitwerk et le parcours Chrome ont réussi. Le [prompt de revue indépendante](PROMPT_GEMINI.md) demande notamment des contre-exemples inédits.
