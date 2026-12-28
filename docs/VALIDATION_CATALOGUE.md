# Relecture des exercices MEKA Primary

[CRÉATION IA — DOUBLE-CHECK HUMAIN REQUIS]

Dans **Catalogue → Validations**, `/admin/catalogue/validations` distingue les statuts enregistrés, les relectures proposées et les autorisations d’entraînement. Les compteurs ouvrent la liste filtrée. Sur chaque fiche, le justificatif indique la preuve, les révisions et les éventuelles réserves. La page est en lecture seule.

## Contrôles de l’édition corrigée

Depuis `meka_admin`, vérifier le lecteur et simuler la consolidation en lecture seule.

```sh
python3 -B script/extract_meka_renderers.py
PGOPTIONS='-c default_transaction_read_only=on' bin/rails meka_v2:reviews
```

| Preuve de la révision courante | Exercices | Cartes |
| --- | ---: | ---: |
| Réponse de référence historique | 3 126 | 3 126 |
| Relecture à l’aveugle | 151 | 604 |
| Arbitrage | 2 | 8 |
| Contre-vérification après correction | 15 | 60 |
| **Total** | **3 294** | **3 798** |

Pour un import neuf, la simulation propose 3 294 passages à `reviewed`. Après consolidation, elle doit proposer zéro changement. Dans les deux cas, les 37 996 sondes doivent passer et les listes `stale` et `needs_review` rester vides. Les 549 cours et les 549 unités gardent leur statut propre.

## Origine des preuves

- Le [registre historique](../vendor/meka_v2/reviews/gemini_references_v1.json) rassemble les réponses de référence de Gemini issues de 65 fichiers. Il conserve les origines, leurs SHA-256, les identifiants et les révisions. Le niveau `pedagogy_and_language` reste `pending` pour ces 3 126 réponses.
- Le [lot des 168 exercices](../../docs/validation_catalogue/gemini_168_v1/RAPPORT_VALIDATION.md) couvre une référence et trois variantes par exercice. Les 15 exercices corrigés font partie de ces 168. Chaque carte compte une seule fois.
- Pour le [correctif](../../docs/validation_catalogue/gemini_15_correctif_v1/RAPPORT_VALIDATION.md), Gemini a fourni l’auto-vérification. Le [registre de rapprochement](../vendor/meka_v2/reviews/rapprochement_15_v1.json) associe la révision Rails antérieure à la nouvelle révision source et à la révision Rails synchronisée. Le justificatif distingue l’auteur et la contre-vérification d’Astra. [ReviewEvidence](../app/services/meka_v2/review_evidence.rb) vérifie les lots, les réponses et les identifiants.

Les 9 unités concernées totalisent 54 références et 398 sondes. Sur les 15 exercices corrigés, 14 références ont changé d’empreinte Rails. Pour `R-CM2-C07-E06`, seule une variante a changé. Sur les 39 voisins, 34 ont changé d’empreinte à cause du lot commun. Pour ces 34 cas, le rapprochement contrôle l’identité de la référence et des trois variantes après retrait des métadonnées techniques de lot et de génération. Les cinq autres conservent leur preuve initiale.

## Lecteur de pensée critique CE2

L’aperçu scellé pris isolément omet 168 cartes des unités actuelles. [L’extracteur](../script/extract_meka_renderers.py) prend les identifiants des 14 unités et retrouve les 84 références et 252 variantes dans les deux lots scellés `blind_review_ce2.json` et `blind_review_ce1_cm2_v2.json`. Il vérifie l’empreinte de chaque contenu et compare le résultat avec [l’édition locale du lecteur](../vendor/meka_v2/ce2/). Les fichiers sources restent intacts. L’option `--write` régénère les fichiers locaux à partir de ces sources. Rails vérifie leurs empreintes avant de les utiliser.

## Décisions et droits

- `draft` signifie brouillon. Une preuve à revoir laisse l’exercice à ce stade. Une révision sans preuve concordante figure dans `stale`.
- `reviewed` signifie relu selon les preuves disponibles. L’opération `meka_v2:apply_reviews`, réservée à une décision explicite, exige un `ADMIN_ID` actif et le `REVIEW_SHA256` de la simulation. Elle reprend les contrôles sous verrou dans une transaction. Une empreinte périmée annule l’opération. Le justificatif est inscrit dans `review_levels` avec l’auteur de l’enregistrement, la date et l’empreinte du contenu. Une répétition à l’identique ne réécrit rien.
- `approved` exige une décision pédagogique individuelle sur un exercice relu. `archived` retire un exercice relu ou approuvé des sélections de l’élève et verrouille l’édition. La tâche `meka_v2:review_decision` vérifie `ADMIN_ID`, `EXERCISE`, `REVISION`, `STATUS` et `REASON`. Une modification de contenu invalide la relecture et l’approbation, incrémente la version et révoque les droits.
- Les 54 unités réservées de KoniBench et `R-CP2-F04` excluent 330 exercices de l’entraînement. Sur les 2 964 références restantes, la sélection du pilote en réserve 108 pour la sonde mémoire et en écarte deux pour chevauchement avec KoniBench.
- La [procédure du pilote SFT](MEKA-V2-SFT-ACTIVATION.md) permet une décision sur 60 révisions précises après accord écrit d’Éric. Une sélection seule ne confère aucun droit. Le statut des scénarios KoniBench ne change pas.

Les [tests d’intégration](../test/integration/catalogue_reviews_test.rb) exercent les écritures uniquement sur la base de test. Le [contrôle Chrome](../test/system/primary_catalogue_test.rb) couvre la page, les filtres et les justificatifs dans les deux thèmes.
