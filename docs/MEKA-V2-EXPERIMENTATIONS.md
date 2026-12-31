# MEKA V2 · Registre des expérimentations

[Ouvrir le registre local](http://127.0.0.1:3001/admin/experiments) · [Référence MEKA v0](../../experiments/hypotheses/H000/findings.md) · [Résultats de H001](../../experiments/hypotheses/H001/findings.md)

## Comment travailler par hypothèse

1. Dans **Expérimentations → Nouvelle hypothèse**, noter le changement testé, la référence, les conditions constantes, les cas à évaluer, la mesure principale, son seuil et les risques à surveiller. Enregistrer les plafonds autorisés. La fiche apparaît en base et sur disque, avec le même code.
2. Avant le premier essai, enregistrer son démarrage avec `research:start`. Cette commande fige le protocole. Elle ne déclenche aucun appel, aucune dépense et aucun calcul. Le programme d’exécution reste responsable des autorisations et des plafonds.
3. Python ou Colab livrent un dossier séparé avec les résultats. Rails en vérifie les empreintes et importe les fichiers. Une exécution interrompue conserve son coût et ses résultats partiels. Une reprise distincte reçoit un autre code.
4. Pour un nouveau dataset, importer le lot en brouillon et regarder les deux répartitions dans **Datasets**. Examiner les trajectoires App, le nombre de tours, les matières et la mémoire. Figer la version retenue. Une variante reçoit un nouveau code et peut reprendre les mêmes conversations.
5. Lorsque les exécutions sont terminées, utiliser **Conclure**. Consigner ce qu’on a observé, les limites, la décision et la question suivante. Le protocole et la conclusion deviennent consultables en lecture seule.

## Ce qui a été importé le 30 décembre 2026

**H000 et H001 ont été reconstituées après les essais.** Aucun seuil préalable n’a été inventé. L’absence d’un plafond historique renseigné signifie que le montant n’a pas été reconstitué. Les coûts enregistrés sont historiques.

| Fiche | Exécutions | Lecture |
|---|---|---|
| H000 | RUN-001 et RUN-002 | 344 conversations traitées sur 360 prévues, puis 24 parcours sur Rails. Sur les 368 traces, 363 ont été admises et 5 rejetées. Les cinq rejets gardent le motif et les éléments disponibles. Le dialogue public complet manque dans les exports d’origine. |
| H000 | RUN-003 | Les 208 anciennes conversations App restent hors du lot. Le dataset figé contient 135 dialogues Chat, 20 App et 23 décisions. Le LoRA retenu correspond au pas 39. |
| H000 | RUN-004 | Sur `dev_30`, Gemma passe de 34,70 % à 42,96 % avec l’adaptateur. L’intervalle exploratoire de l’écart comprend zéro. Cette évaluation distincte reste séparée des deux campagnes KoniBench existantes. |
| H001 | RUN-005 et RUN-006 | Même adaptateur. Le format B réduit les alertes de 14 à 5 sur 51 cas fixes et les copies de 37/54 à 4/33 sur les huit séances problématiques. Le périmètre ciblé ne constitue pas un nouveau score officiel. |

| Lot | Unités | Dialogues | Décisions | Exemples | Jetons cibles |
|---|---:|---:|---:|---:|---:|
| Entraînement | 54 | 137 | 19 | 156 | 12 054 |
| Validation | 6 | 18 | 4 | 22 | 1 454 |

**Point de vigilance.** Les cinq guidages sur réponse partielle comprennent quatre tours avec mémoire et un sans mémoire (`APP24-P50-APP`). Le sixième tour partiel déclenche la démonstration. Aucun exemple ne contient deux guidages partiels consécutifs. Les quatre dialogues App de validation se terminent au deuxième tour. Pour le mode Chat, la trajectoire reste « non renseigné » quand les messages ne contiennent aucun état déterministe.

## Ouverture de H002 · 30 décembre 2026

[Fiche locale](http://127.0.0.1:3001/admin/experiments/hypotheses/3) · [Protocole](../../experiments/hypotheses/H002/README.md) · [Plan de travail](../../experiments/hypotheses/H002/plan.json)

H002 est un brouillon sans exécution. Le budget enregistré est nul. Le plan décrit 30 dialogues envisagés sur 29 révisions autorisées. P11 est commun aux deux modes et reste en validation. Le contrôle des autorisations, des unités, des formats et des seuils a été effectué sur les sources. Les profils de Sol, le rendu réel des dialogues et les longueurs tokenisées restent à éprouver hors ligne avant toute demande de budget.

| Mode | Entraînement | Validation | 3 tours ou plus | Démonstrations |
|---|---:|---:|---:|---:|
| Chat B | 14 | 4 | 14 | 3 |
| App C, dont 6 avec mémoire | 9 | 3 | 10 | 3 |
| Total visé | 23 | 7 | 24 | 6 |

**Contrôle technique hors ligne.** Les 12 trajectoires App sont réalisables dans `script/app_sft.rb` avec saisies et voix fictives, en conservant le support. P29 et P60 passent par deux réponses partielles consécutives avant la réussite. P35 et P44 restent à deux tours. P06, P44 et P38 déclenchent la démonstration visuelle. Pour P22, les deux tentatives App précédentes ont été refusées. Vérifier le calendrier et la justification orale lors de la génération. Les 10 séances de mesure couvrent 5 exercices en deux modes. Elles permettent une comparaison exploratoire. Le mini-lot seul ne suffit pas pour conclure sur l’effet du LoRA.

Pour les futurs exports Chat, utiliser `single_turn` (sans historique), `A` (historique intégré) et `B` (échanges successifs). Le rendu `C` d’App conserve les messages successifs et dédoublonne l’historique. Les décisions restent séparées. Sur v0, le filtre identifie 77 mono-tours sans historique et 18 avec historique intégré. La valeur originale `A` est conservée en base et sur disque dans les 95 cas. Les motifs des cinq rejets sont résumés dans la liste et consultables en détail sur chaque fiche.

## H003 · Comparer les élèves et les juges · 30 décembre 2026

[Fiche locale](http://127.0.0.1:3001/admin/experiments/hypotheses/4) · [Protocole](../../experiments/hypotheses/H003/README.md) · [Plan partagé avec Python](../../experiments/hypotheses/H003/plan.json)

Le [diagnostic H003](../../sft_v2/runs/h003_v1/run_summary.json) est terminé sur disque. Sa fiche reste en brouillon, avec 3,50 $ autorisés pour ce seul essai et zéro unité Colab. Ne pas le relancer. Les exécutions H002 et H003 restent à rapprocher du registre. Mistral 5 Flash a assuré le tutorat et les deux juges ont examiné séparément les mêmes dialogues anonymisés. Astra reste le juge officiel de KoniBench.

| Mode | Exercices | Avec Sol élève | Avec Luna élève | Jugements de dialogues prévus |
|---|---:|---:|---:|---:|
| Chat B | 15 | 15 | 15 | 60 |
| App C sans mémoire | 3 | 3 | 3 | 12 |
| App C avec mémoire | 2 | 2 | 2 | 8 |
| Total | 20 | 20 | 20 | 80 |

**Sélection.** Sur les 60 révisions autorisées, écarter les unités de la liste des 80, de la vague D et de l’inventaire des 609 signalements. Les 20 restantes et leurs variantes sont inchangées dans le [relevé RC4](../../docs/validation_catalogue/coeur_609_rc4/controles/impact_78.csv). Elles couvrent les six classes avec 11 exercices de maths, 8 de lecture et un seul de pensée critique. Conserver la répartition v0, dont P38 et P58 en validation. Ces étiquettes indiquent la provenance des exercices. Les dialogues H003 restent hors entraînement.

**Contrôle du départ.** Les 15 réponses Chat communes ont été vérifiées par le correcteur déterministe, dont P33 avec la quantité juste et l’unité erronée. Dans ce mode, l’élève est évalué après la première aide. Les cinq paires d’écrans initiaux App sont identiques avec le vrai moteur Rails. P18 et P38 emploient la même forme de mémoire locale, sans rappel externe du titre de R-CP2-T01 pour P18. Le premier geste App reste libre. Les contenus visibles et les départs ont été vérifiés contre les 270 fiches. Aucune reprise de six mots détectée. Quatre unités apparaissent aussi dans le développement et dix dans le test vu. Aucune unité réservée ne figure dans H003.

**Lecture des résultats.** Les neuf témoins H002 proviennent du fichier local indiqué dans le plan, hors du registre. Son empreinte est à vérifier avant lecture. Les sept admissions et les deux rejets historiques ont déjà subi une sélection. Les traiter comme des cas de calibration et revoir la clôture de P31 d’après les erreurs observées. Garder les verdicts antérieurs et les identifiants de rôles hors des messages aux juges. Les quatre pièges synthétiques restent séparés. Mesurer l’accord sur les mêmes premières tentatives complètes, les erreurs critiques et le coût par dialogue exploitable après arbitrage. Le seuil proposé de 36 accords sur 40 ne suffit pas à valider Sol. Présenter les résultats par élève pour repérer un éventuel biais quand Sol évalue une séance où il jouait l’enfant.

## H004 · Qualité et coût des dialogues · 30 décembre 2026

[Fiche locale](http://127.0.0.1:3001/admin/experiments/hypotheses/5) · [Exécution](http://127.0.0.1:3001/admin/experiments/runs/7) · [Plan exécuté](../../experiments/hypotheses/H004/plan.json) · [Enseignements](../../experiments/hypotheses/H004/findings.md) · [Manifeste](../../experiments/hypotheses/H004/runs/RUN-H004-01/manifest.json)

**Clôture du diagnostic.** H004 et RUN-H004-01 sont terminées. Le verdict « Indécise » reflète les limites de l’expérience. Les 181 appels historiques totalisent 1,089043 $ sur 1,60 $, dont 0,022333 $ estimés pour 36 appels Luna. Aucune unité Colab. La clôture a utilisé uniquement les traces existantes. L’autorisation du [plan](../../experiments/hypotheses/H004/plan.json) est historique. Elle ne permet aucune nouvelle dépense.

| Volet | Appels | Coût historique | Résultat et portée |
|---|---:|---:|---|
| A · Sol juge | 106 | 1,043990 $ | 40 dialogues H003, 9 témoins et 4 pièges par effort. Après clarification de G2, accord avec Astra de 36/40 en high et 37/40 en medium. Sur les 28 séances clôturées, 24 et 25 accords. |
| B · Luna élève | 55 | 0,032362 $ | 13 réussites sur 15 en Chat. Deux clôtures manquées pour une permise, aucune fausse clôture. Le coût inclut la réponse technique refusée sur P27 et sa reprise. |
| C · App hybride | 20 | 0,012691 $ | Quatre guidages et une réussite immédiate. Trois gestes valides, un maintien et trois changements de support. Aucun seuil de démonstration atteint. |

**Décision.** Sol medium reste candidat à la distillation. Astra reste juge officiel de KoniBench. Aucun arbitrage humain documenté pour les [cinq désaccords anonymisés](../../experiments/hypotheses/H004/runs/RUN-H004-01/h004_a_blind_disagreements.json) ou un échantillon d’accords. Le coût par dialogue utile reste inconnu. Les 20 nouveaux dialogues B et C n’ont pas été jugés par Sol medium. Aucune trace H004 n’entre dans le dataset. Les résultats par élève, par mode et par partition restent consultables dans les [mesures](../../experiments/hypotheses/H004/runs/RUN-H004-01/run_summary.json).

**Restauration privée.** Le [dossier du diagnostic](../../experiments/hypotheses/H004/runs/RUN-H004-01/) conserve huit fichiers JSON et JSONL originaux. Les 11 entrées épinglées dans le plan se retrouvent dans le registre. Deux y étaient déjà, le plan H003 et l’export H000. Les neuf autres sont dans `sources.zip` avec le cache SQLite d’origine et une copie du code disponible à la clôture. Les chemins internes sont relatifs à la racine du projet. Examiner les copies dans un dossier isolé. Garder les autorisations historiques et les traces privées hors de l’environnement actif. Les originaux de [h004_v1](../../sft_v2/runs/h004_v1/) restent intacts.

## Les cinq tables et les fichiers

- `research_hypotheses` garde le protocole, les plafonds et les conclusions. Chaque dossier `hypotheses/H…/` contient le JSON, la fiche lisible et, après clôture, les enseignements.
- `research_runs` relie distillation, entraînement, évaluation ou diagnostic aux artefacts sous `hypotheses/H…/runs/…/`. Le champ `source_model_run_id` pointe vers l’entraînement source. Les poids et le notebook restent sous `models/`. Les coûts API sont en millionièmes de dollar. Les crédits Colab restent séparés.
- `sft_conversations` conserve le dialogue, sa trace, la décision du juge, la révision de l’exercice et l’empreinte du contexte professeur. La clé est le couple exécution et identifiant de conversation. Le catalogue utilise une empreinte de révision. Un import historique ne donne aucun droit d’entraînement.
- `sft_datasets` conserve le manifeste, la couverture et les alertes par lot. Les JSONL, le ZIP vérifié par Colab et l’avis global restent sous `datasets/MEKA-SFT-v0/`.
- `sft_dataset_items` rattache chaque exemple à sa source avec son format, son type, ses compteurs et son empreinte. Seul un rendu différent nécessite une copie de texte en base. Aucun des 178 exemples v0 n’en nécessite.

## Commandes depuis meka_admin

Le dossier privé `../experiments/` contient aussi les traces professeur. Le conserver hors du répertoire web et des partages publics. Le fichier `SHA256SUMS` contrôle l’intégrité. Comparer son empreinte à une référence obtenue séparément avant de restaurer une copie externe. Copier une archive avec `research:export`, puis importer depuis ce nouveau dossier. Le transfert en production requiert une décision distincte.

```sh
PGOPTIONS='-c default_transaction_read_only=on' bin/rails research:verify
MEKA_V0_ARCHIVE=../experiments RAILS_ENV=test bin/rails test test/services/research/registry_test.rb test/integration/research_test.rb test/integration/research_rejections_test.rb
```

Le test optionnel accepte la photographie H000 et H001 puis les versions suivantes jusqu’à la clôture de H004. Il vérifie le montant, le plan, les deux états de clôture et l’absence d’ajout aux données SFT. Il importe deux fois, exporte, restaure depuis la copie dans un dossier vide et compare les index. Les écritures du test sont annulées. Pour le rejouer après d’autres expériences, fournir la copie initiale ou le paquet v0 reconstruit.

```sh
bin/rails research:export DIR="$NEW_PRIVATE_DIRECTORY"
bin/rails research:import DIR="$VERIFIED_INCOMING_DIRECTORY"
bin/rails research:start HYPOTHESIS="$HYPOTHESIS" CODE="$RUN" KIND="$KIND" TITLE="$TITLE"
bin/rails research:freeze DATASET="$DATASET"
```

Pour l’entraînement, joindre `DATASET` à la commande de démarrage. Pour un diagnostic ou une évaluation sur un adaptateur existant, joindre `SOURCE` avec le code de l’entraînement. Les types acceptés sont `distillation`, `training`, `evaluation` et `diagnostic`. Renvoyer le manifeste du démarrage complété avec l’état final, les mesures et les fichiers associés dans la même arborescence relative. Le paquet entrant contient son propre `SHA256SUMS`. L’import ne lance aucun script contenu dans ce paquet.

Pour reconstruire localement le paquet historique depuis les sources du projet, utiliser `python3 -B script/prepare_research_v0.py --output "$EMPTY_DIRECTORY"`. La restauration depuis un export complet ne nécessite pas ces sources. Rejouer un calcul exige en outre les programmes, la base de modèle et les ressources correspondantes.

### Repères de contre-vérification

- Index des 78 fichiers après clôture de H004 · `270277b9b067edf563a0ad78e8610d12caef7dcd0a479c0397ccb2248e3370ed`. Manifeste final · `a4a9e8404daaedc18864e283d49889ba3017faf64fef46360c65936ab6eb5823`.
- Index des 68 fichiers avant clôture · `45d479da56ddaccd72b863920c56b32587719b413e627269d5c5e778df73905b`. Plan autorisé et exécuté · `cc4f82fe10d7efe901fc00baee57028eeb0addf12e8b2b18821bdee4df4ed059`. [Sauvegarde avant clôture](../../sauvegardes/avant-cloture-h004-20261230/CONTROLE.md).
- Index des 67 fichiers à l’ouverture de H004 · `e704e92abb0729fd376c188d777b0ca1b3b03466a01595a175ac9171905d5f06`. Plan initial H004 hors ligne · `ebce5de6329ff70b2727324c20942df184b0d2ba69938b09e4d50a844e9bf0ee`. [Sauvegarde avant H004](../../sauvegardes/avant-h004-20261230/SHA256SUMS).

- Index des 64 fichiers à l’ouverture de H003 · `b8f33c6719feb901a66c05a3318e905691fa005b2a0438a5a752a31863e89fdd`. Plan H003 · `066ec3992b1666729d8613fe1ec9fd074c25292322677c044490298e2320e949`. [Sauvegarde avant H003](../../sauvegardes/avant-h003-20261230/SHA256SUMS).
- Index des 61 fichiers à l’ouverture de H002 · `d6b8eec6e6ae4dc3d20d1b92b80eb1d7e6905acb8b773249c4b135eddac0a2f5`. [Sauvegarde avant H002](../../sauvegardes/avant-h002-20261230/SHA256SUMS).

- Index des 58 fichiers à la mise en service · `3f2885c861db94206f04ecf9f31bf522eaecc85b7b169b7d5a80c7c203297078`. Cette empreinte évolue dès qu’une fiche est ajoutée ou mise à jour.
- Adaptateur v0 · `fd4bdb5c1f7af5a27bf5d29dde1b0fc5b443db66c541bc024178f5e2f26a73ff`.
- [Sauvegarde avant migration](../../sauvegardes/avant-experiences-v0-h001-20261230/SHA256SUMS) · base de développement, inventaire, schéma et état de référence.
