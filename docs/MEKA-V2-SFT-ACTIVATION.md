[CRÉATION IA — DOUBLE-CHECK HUMAIN REQUIS]

# MEKA · Autorisation du pilote SFT

**Pilote 4 · sélection v3** · Éric a renouvelé explicitement les autorisations de `R-CE1-C07-E02`, `CE2-CT-ENOUGHB`, `CE2-CT-FACTORA` et `CM1-CT-REASONA`. La [sélection v3](../config/meka/sft_pilot_v3.json) conserve les 56 autres décisions et les 18 unités de la sonde mémoire. Cette activation ne lance aucune génération.

## Vérifier le pilote actif

Le [manifeste signé](../config/meka/sft_release.json) rattache les [preuves des quatre unités](../vendor/meka_v2/reviews/pilote_4.json) à l’[autorisation v2](../config/meka/sft_release_v2.json), aux révisions des exercices et aux empreintes des cours. Pour `CM1-CT-REASONA`, l’empreinte de l’exercice est identique et celle du cours change. La preuve et l’approbation portent sur la version 2.

La [sélection v2](../config/meka/sft_pilot_v2.json) avait renouvelé la fiche 032 en [CE2-5.2](../vendor/meka_v2/reviews/ce2_5_2.json). La [revue initiale des 78 exercices](../../docs/selection_sft_pilote_v1/index.html) documente la [sélection v1](../config/meka/sft_pilot_v1.json) et l’[autorisation initiale](../config/meka/sft_release_v1.json).

Depuis `meka_admin/`, cette commande compare le manifeste aux droits en base, aux révisions, aux preuves, à la projection et aux 472 titres référencés. Elle refuse un lot partiellement autorisé.

```sh
PGOPTIONS='-c default_transaction_read_only=on' bin/rails meka_v2:sft:preview
```

| Fichier ou contrôle | SHA-256 |
| --- | --- |
| Sélection v3 | `5b37c32632f30832dfc3fb79cde54ea1132546abde3ed2253759aa591610f782` |
| Autorisation v3 | `24602063d0a9265d8cebd17c6e3bc8cb117dff7c3c9a27443d3b4d0ee6c766a1` |
| Projection des 60 exercices | `b9d7cb567030b2a0c796b844546b39ba34a64987cec1fd78335e90436c53ab17` |

La [politique](../app/services/meka_v2/training_policy.rb) exclut 55 unités, les 18 unités de la sonde avec toutes leurs variantes, ainsi que `M-CE1-M02-ROUTE1` et `M-CM2-P08-TERRAIN2`. Cette protection doit aussi être appliquée à la lecture des données par Python. Consulter [les points ouverts du pipeline](../../docs/selection_sft_pilote_v1/AUDIT_SFT.md) avant toute génération.

## Première activation sur une base sans autorisation

Les étapes suivantes concernent un lot sans manifeste signé ni empreinte d’autorisation épinglée. Pour le pilote actif, utiliser uniquement le contrôle ci-dessus.

Depuis `meka_admin/`, utiliser un administrateur local actif. Renseigner `ADMIN_ID`, `REASON` et `AUTHORIZATION` avec l’identifiant de l’administrateur, son motif pédagogique et la référence explicite à l’accord écrit d’Éric. Ne pas saisir de secret ni de donnée d’enfant. Les deux textes sont conservés dans le manifeste. Vérifier que l’environnement employé est celui prévu pour la décision.

1. **Contrôler** la proposition. La prévisualisation examine les preuves, les corrections, la projection de la matière, les unités distinctes et les totaux de décontamination. Elle n’écrit rien dans les tables.

```sh
bin/rails meka_v2:sft:preview
```

   Les résultats attendus incluent 270 scénarios de référence, zéro reprise de six mots, 8 unités purgées, 21 blocs `review` et 2 blocs `memory_recall` retirés. Le graphe filtré conserve 1 439 relations et 177 passerelles. Les 60 fiches et la réserve sont liées à la spécification v1.2.

2. **Signer le fichier local**. Renseigner explicitement l’empreinte de la proposition relue. La tâche crée une seule fois `config/meka/sft_release.json` avec des permissions privées, sans approuver un exercice. La signature HMAC-SHA-256 utilise une clé dérivée par Rails. Elle atteste l’intégrité du document dans cet environnement. L’accord d’Éric reste une décision humaine distincte.

```sh
SELECTION_SHA256=5b37c32632f30832dfc3fb79cde54ea1132546abde3ed2253759aa591610f782 bin/rails meka_v2:sft:prepare
shasum -a 256 config/meka/sft_release.json
```

3. **Épingler l’autorisation**. Comparer le fichier à l’accord, vérifier la concordance des deux empreintes obtenues à l’étape 2, puis inscrire cette nouvelle empreinte dans `MekaV2::TrainingPolicy::MANIFEST_SHA256`. Recharger les processus Rails. Définir `MANIFEST_SHA256` dans l’environnement de la commande avec cette même empreinte. Le code vérifie le fichier, sa signature, sa version, son environnement, la sélection et l’administrateur.

4. **Appliquer la décision avec le même administrateur**. Les écritures sont atomiques. Le [service](../app/services/meka_v2/sft_release.rb) revérifie les 78 révisions et les preuves, contrôle le graphe et la projection, enregistre chaque approbation nominative, puis active le droit SFT sur les seules révisions autorisées. Un écart ou un échec de `PrimaryCatalogue.verify!` annule la transaction entière.

```sh
bin/rails meka_v2:sft:activate
bin/rails runner 'p Exercise.group(:status, :training_allowed, :publication_allowed).count; p MekaV2::PrimaryCatalogue.verify![:exercises]'
```

Avec l’état initial contrôlé, le résultat attendu est **60 approuvés et autorisés**, **3 234 relus sans droit**, **0 publication**, **3 294 exercices vérifiés**. Les 108 références des unités de la sonde sont exclues. Cette procédure ne lance aucune génération.

## Si une fiche change

Une modification de contenu par le modèle Rails ou l’éditeur rétablit le statut `draft`, révoque les droits et supprime la décision antérieure sur l’exercice concerné. La sélection ne s’adapte jamais silencieusement. Un lot périmé doit être relu et sa nouvelle version approuvée. Si le fichier signé a été modifié ou disparaît, la politique refuse sa validation. Les booléens SQL déjà enregistrés ne suffisent donc pas pour autoriser un export indépendant.

Les [tests de régression](../test/services/meka_v2/sft_release_test.rb) sont limités à `meka_v2_test`. Le fichier signé des tests est temporaire.
