[CRÉATION IA — DOUBLE-CHECK HUMAIN REQUIS]

# Maths CI V2-2 · Relecture du 21 décembre 2026

**Les quatre cours et les 24 fiches sont prêts pour la contre-vérification.** Dans [SEEK1](http://127.0.0.1:3001/admin/catalogue/exercises/175), la question du récit est dans la scène. Sous le dessin, la consigne « Sans calculer… » indique ce que l’enfant doit choisir. Sur les six fiches P01, elle provient de `public.instruction` dans `v2_batch.json`.

| Cours dans l’admin | Paire 1 | Paire 2 | Paire 3 |
| --- | --- | --- | --- |
| [N01 · Autant ou non](http://127.0.0.1:3001/admin/catalogue/units/550#cours) | [DUOS](http://127.0.0.1:3001/admin/catalogue/exercises/121) · [JEU](http://127.0.0.1:3001/admin/catalogue/exercises/122) | [CARTON](http://127.0.0.1:3001/admin/catalogue/exercises/123) · [TAPIS](http://127.0.0.1:3001/admin/catalogue/exercises/124) | [PLUS](http://127.0.0.1:3001/admin/catalogue/exercises/125) · [MOINS](http://127.0.0.1:3001/admin/catalogue/exercises/126) |
| [N05 · Ordre jusqu’à dix](http://127.0.0.1:3001/admin/catalogue/units/554#cours) | [FILETS](http://127.0.0.1:3001/admin/catalogue/exercises/145) · [GRAINS](http://127.0.0.1:3001/admin/catalogue/exercises/146) | [ECHELLE](http://127.0.0.1:3001/admin/catalogue/exercises/147) · [MARCHE](http://127.0.0.1:3001/admin/catalogue/exercises/148) | [PISTE](http://127.0.0.1:3001/admin/catalogue/exercises/149) · [BANDE](http://127.0.0.1:3001/admin/catalogue/exercises/150) |
| [P01 · Ce que l’on cherche](http://127.0.0.1:3001/admin/catalogue/units/566#cours) | [SEEK1](http://127.0.0.1:3001/admin/catalogue/exercises/175) · [SEEK2](http://127.0.0.1:3001/admin/catalogue/exercises/176) | [FIND1](http://127.0.0.1:3001/admin/catalogue/exercises/177) · [FIND2](http://127.0.0.1:3001/admin/catalogue/exercises/178) | [PICK1](http://127.0.0.1:3001/admin/catalogue/exercises/179) · [PICK2](http://127.0.0.1:3001/admin/catalogue/exercises/180) |
| [P05 · Écart entre deux groupes](http://127.0.0.1:3001/admin/catalogue/units/570#cours) | [LOOSE1](http://127.0.0.1:3001/admin/catalogue/exercises/199) · [LOOSE2](http://127.0.0.1:3001/admin/catalogue/exercises/200) | [LONGER1](http://127.0.0.1:3001/admin/catalogue/exercises/201) · [LONGER2](http://127.0.0.1:3001/admin/catalogue/exercises/202) | [EQUALIZE1](http://127.0.0.1:3001/admin/catalogue/exercises/203) · [EQUALIZE2](http://127.0.0.1:3001/admin/catalogue/exercises/204) |

## À regarder en premier

- **N01** · Dans DUOS, quatre bols occupent moins de place que trois cuillères. Relier les objets dans les deux sens, annuler un trait et repérer l’objet seul.
- **N05** · Dans FILETS et GRAINS, lire de gauche à droite et poser le signe au centre. Ranger les quatre cartes, puis compléter la bande en vérifiant les voisins de 1 et de 9.
- **P01** · Dans FIND, distinguer ce qu’on connaît de ce qu’on cherche. Dans PICK, montrer les deux paniers utiles parmi les quatre, sans additionner.
- **P05** · Dans LONGER, associer la lettre de la rangée au nombre d’objets sans partenaire. Dans EQUALIZE, compter les paires et les places en pointillés.

Le [lecteur autonome](../../audit_documentaire_meka/etape_2/catalogue_maths/index.html#M-CI-N01/tasks/1/1) et Rails partagent le même rendu. Pour le [test des trois secondes](../../docs/MEKA-V2-standard-clarte-exemples.md), demander à l’enfant de montrer ce qu’il doit faire, sans lui souffler la réponse. Cette validation humaine reste ouverte.

## Contre-vérification indépendante par Gemini

1. Depuis `audit_documentaire_meka/etape_2/catalogue_maths/`, produire les seules questions, puis figer leur empreinte.

   ```sh
   work=$(mktemp -d)
   python3 -B tools/check_blind.py --scope V2-2 --questions > "$work/questions.jsonl"
   shasum -a 256 "$work/questions.jsonl" > "$work/questions.sha256"
   ```

2. Confier **uniquement** `questions.jsonl` à Gemini. Demander un objet JSON pour les 96 fiches anonymes, indexé par identifiant de fiche puis de champ. Renvoyer un entier pour `entier`, le libellé exact pour `choix` et une liste ordonnée de chaînes pour `ordre`. Garder les observations pédagogiques à part.
3. Enregistrer les réponses indépendantes dans `$work/gemini.json`. Figer leur empreinte avant d’ouvrir tout corrigé. Comparer ensuite les 120 champs. Conserver chaque écart pour la revue.

   ```sh
   shasum -a 256 "$work/gemini.json" > "$work/gemini.sha256"
   shasum -a 256 -c "$work/questions.sha256" "$work/gemini.sha256" &&
     python3 -B tools/check_blind.py --scope V2-2 --compare < "$work/gemini.json"
   ```

Le [solveur local isolé](../../audit_documentaire_meka/etape_2/catalogue_maths/tools/blind_matching.py) a obtenu **96/96 fiches et 120/120 champs**. Les empreintes locales portent sur les fichiers bruts figés avant comparaison, saut de ligne final compris.

| Fichier | SHA-256 |
| --- | --- |
| Questions JSONL | `db43c1a8c364a532beccb4fc7aaee606382065645cf574354d322a58d34965a2` |
| Réponses du solveur local | `912fca960ad046b9959e258f223b1c230faff10f7c4e2046a6f3901bd5bb7e03` |
| [Manifeste V2-2](../../audit_documentaire_meka/etape_2/catalogue_maths/SHA256SUMS) | `6df077277a85b016b4ed783785c23b1c74011f80ae059cd2310735859e583352` |
| [Témoin V2-1 clos par Éric](../../audit_documentaire_meka/etape_2/catalogue_maths/compatibility/v2_1/SHA256SUMS) | `8f328dab79c36b0ee8696b644eea3d13033135f1ffcb4b9aaff2549e7cd8ed15` |

## Résultats et limites

| Contrôle | Résultat |
| --- | --- |
| [Chrome admin](../test/system/meka_v2_admin_test.rb) · [commande](../README.md) | Profil vierge à **1 280 px** exclusivement, clair et sombre. 56 vues, 160 dessins, 48 ouvertures d’onglets PDF. Vignettes au-dessus de « Constat / Adaptation MEKA ». Zéro erreur console, débordement ou image cassée. |
| Lecteur et aperçu élève | 312 vues à 1 280, 360 et 320 px, deux thèmes. Aucun débordement ni image cassée. Zéro erreur console en session isolée. Ressources intégrées et `connect-src 'none'`. |
| Intégrité | 747/747 entrées, zéro fichier en trop ou `.pyc`. V2-1 restituable sur 654/654 fichiers. Les 180 fichiers amont et les 285 fichiers des 30 unités hors vague sont intacts. Zéro sonde historique sur ces unités. |
| [Catalogue](../../audit_documentaire_meka/etape_2/catalogue_maths/matching_audit.json) | 24 modèles, 12 paires, 72 variantes, 17 830 présentations et 85 000 sondes Ruby 3.4.4, dont 116 fixes. Par groupe de sens, au plus 12 mots, 69 caractères et 2 phrases. |
| Non-régression | 9 tests du catalogue, 5 modules extraits, 4 tests JS. Rails valide 37 tests d’intégration avec 5 067 assertions, puis le test Chrome avec 7 assertions. |
| PostgreSQL | `meka_v2_development`, lot `V2-2`. Les nœuds de l’arbre restent inchangés. La version 2 est portée par les 4 cours et les 24 exercices. Identifiants conservés, 12 familles d’erreurs actualisées, reçus 133 à 136 ajoutés. Second import et contrôle final identiques sur 4 093 empreintes de 11 tables. Régénération identique des 24 fiches. |
| Sources internes | 17 références et 7 repères du programme, soit 21 pages distinctes dont 16 pour les leçons. Aucune suite commune de six mots entre les 64 297 textes et 24 notes contrôlés et les 4 989 suites du corpus. `INTERNAL_REVIEW_ONLY` et `source_reuse: BLOCKED`. |

Le profil Chrome habituel a signalé des fermetures de canal de messagerie en présence d’extensions. Elles sont absentes du profil vierge. L’Étape 1 refuse comme prévu les identifiants directs puis valide les quatre unités avec la correspondance réversible.

**Brouillon** · `approved: false`, `publication_allowed: false`, `training_allowed: false`, aucun audio. L’[audit maître](../../docs/MEKA-V2-AUDIT-MAITRE-CI-CM2.md) conserve AUD-M01, AUD-M04, AUD-M13, AUD-UI03 et AUD-M15 ouverts pour Gemini et Éric. Arrêt après P05. Le pilote reste en pause.
