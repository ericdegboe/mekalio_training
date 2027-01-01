[CRÉATION IA — DOUBLE-CHECK HUMAIN REQUIS]

# P11 · Les bâtonnets d’Aïssatou

[Ouvrir la leçon](http://127.0.0.1:3001/eleve/unites/1860) · [Reprendre les exercices](http://127.0.0.1:3001/eleve/unites/1860/exercices) · [Charte du cahier](../../../docs/CHARTE-INTERACTIONS-MEKA-V2.1.md#saisie-mathématique)

Dans la base de développement d’Éric, P11 est le troisième exercice de **CP2 · Addition et passage d’une dizaine**. Le lien reprend la progression du profil actif. Les captures proviennent d’un profil fictif dans une base de test isolée.

## Vérification rapide

1. [Ouvrir le brouillon](start-360.png). Essayer **Vérifier** à vide. [MEKA demande de compléter la réponse](missing-360.png). Aucun essai consommé.
2. Écrire **54** dans la case de réponse, puis toucher **Vérifier**. [MEKA invite à montrer le calcul](hint-360.png). Écrire **48 + 16 = 54** [sur la première ligne](written-360.png). Vérifier à nouveau. [L’indice se précise](supplement-360.png) et le compteur reste à une erreur.
3. [Changer uniquement la réponse en 64](answer-360.png). La touche ✓ ferme le pavé. **Vérifier** donne [le bilan de réussite](success-360.png), même si la feuille indique encore 54.
4. Sur un autre essai, [poser l’opération en colonnes](column-390.png) avec la touche ↵. Toucher [Bâtonnets](sticks-390.png), puis les bâtonnets seuls pour [les réunir](gathered-390.png). Toucher les dix bâtonnets en surbrillance pour [former le nouveau paquet](grouped-390.png). Annuler ou recommencer à volonté. **Calcul** restitue les quatre lignes. Ces gestes ne remplissent jamais la réponse.
5. Pour déclencher la démonstration de cette version, vérifier successivement **54, 56, 60, 63**. Parcourir [le regroupement](demo-1-390.png), [la nouvelle dizaine](demo-2-390.png) et [le total](demo-3-390.png). La reprise sur un exercice analogue devient disponible au dernier écran.

## Autres formats

| Écran | Captures en mode clair |
| --- | --- |
| 360 × 640 | [Indice ouvert](hint-short-360.png) · [Pavé ouvert](pad-short-360.png) |
| 390 × 844 | [Départ](start-390.png) · [Calcul posé](column-390.png) |
| 768 × 1 024 | [Deux étapes sur la feuille](paper-768.png) |
| 1 280 × 900 | [Départ](start-1280.png) · [Calcul](paper-1280.png) · [Matériel](sticks-1280.png) · [Bilan](success-1280.png) |

## Ce qui est partagé

- [NotebookPage](../../app/services/meka_v2/pupil/notebook_page.rb) sert aux six récits de P29 et aux deux additions avec échange de P11. La barre s’adapte au formulaire et se replie dès la saisie ou l’ouverture du pavé. La rouvrir masque le pavé. Le défilement laisse le bouton de vérification accessible.
- La correction repose sur le seul champ de réponse. [CalculationDraft](../../app/services/meka_v2/pupil/calculation_draft.rb) conserve les quatre lignes de 14 signes au moment d’un envoi ou d’un changement de matériel. Les frappes isolées restent locales. Une écriture inachevée appelle un indice prudent.
- À réponse inchangée, une trace nouvelle peut préciser l’indice deux fois par erreur. Ensuite le brouillon reste modifiable, sans nouveau tour de tuteur jusqu’au changement de réponse. Une nouvelle erreur ouvre à nouveau cette possibilité.
- Rails regroupe les bâtonnets à partir des deux quantités de l’exercice, sans planche précompilée. Les gestes conservent leurs références `app_sft/2` et le brouillon ses quatre lignes ordonnées. Le tuteur de pratique reste local.
- Le modèle `carry_sum` de la [cartographie V2.1](../../../docs/cartographie_cahier_v2_1/COMPOSANTS.md) utilise une feuille quadrillée et un échange de dix unités. Les deux références et leurs six variantes RC7 ont été testées. Une addition sans échange ou une tâche avec plusieurs réponses conserve la vue ordinaire.
- Le quatrième exercice de la notion ouvre [les bâtonnets de Koffi](koffi-360.png). Les mêmes gestes permettent de former [neuf dizaines chez Fatou](fatou-360.png) ou [cinq dizaines sans unité restante chez Binta](binta-360.png). Les captures ont été prises en émulation tactile Chrome.
- P11 reste `reviewed` et hors SFT en développement. L’atelier signé a été vérifié sur sa révision de test isolée. Les droits réels de l’atelier et du script restent inchangés.

## Tests ciblés de P11

Depuis `meka_admin/`, avec la base de test isolée et Node 22.

```sh
RAILS_ENV=test PARALLEL_WORKERS=1 bin/rails test \
  test/integration/pupil_calculations_test.rb test/system/pupil_calculations_test.rb
```

Le bilan initial de 34 tests Rails réussis inclut aussi des vérifications du cahier commun, de P29 et du contrat. Les deux fichiers ci-dessus suffisent pour reprendre uniquement les tests du parcours de calcul.
