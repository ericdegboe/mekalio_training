[CRÉATION IA — DOUBLE-CHECK HUMAIN REQUIS]

# MEKA · Autorisation du pilote SFT

**État à la livraison du 28 décembre 2026** — sélection proposée. Aucun exercice approuvé pour le SFT. Aucun manifeste d’autorisation créé en développement. Les 60 révisions proposées et les 18 références de la sonde sont au statut `reviewed`.

## Ce qu’Éric doit valider

Consulter la [revue des 78 exercices](../../docs/selection_sft_pilote_v1/index.html). Les avis du navigateur servent à la discussion. L’administrateur doit disposer de l’accord écrit d’Éric couvrant les 60 révisions exactes, l’autorisation d’entraînement et la réservation des 18 unités mémoire. Un accord sur la sélection seule ne vaut pas ouverture de l’entraînement.

Le fichier [sft_pilot_v1.json](../config/meka/sft_pilot_v1.json) fixe les 60 couples code–révision et les 18 couples unité–exercice avec leur révision. Son SHA-256 est `3a742990750a3d44f13d3d0ef75f80c9a87667a2ba8b345ff7d4307a2f9c49c4`. C’est l’empreinte de la **proposition**. La valeur de `MANIFEST_SHA256` reste `nil` jusqu’à l’émission et au contrôle du manifeste signé.

La [politique](../app/services/meka_v2/training_policy.rb) exclut 55 unités, les 18 unités de la sonde avec toutes leurs variantes, ainsi que `M-CE1-M02-ROUTE1` et `M-CM2-P08-TERRAIN2`. Cette protection doit aussi être appliquée à la lecture des données par Python. Consulter [les points ouverts du pipeline](../../docs/selection_sft_pilote_v1/AUDIT_SFT.md) avant toute génération.

## Après accord écrit uniquement

Depuis `meka_admin/`, utiliser un administrateur local actif. Renseigner `ADMIN_ID`, `REASON` et `AUTHORIZATION` avec l’identifiant de l’administrateur, son motif pédagogique et la référence explicite à l’accord écrit d’Éric. Ne pas saisir de secret ni de donnée d’enfant. Les deux textes sont conservés dans le manifeste. Vérifier que l’environnement employé est celui prévu pour la décision.

1. **Contrôler** la proposition. La prévisualisation examine les preuves, les corrections, la projection de la matière, les unités distinctes et les totaux de décontamination. Elle n’écrit rien dans les tables.

```sh
bin/rails meka_v2:sft:preview
```

   Les résultats attendus incluent 270 scénarios de référence, zéro reprise de six mots, 8 unités purgées, 21 blocs `review` et 2 blocs `memory_recall` retirés. Le graphe filtré conserve 1 439 relations et 177 passerelles. Les 60 fiches et la réserve sont liées à la spécification v1.2.

2. **Signer le fichier local**. Renseigner explicitement l’empreinte de la proposition relue. La tâche crée une seule fois `config/meka/sft_release.json` avec des permissions privées, sans approuver un exercice. La signature HMAC-SHA-256 utilise une clé dérivée par Rails. Elle atteste l’intégrité du document dans cet environnement. L’accord d’Éric reste une décision humaine distincte.

```sh
SELECTION_SHA256=3a742990750a3d44f13d3d0ef75f80c9a87667a2ba8b345ff7d4307a2f9c49c4 bin/rails meka_v2:sft:prepare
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

Les [tests de régression](../test/services/meka_v2/sft_release_test.rb) sont limités à `meka_v2_test`. Le fichier signé des tests est temporaire. La base de développement n’a fait l’objet que de lectures sous `default_transaction_read_only=on` pendant cette mission.
