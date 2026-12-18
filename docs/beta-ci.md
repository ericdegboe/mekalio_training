# Bêta CI de MeKalio

La [bêta locale](http://127.0.0.1:4370/app) est intégrée à Rails. La page publique de préinscription reste sur `/beta`. Le serveur de développement écoute sur la boucle locale. Le téléphone et la tablette ont été vérifiés par dimensionnement du navigateur.

En développement, le parcours CI habituel et le bouton **Gemma 4 E4B** utilisent `gemma4:e4b` dans Ollama. La [campagne Gemma](http://127.0.0.1:4370/app/journal?campaign=gemma34) dispose de sa propre mémoire. Le [comparatif avec MEKA 2.3](comparatif-ci-gemma4.md) détaille les cinq profils et les 34 cas ciblés. Les autres campagnes gardent leur modèle d’origine.

## Relire une séance

Depuis [Parents](http://127.0.0.1:4370/app/parent), saisir le mot de passe du compte famille si demandé. Déplier une matière puis un niveau pour retrouver ses acquis, les méthodes et les dates de rappel. L’ouverture d’un profil enfant verrouille à nouveau la partie parent. Le sélecteur de profils suppose un appareil familial partagé.

Dans le [journal](http://127.0.0.1:4370/app/journal), filtrer par enfant, matière, niveau, exercice, numéro d’erreur, atelier ou origine du choix. **Voir les essais de cet exercice** regroupe les tentatives du profil dans le même parcours. Déplier **Outils proposés et mémoire avant la réponse** et **Actions dans l’atelier** pour distinguer le choix de MEKA de ce qui a été affiché puis manipulé. Les rubriques **Requête exacte envoyée** et **Réponse brute reçue** donnent les données échangées avec Ollama. Les horodatages du journal sont en UTC. Un administrateur peut consulter [le journal de toutes les familles](http://127.0.0.1:4370/admin/journal-ci). Le rôle observateur en est exclu.

Dans la famille de démonstration, **Pilote mémoire** propose cinq passages libres par matière. Le pilote ajoute ensuite un exercice par nombre d’erreurs encore absent entre un et quatre pour ce profil et cette matière. Un objectif manqué est reproposé en fin de file. La progression scolaire reste inchangée. Le [tableau de vérification](verification-memoire-ci.md#complément-sur-les-quatre-profils) donne accès aux essais.

## Progression

Le CI commence au premier niveau de chaque matière, sans positionnement. L’accueil recommande une matière en privilégiant les rappels puis les matières les moins récemment travaillées. L’enfant peut en choisir une autre.

| Matière | Niveaux | Acquis | Activités avec variantes |
|---|---:|---:|---:|
| Mathématiques | 22 | 88 | 616 |
| Lecture | 12 | 37 | 259 |
| Pensée critique | 12 | 24 | 133 |
| Total | 46 | 149 | 1 008 |

Les activités tactiles adaptent les fiches du catalogue. Une modification d’un document source demande de revoir son adaptation. Chaque tentative enregistre l’énoncé présenté, les choix, la réponse, le verdict, les gestes transmis et la référence à la version du catalogue disponible. Les corrections de contenu ultérieures laissent ces instantanés intacts.

1. En découverte, MEKA accompagne les essais. À la quatrième erreur, l’enfant obtient une démonstration. Demander un indice ne compte pas comme une erreur.
2. En autonomie, l’enfant résout une autre situation sans aide. Une réussite en découverte seule ne débloque aucun niveau.
3. Le bilan vérifie chaque acquis. Une erreur rouvre la notion concernée. Les acquis réussis restent enregistrés. Quand tous sont réussis, le niveau suivant s’ouvre.
4. Le rappel devient disponible trois jours après la réussite. Les révisions libres font tourner les exercices de pratique et d’autonomie. Elles préservent le bilan et les échéances.

Les exercices de lecture utilisent la synthèse vocale de l’appareil. Une transcription permet à un adulte de lire les consignes orales. La bêta ne mesure pas la prononciation, l’écriture manuscrite ou les observations qui nécessitent un enseignant.

## Mémoire v2 et contrat de parole 1.2

Le [bilan comparatif](verification-memoire-ci-v2.md) couvre cinq profils. Le mode local **Mémoire v2** a sa propre campagne `memoire-ci-v2` et ne change pas les acquis du parcours habituel. Le [journal](http://127.0.0.1:4370/app/journal?campaign=pilot2) conserve les requêtes, les réponses, la cause du rejet et le texte livré. La migration `20261218000003` ajoute le type d’appel `repair`.

Le serveur rapproche la fiche du nœud du graphe, des prérequis, de l’invariant et des résultats du profil. Le graphe est lu dans `programme/primaire/graphe.json` sous `MEKA01_ROOT` ou dans le dossier voisin `meka_01`. L’atelier est choisi avant la prise de parole, avec un choix JSON limité à la liste autorisée en cas d’ambiguïté.

- `LearningState` projette les faits de la scène dans le contrat de parole. Les identifiants du profil, les sources de rappel et le graphe complet restent côté Rails.
- Une réponse soumise utilise `reponse_enfant` et éventuellement `reponses_precedentes`. Une action tactile décrit `action_observee`. Seule une sous-étape vérifiable reçoit un verdict intermédiaire. `PARTIEL` indique ce qui est acquis et l’action suivante.
- Un quatrième échec en pratique guidée termine la tentative avec `demonstrated`. La démonstration repart des données de la fiche, fournit `etapes_verifiees` et la solution, et enregistre les changements d’étape sans les noter. Le parcours propose ensuite une variante de même compétence. Un indice demandé ne compte pas comme une erreur.
- Les campagnes locales `memoire-ci-v2`, `memoire-ci-v2-cible34` et `memoire-ci-v2-cible34-gemma4` autorisent une reformulation pour certains rejets. Un conseil répété ne déclenche jamais cette relance. Elle utilise une référence du serveur, avec une échéance de cinq secondes et un seul essai supplémentaire. Le texte rejeté reste au journal. Un nouvel échec active le secours. La reformulation reste désactivée dans le parcours habituel.

### Contrat de dialogue [APP] v1.2

Le [contrat Rails](../app/services/ci/app_contract.rb) ajoute les trois champs suivants après la sélection des données utiles au tour. Ils sont présents dans le choix d’atelier, l’indice, la réaction à un geste, la démonstration, la conclusion et la reformulation expérimentale.

    {"v":"1.2","niveau":"CI","age":6}

Le champ « age » est un entier qui indique l’âge pédagogique de référence. Le parcours actuel utilise CI. La correspondance prévue pour les prochains niveaux est CP2 à 7 ans, CE1 à 8 ans, CE2 à 9 ans, CM1 à 10 ans et CM2 à 11 ans. Les campagnes historiques en v1.1 gardent leur format.

- Une frise audio fournit au modèle les passages numérotés et la question. Une citation doit figurer dans le passage indiqué. En cas de rejet, le secours invite à réécouter et reprend la question. Le mot à trouver dans une dictée reste masqué avant la solution.
- Sur la piste, un conseil d’un pas peut être répété quand la position de départ et la direction restent exactes.
- Pour une comparaison de cartes, l’ordre des deux critères vient de la question. Une case cochée et la réponse soumise peuvent concerner deux cartes différentes.

## Choix de l’aide et mémoire de l’enfant

Dans le parcours habituel et le [pilote mémoire](verification-memoire-ci.md), [le harness](../app/services/ci/harness.rb) choisit parmi les ateliers du catalogue. Rails décide directement quand la méthode est claire. Pour une hésitation entre plusieurs ateliers, MEKA tranche dans une liste fermée de noms, sans paramètres exécutables. Le navigateur confirme le matériel affiché avant la parole de MEKA.

Un indice conserve le matériel. L’enfant peut aussi demander **Essayer autrement** quand plusieurs supports sont disponibles. Une réponse plus proche ou une étape réussie permet de continuer. En l’absence de progrès, une autre explication précède le changement. La quatrième erreur sur la réponse finale déclenche la démonstration. Lorsqu’un atelier montre un autre exemple, la démonstration revient à la question de départ. Dans la boîte de dix, les boutons « En bas » concernent seulement les mangues restantes. Le clavier du calcul concerne le total.

[Les rappels](../app/services/ci/recollection.rb) s’appuient sur une réussite antérieure du même profil, de la même matière et du même parcours. Une méthode est nommée si des gestes dans cet atelier précèdent la réussite. Une réussite sans geste peut servir à relier deux notions. Le catalogue de rapprochements est explicite et partiel. Un exercice entier sépare deux rappels. Le journal conserve les numéros des essais sources. Ils restent dans Rails.

| Matière | Outils | Exemples |
|---|---:|---|
| Mathématiques | 27 | Boîte de dix avec mangues, doigts, droite numérique, séries de calculs progressifs |
| Lecture | 11 | Écoute ralentie pour une consigne orale, images à ordonner, assemblage de syllabes |
| Pensée critique | 29 | Test d’une hypothèse, comparaison d’indices, distinction entre observation et interprétation |

[La mémoire](../app/services/ci/memory.rb) est reconstruite depuis les tentatives du profil, dans la matière et le parcours concernés. Elle conserve un bilan des 30 dernières minutes et l’historique par acquis et outil. Seul un affichage confirmé par le navigateur peut entrer dans ce bilan des outils. Les résultats après manipulation comptent davantage que ceux après simple affichage. Une erreur sans geste ne pénalise pas le support dans le mode adaptatif. Les essais consécutifs avec le même matériel conservé comptent pour une observation. Réussir ensuite un exercice différent du premier coup ou réussir un rappel ultérieur pèse encore davantage.

Les poids initiaux sont 0,25 pour une nouvelle tentative après simple affichage, 1 après manipulation, 2 pour un autre exercice et 3 pour un rappel différé. Ce sont des choix à évaluer avec des enfants. Les autres acquis de la même matière ont un poids réduit. Le classement donne périodiquement la priorité à une approche moins utilisée. Un rechargement retrouve l’atelier et son historique, sans reconstituer exactement la position de chaque objet déplacé.

Pour la famille de démonstration locale uniquement, une matière terminée donne aussi accès à la [relecture guidée](../app/services/ci/replay.rb). Les dix profils se partagent les variantes du catalogue par paires. Les copies sont traitées en révision libre, y compris celles qui proviennent des bilans. Ce parcours a sa propre mémoire. Ses erreurs volontaires ne changent ni les acquis, ni les rappels, ni le classement des aides du parcours habituel.

## Dialogue et comparaison dans la famille de démonstration

Le parcours guidé habituel demande une parole et ajoute un appel de choix en cas d’ambiguïté. Le navigateur confirme l’affichage de l’atelier avant que Rails envoie son état à MEKA. Le texte apparaît dans la bulle du cube. Le bouton d’écoute le lit avec la synthèse vocale de l’appareil. Une réponse juste en mode guidé déclenche uniquement la validation. Les épreuves d’autonomie et les bilans habituels restent sans assistance.

Pour les dix profils de démonstration ayant terminé une matière, deux boutons ouvrent les mêmes exercices avec des historiques indépendants. Chaque variante est affectée à quatre profils différents, avec des objectifs de une, deux, trois et quatre erreurs. Une tentative qui ne respecte pas son objectif reste dans le journal et l’exercice revient en fin de liste. Les objectifs sont réservés à l’interface de test.

- **Dialogue** utilise le choix natif de fonction, puis une nouvelle requête sans outils après le premier affichage. La phase de parole tient compte du matériel effectivement monté.
- **Un seul appel** demande au modèle un objet JSON contraint avec les champs `outil` et `phrase`. Les outils autorisés forment une liste fermée. La confirmation d’affichage retrouve cette première phrase sans rappeler Ollama. L’application vérifie la fonction et le texte ensemble. Elle refuse les paramètres supplémentaires, les outils inconnus et les phrases absentes ou non conformes.
- Les deux modes enregistrent les gestes confirmés dans l’ordre. Une rafale de gestes rapproche les observations et déclenche une réaction sur le dernier état. Les gestes intermédiaires sont marqués `silent`. Une réaction est un appel supplémentaire dans les deux modes. Une reprise conserve la dernière parole et signale la réinitialisation du matériel. Chaque atelier accepte jusqu’à 64 gestes après son affichage.

Dans le [journal de comparaison](http://127.0.0.1:4370/app/journal?campaign=dialogue), le panneau supérieur rapproche les essais d’un même enfant avec les mêmes code, version, numéro d’essai et réponse. Déplier une paire pour voir les deux outils et les phrases produites, le temps HTTP cumulé des appels avant la première parole et les éventuels secours. Les gestes ultérieurs et les félicitations sont exclus du calcul. Les temps varient avec la charge et ne couvrent pas l’affichage dans le navigateur. Les deux historiques peuvent mener à des listes d’outils différentes. Le panneau le signale pour chaque paire.

Les filtres du journal permettent de retrouver les [réactions aux gestes](http://127.0.0.1:4370/app/journal?campaign=dialogue&stage=gesture), les [quatrièmes erreurs](http://127.0.0.1:4370/app/journal?campaign=dialogue&errors=4) et les [réponses conjointes](http://127.0.0.1:4370/app/journal?campaign=combined). Le journal conserve le brut du modèle même quand un texte d’aide de secours a été utilisé. Les contrôles de forme et de cohérence ne prouvent pas la justesse de toutes les explications.

La commande suivante donne la couverture constatée pour le mode à deux appels sur la famille locale n° 1. Elle utilise une transaction en lecture seule. Ajouter `--strict` pour exiger les 4 032 scénarios terminés et l’absence d’appel manquant.

```sh
bin/rails runner script/audit_ci_dialogue.rb 1
```

## Registre des appels

Rails garde la correction et la progression. Le navigateur ne communique qu’avec Rails. Le tuteur envoie à Ollama le contrat pédagogique, la scène et, en cas de nouvelle tentative, l’historique de l’exercice. Aucun champ de connexion, de surnom ou de profil familial n’est transmis. Les exercices de découverte et les révisions libres font appel au tuteur, y compris les réussites. Les vérifications autonomes, bilans, rappels et réussites en révision sont corrigés dans l’application.

- `ci_attempts` contient les interactions, dont les demandes d’indice et le message préparé pour l’écran. Les champs `campaign`, `intervention` et `observations` distinguent le parcours, le choix pédagogique et les événements confirmés par le navigateur. Les derniers gestes utiles sont résumés à MEKA lors d’un nouvel essai.
- `ci_exchanges` contient le JSON envoyé avant l’appel, le corps brut reçu, le modèle, la durée HTTP, le statut, l’erreur éventuelle et le motif d’un refus.
- Une réussite du premier coup peut reprendre une réponse acceptée à une demande identique de la même famille pendant 15 secondes. Le journal indique le numéro de l’appel source. Seul cet appel est comptabilisé. Les erreurs et les demandes d’aide sont toujours envoyées séparément.
- Dans le mode à deux appels, le premier appel détermine le support. Le second génère la consigne après confirmation de l’affichage. En cas d’indisponibilité ou de réponse rejetée, Rails conserve le résultat du contrôle et choisit une aide parmi les possibilités validées. Ces vérifications ne garantissent pas la qualité pédagogique de chaque formulation.

## Relance locale

Depuis le répertoire Rails, utiliser le PostgreSQL du projet et démarrer Ollama avec le modèle `meka-primary2-3:latest` installé. Le point d’entrée local est `http://127.0.0.1:11434/api/chat`.

```sh
bin/rails db:migrate
bin/rails server -b 127.0.0.1 -p 4370 -P tmp/pids/ci_beta.pid
```

Les 46 fiches sont déjà importées dans la base de développement de cette machine. Sur une base neuve, suivre également la procédure d’import du [README](../README.md). La configuration de production exige un code d’invitation défini dans `CI_INVITATION`. Aucune mise en production n’a été effectuée.

La PWA démarre sur `/app/`. Elle inclut un manifeste, deux icônes et une page de reprise en cas de perte de connexion. Les exercices nécessitent le serveur Rails. Le service worker ne conserve ni pages de famille ni échanges dans son cache.

## Tests

```sh
PARALLEL_WORKERS=1 bin/rails test
```

La suite de tests fonctionne dans la base de test et remplace le transport Ollama par des réponses contrôlées. Les essais par clics avec Ollama sont documentés séparément pour le [parcours initial du 17 décembre](verification-ci-2026-12-17.md) et la [campagne d’erreurs du 18 décembre](verification-ateliers-ci-2026-12-18.md).
