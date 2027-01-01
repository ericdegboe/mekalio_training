[CRÉATION IA — DOUBLE-CHECK HUMAIN REQUIS]

# CI · Lecture · Décodage

L’unité `R-CI-D06` regroupe six exercices. Chacun a une version de référence et trois variantes. La [cartographie V2.1](../../../docs/cartographie_cahier_v2_1/COMPOSANTS.md) prévoit la lecture directe sur les 24 versions. L’enfant suit le mot ou la flèche du regard, choisit sa réponse puis touche **Vérifier**. Les lettres restent visibles. Aucun geste, brouillon ou enregistrement audio n’est requis.

## Aperçus de l’espace élève

Les captures viennent de Chrome, en mode clair, avec des profils fictifs sur une base de test isolée.

| Exercice | Geste de lecture | Aperçu |
| --- | --- | --- |
| E01 | Réunir deux lettres dans l’ordre | [L → A](assemble_cv-360-start.png) |
| E02 | Reconnaître la première syllabe d’un mot | [papa](start_cv-1280-start.png) |
| E03 | Retrouver le mot qui commence par la syllabe | [B → O](word_cv-360-start.png) · [Bilan sur « bobo »](word_cv-360-success.png) |
| E04 | Retrouver toutes les occurrences, y compris les majuscules et les doublons | [Choix](many_cv-360-start.png) · [Indice](many_cv-360-hint.png) · [Démo 1](many_cv-360-step1.png) · [2](many_cv-360-step2.png) · [3](many_cv-360-step3.png) |
| E05 | Reconnaître la dernière syllabe | [vélo](end_cv-1280-start.png) · [Démo](end_cv-1280-step2.png) |
| E06 | Lire la première flèche puis associer un mot à la seconde | [Réponse partielle](pair_cv-360-partial.png) · [Bilan](pair_cv-360-success.png) |

## Deux essais utiles

- **E04, variante 28.** Choisir deux cases puis vérifier. La sélection incomplète ne consomme aucun essai. Essayer successivement les cases 1, 3, 4 puis 2, 3, 4 puis 3, 4, 5. À la troisième erreur, la démonstration relie les lettres, rapproche les deux écritures et souligne les cases 3, 4 et 6. Les deux cases « BÉ » conservent leur identité à l’écran et pour le tuteur.
- **E06, référence.** Choisir « lu » et « papa ». L’indice invite à garder la syllabe du haut. Remplacer uniquement « papa » par « moto » puis vérifier. Le bilan souligne le début de « moto ».

## Vérifications ciblées

Le [composant commun](../../app/services/meka_v2/pupil/decoding_page.rb) lit le matériel et les champs de la version active. Les [tests d’intégration](../../test/integration/pupil_decoding_test.rb) vérifient sur les 24 versions la réussite, les indices, le seuil de trois erreurs et la concordance entre les trois étapes visibles et le contexte du tuteur. Une syllabe inédite « F → É » est ajoutée uniquement dans le test. Les [parcours Chrome](../../test/system/pupil_decoding.cjs) couvrent le tactile à 360 px et le clavier à 1 280 px.

Le cahier s’affiche dans l’espace élève local. L’atelier et le script SFT conservent leurs contrôles d’accès. Le cache mobile de l’ancien P06 reste réservé au rejeu de cette ancienne révision signée.
