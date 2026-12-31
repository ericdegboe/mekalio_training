[CRÉATION IA — DOUBLE-CHECK HUMAIN REQUIS]

# Quatre corrections du catalogue · pilote SFT

[Relire les quatre fiches](REVUE.html) · [Révisions et conversations](impact.json) · [Contrôle des 96 réponses](revisions.json)

**Révision candidate `pilote-4-rc1` du 29 décembre 2026.** Les quatre corrections sont prêtes pour une contre-vérification indépendante. Elles ont été réimportées dans une base Rails de test isolée. La base de développement et l’autorisation des 60 exercices d’origine restent inchangées.

## Ce que l’enfant et le tuteur voient

| Repère | Correction | Point à contrôler |
|---|---|---|
| [269 · CE1 · Fati](REVUE.html#269) | Le corrigé part des deux actions, cherche leur point commun, puis formule l’avis une seule fois. La modification concerne E02 et ses trois variantes. | [Après trois essais incorrects](captures/R-CE1-C07-E02-summary-light.png), l’enfant peut expliquer pourquoi Fati aide les plus petits. Les cinq autres corrigés de référence conservent leur démarche. |
| [290 · CE2 · Cahier](REVUE.html#290) | Le tableau porte sur le cahier de chaque enfant. Sa première colonne, « Enfant », contient les prénoms. Cette règle s’applique aux six objets et à leurs variantes. | [Le cahier trouvé](captures/CE2-CT-ENOUGHB-exercise-light.png) est jaune. L’étiquette reste inconnue. Issa et Safi restent possibles. |
| [296 · CE2 · Bateau](REVUE.html#296) | Le but et la grandeur à observer passent dans la consigne. Chaque ligne décrit un essai. Les six expériences et les exemples du cours conservent leurs choix. | [La voile et la charge](captures/CE2-CT-FACTORA-exercise-light.png) ont chacune leur colonne. Seule A maintient la charge. La ligne marquée dans le lecteur reste la même après passage au tableau. |
| [409 · CM1 · Sac](REVUE.html#409) | La méthode et les deux aides séparent les deux cas. Si la première phrase contredit le fait, on s’arrête. Si elle est juste, on vérifie la condition de la règle. | [La première erreur](captures/CM1-CT-REASONA-exercise-light.png) se situe à l’étape 1. D’autres variantes exigent d’aller jusqu’à l’étape 2. Le texte de l’exercice garde son empreinte. La leçon change d’empreinte. |

**Dans l’application.** Les deux thèmes ont été testés à 1 280 px sur le cours et la fiche dans l’admin, puis dans le cahier élève. Les 32 vues incluent un témoin Maths CE2 et la démonstration de Fati. L’affichage local des pages de référence a été contrôlé à côté des fiches. Aucune page de manuel ne figure dans les captures. Le lecteur de test assemble en mémoire les cartes et leçons candidates. Le lecteur de développement conserve ses données scellées.

## Incidence sur le lot déjà généré

Sur les 360 tentatives du pilote, 24 portent sur ces quatre codes. La tentative 275 était écartée. J’ai relu les **41 réponses du tuteur dans les 23 dialogues retenus** en recherchant les quatre défauts. Aucune réponse ne devient fausse du fait de ces modifications. Cette lecture ciblée laisse les décisions de qualité et de mémoire du pipeline à leur propre contrôle.

| Fiche | Entrée visible modifiée | Contexte privé modifié | Dialogues historiques retenus |
|---|---|---|---|
| `R-CE1-C07-E02` | Non | Corrigé | 028, 228 à 232 |
| `CE2-CT-ENOUGHB` | Tableau | Aucun | 039, 067 à 069, 274 |
| `CE2-CT-FACTORA` | Énoncé et tableau | Corrigé | 040, 276 à 280 |
| `CM1-CT-REASONA` | Non | Méthode et aides | 050, 086, 087, 318 à 320 |

**Pour la prochaine édition**, rapprocher en priorité les 11 dialogues CE2 de la nouvelle entrée. Les 12 autres gardent la même entrée visible. Conserver les traces historiques avec leurs vraies révisions. Toute sélection ou régénération ultérieure doit tenir compte des autres motifs de reprise du pipeline pour éviter les doublons. Aucun dialogue n’a été modifié, renoté ou régénéré ici.

## Intégrité et reproduction

- Les [sources candidates](../../../../audit_documentaire_meka/etape_2/correctifs/pilote_sft_4/) regroupent les quatre dossiers, le correctif des générateurs et lecteurs, les anciens manifestes compressés et les [76 réponses établies à partir des faces publiques](../../../../audit_documentaire_meka/etape_2/correctifs/pilote_sft_4/aveugle.json). Les 20 autres versions de lecture servent de témoins. Le contrôle Rails vérifie les choix, les clés et l’acceptation des 96 réponses avec le moteur réel.
- Les quatre unités totalisent 1 232 tirages contrôlés et 45 024 sondes de génération, en plus des 293 sondes de référence en Lecture. Les 54 fichiers régénérés sont reproductibles à l’octet. Les 41 726 membres des six catalogues d’origine passent la vérification SHA-256.
- [Contrôle documentaire](originalite.json) sur les 14 pages distinctes liées aux quatre unités, en mémoire, en texte brut et avec mise en page. Aucune séquence de six mots commune avec les textes ajoutés. Consultation interne uniquement. Réutilisation des sources bloquée.
- La projection simulée réunit les quatre nouvelles fiches issues du réimport et les 56 autres fiches de l’export autorisé. Les 73 unités exclues restent hors de la sélection. Le contrôle SFT des 60 exercices retrouve les 23 blocs purgés et aucune reprise de six mots avec les 270 fiches KoniBench. [Les deux empreintes de projection](impact.json) diffèrent. L’ancien manifeste ne couvre pas le nouveau contenu.
- Le réimport à blanc produit 24 brouillons sans publication ni entraînement. Sur 24 références, 18 empreintes d’exercice changent, car chaque lot de six inclut l’empreinte de son paquet source. Parmi les quatre exercices du pilote, trois changent d’empreinte. Pour le CM1, contrôler aussi le contexte du professeur.
- En développement, `PrimaryCatalogue.verify!` valide 549 unités et 3 294 exercices, dont 3 234 en `reviewed` et 60 en `approved` avec entraînement autorisé. Les 60 paires code-révision correspondent au manifeste signé d’origine. Aucune publication, aucun appel payant et aucun entraînement.

### Commandes hors ligne

Depuis la racine du projet, le premier script reproduit le lot dans un répertoire temporaire. Sans option d’écriture, il compare les fichiers au candidat. Les tests Rails utilisent la base de test.

```sh
python3 -B audit_documentaire_meka/etape_2/correctifs/pilote_sft_4/regenerer.py
(cd audit_documentaire_meka/etape_2/correctifs/pilote_sft_4 && shasum -a 256 -c SHA256SUMS)
cd meka_admin
bin/rails test test/services/meka_v2/pilot_catalogue_test.rb
python3 -B script/extract_meka_renderers.py
node --test test/javascript/catalogue_renderers_test.mjs
```

Le [test de réimport](../../../test/services/meka_v2/pilot_catalogue_test.rb) passe avec 1 021 assertions. Les sept tests JavaScript des lecteurs et l’extracteur passent aussi. La passe Chrome facultative utilise `MEKA_PILOT_4_CHROME=1` et `MEKA_PILOT_4_OUTPUT` sur un répertoire de captures existant, voisin du dossier `pg` d’une instance PostgreSQL jetable.

### Deux échecs du chantier interface à transmettre

La sélection élargie de tests Rails donne **97 réussites sur 99**. Les deux échecs se reproduisent ensemble avec les seules sources actives, sans le test ni les données candidates.

- `meka_v2_primary_test.rb:7` attend « Choix 1 » à « Choix 4 ». Le lecteur de poésie produit des repères tels que « Vers 1 et 3 ». Le contrôle en lecture seule retrouve ce comportement sur `R-CE2-C07-E03` et `E04`. Vérifier l’alignement des libellés accessibles avec l’audio, sans révéler les rimes.
- `eleve_test.rb:1038` attend l’absence du titre « Un exemple guidé » après remplacement des exemples de `R-CI-D03` par un exemple incomplet. Le lecteur utilise aussi les cartes de la leçon. Vérifier le comportement voulu avec cette autre source.

```sh
bin/rails test test/integration/meka_v2_primary_test.rb:7 test/integration/eleve_test.rb:1038
```

### Passage en service

Après contre-vérification et validation d’Éric, synchroniser les quatre unités et le lecteur scellé, rapprocher les preuves avec les nouvelles révisions, puis produire la nouvelle autorisation SFT sur la projection vérifiée. La révision candidate n’active aucune donnée à elle seule.
