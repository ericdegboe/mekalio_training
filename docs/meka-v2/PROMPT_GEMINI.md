Gemini, fais une contre-vérification indépendante de MEKA V2 et de l’archivage de l’ancien catalogue. Réponds en français. Travaille en lecture seule sur les sources, les archives et l’historique. Utilise uniquement la base de test et des comptes temporaires pour les essais. Aucun PDF à ouvrir ou à auditer, aucune API externe, aucune consultation des réserves aveugles, aucun import SQL, aucune génération de données, aucun entraînement. Le pilote reste en pause.

Lis `meka_admin/docs/meka-v2/README.md` et `sauvegardes/catalogue-historique-2026-12-19/README.md`. Depuis `meka_admin/`, avec Ruby 3.4.4, PostgreSQL de test, Python 3.11+ et Chrome locaux, exécute uniquement les contrôles pertinents ci-dessous. Ne lance pas le contrôle documentaire global.

```sh
ARCHIVE=../sauvegardes/catalogue-historique-2026-12-19
(cd "$ARCHIVE" && shasum -a 256 -c SHA256SUMS && python3 -B verify.py)
RAILS_ENV=test bin/rails runner "$ARCHIVE/check_v2.rb" --compare-sources
RAILS_ENV=test bin/rails zeitwerk:check
RAILS_ENV=test PARALLEL_WORKERS=1 bin/rails test
RAILS_ENV=test MEKA_CHECK_RETRIES=1 bin/rails runner script/audit_meka_catalogue.rb
NODE_PATH="$HOME/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules" RAILS_ENV=test bin/rails runner script/check_meka_browser.rb
```

1. Vérifie l’archive, les 11 130 codes et révisions, les 328 unités, les 282 contrôles distincts et les 12 témoins séparés. Contrôle les empreintes et les effectifs du dump sans ouvrir les données historiques individuelles. Vérifie qu’aucun ancien exercice ne reste accessible à un enfant par URL directe, ancienne session, requête POST, contrôle, replay ou paramètre de démonstration. Distingue le mode normal du mode test qui conserve la banque pour les régressions. Reproduis le retrait dans la base de test comme dans `test/integration/ci/archived_catalogue_test.rb`. Vérifie les accès famille, le journal et la conservation de la progression.
2. Recontrôle les corrections A1–A5 et B1–B3 avec des contre-exemples inédits. Couvre les opérations impossibles ou mal écrites, conversions, divisions entières à unités mixtes, dates CE2-M22, fractions, quantités, sélections ambiguës, ordre, grilles et dépendances inter-pages. Pour les deux rappels CM2 et les compteurs, limite-toi aux registres JSON, CSV et au code existant. Vérifie les clés anglaises, l’aller-retour JSON et le SHA-256, la séparation des rôles, les 5 202 pratiques CP–CM2, la protection des corrigés et les quatre erreurs sans cinquième tentative.
3. Rejoue les 12 témoins dans Chrome sur ordinateur et en émulation tactile 320 et 360 px. Vérifie le refus des actions impossibles et des jetons obsolètes, la reprise et l’absence de certification en pratique.

Distingue les résultats reproduits des limites. Pour chaque défaut, fournis fichier, ligne, contre-exemple, attendu, observé et correction générale. Termine par deux verdicts séparés sur l’intégrité de l’archive et la stabilité du format V2. Ne modifie rien et ne lance aucune nouvelle phase.
