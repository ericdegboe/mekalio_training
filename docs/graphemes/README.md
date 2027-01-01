[CRÉATION IA — DOUBLE-CHECK HUMAIN REQUIS]

# CI · Lecture · Les groupes de lettres

Dans le cahier Rails, `R-CI-D10` travaille les graphies **ou, au, eau** et `R-CI-D11` les graphies **on, om**. Le [moteur commun](../../app/services/meka_v2/pupil/grapheme_page.rb) utilise les mots, les choix et les indices de l’édition présentée à l’enfant. Les douze références ont chacune trois variantes.

## Voir les six formats

Ces captures proviennent de Chrome en mode clair sur une base de test isolée, au format tactile de 360 × 800 px ou au clavier à 1 280 × 900 px.

| Exercice | D10 | D11 |
| --- | --- | --- |
| E01 · Repérer les lettres dans un mot | [bateau](vowel_unit-360-start.png) · [eau en entier](vowel_unit-360-step2.png) | [POMPE](nasal_unit-360-start.png) |
| E02 · Trouver le mot qui contient le modèle | [Traits et réponse indépendants](vowel_word-360-marks.png) | [Chercher « on »](nasal_word-1280-start.png) |
| E03 · Trouver le même groupe ailleurs | [Souligner des lettres au clavier](vowel_peer-1280-marks.png) | [Comparer avec OMBRE](nasal_peer-360-start.png) |
| E04 · Compléter une devinette | [Avant l’essai](vowel_gap-360-start.png) · [Démo 1](vowel_gap-360-step1.png) · [2](vowel_gap-360-step2.png) · [3](vowel_gap-360-step3.png) | [TROMPE](nasal_gap-1280-step2.png) |
| E05 · Choisir deux mots | [Écran de départ](vowel_set-1280-start.png) | [Départ](nasal_set-360-start.png) · [Bilan](nasal_set-360-success.png) |
| E06 · Répondre sur deux lignes | [Départ](vowel_pair-360-start.png) · [Brouillon](vowel_pair-360-marks.png) | [Réussite partielle](nasal_pair-360-partial.png) · [Bilan](nasal_pair-360-success.png) |

## Trois vérifications rapides

- **D10 E02, référence.** Choisir « soupe » comme réponse. Souligner « loupe » et « seau » dans le support. Annuler un trait, puis tout effacer. « soupe » reste sélectionné. Seul **Vérifier** soumet la réponse. Après une erreur, ajouter un trait et renvoyer la même réponse. Le nouveau trait complète l’essai sans incrémenter le compteur.
- **D10 E04, variante 74.** La devinette « Tu poses tes cahiers sur moi. » accompagne « bur□ ». Choisir successivement « ou », « i » et « é » en vérifiant à chaque fois. La démo reprend cette devinette et montre « eau » dans « bureau ». À la reprise, vérifier que la nouvelle version est vierge.
- **D11 E06, variante 19.** Choisir « OMBRE » en haut et « BUREAU » en bas. L’indice conserve la première réponse. Corriger uniquement la seconde avec « BIDON ».

## Périmètre de la revue

- La [cartographie V2.1](../../../docs/cartographie_cahier_v2_1/COMPOSANTS.md) prévoit la lecture directe sur 48 versions. Les 16 versions D10 E02, E03, E04 et E06 proposent un [marquage réversible](../../app/services/meka_v2/pupil/reading_marks.rb). Les 40 indications de guidage s’appuient sur le texte visible. Aucun cache mobile n’est requis.
- Les huit devinettes reprennent l’indice écrit de la consigne publique. Aucune de ces versions ne requiert de stimulus audio. La solution complète du mot à trou est réservée à la démo et au bilan.
- Les [tests d’intégration](../../test/integration/pupil_graphemes_test.rb) comparent les versions RC7 à la cartographie, exercent la réussite, les trois essais, les gestes et les étapes du tuteur. Le cas inédit « GÂTEAU » vit uniquement dans le test. Les [parcours Chrome](../../test/system/pupil_graphemes.cjs) couvrent un exemple réel de chaque format dans chaque unité.
- Le contexte public et les actions utilisent les clés de `app_sft/2`. Les exercices restent bloqués pour la distillation. Aucun accès supplémentaire n’est nécessaire à l’enfant.
