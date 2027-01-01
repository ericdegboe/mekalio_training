[CRÉATION IA — DOUBLE-CHECK HUMAIN REQUIS]

# Lecture · Décodage direct du CI au CM2

Le cahier Rails couvre **222 exercices, soit 888 versions** du catalogue RC7. Chaque exercice comprend une référence et trois variantes. La [cartographie V2.1](../../../docs/cartographie_cahier_v2_1/COMPOSANTS.md) sert à mesurer la couverture dans les tests. Le cahier utilise les données de l’exercice ouvert, sans consulter la cartographie pour l’afficher.

| Classe | Unités | Exercices | Versions | Versions avec une autre représentation |
| --- | ---: | ---: | ---: | ---: |
| CI | 9 | 54 | 216 | 67 |
| CP2 | 17 | 102 | 408 | 206 |
| CE1 | 4 | 24 | 96 | 32 |
| CE2 | 3 | 18 | 72 | 24 |
| CM1 | 2 | 12 | 48 | 20 |
| CM2 | 2 | 12 | 48 | 16 |
| **Total** | **37** | **222** | **888** | **365** |

Au CI, D03, D07, D08, D09, D12 et D13 ajoutent 36 exercices et 144 versions aux [syllabes de D06](../decoding/README.md) et aux [groupes de lettres de D10 et D11](../graphemes/README.md). Avec les 168 exercices du CP2 au CM2, cela représente **204 nouveaux exercices et 816 nouvelles versions**.

## À essayer dans le cahier enfant

Les captures proviennent de Chrome en mode clair, avec des profils fictifs et une base de test isolée.

| Exemple | Point à vérifier |
| --- | --- |
| CI · D03 E01 | [Poser un point sous un mot](CI-D03-E01-hint.png) ne coche aucune réponse. La sélection d’une ligne de points n’ajoute pas de point au nombre à compter. |
| CI · D08 E05, variante 7 | [Les deux « l’ »](CI-D08-E05@7-start.png) conservent leurs propres positions. Inverser l’ordre des deux choix ne crée pas un nouvel essai. |
| CI · D10 E02 | Souligner « loupe », essayer « soupe » puis « poule » en gardant le trait. MEKA s’appuie sur le trait au premier essai puis propose un indice différent. E03 et E04 suivent la même règle. |
| CI · D12 E02 | [Assembler les morceaux](CI-D12-E02-draft.png) permet d’essayer un ordre, de l’annuler et de retrouver le brouillon après un retour au texte. La [démo](CI-D12-E02-step2.png) reprend les coupures de la version active. |
| CP2 · D02 E06 | Dans le [rapprochement des mots](CP2-D02-E06-draft.png), le mot souligné peut différer du choix soumis. Seul **Vérifier** corrige les réponses. |
| CE1 · D02 E06, variante 64 | [Le bilan](CE1-D02-E06@64-success.png) associe les lettres repérées dans le mot à son sens. |
| CE2 · D03 E06 | [Le dialogue et la note](CE2-D03-E06-step2.png) mettent en évidence le mot commun au moment où MEKA en parle. |
| CM1 · D02 E02 | [Le mot replacé dans sa phrase](CM1-D02-E02-step2.png) permet de vérifier son sens en contexte. |
| CM2 · D02 E05 | [La comparaison](CM2-D02-E05-draft.png) rapproche chaque phrase de sa copie. La [démo](CM2-D02-E05-step2.png) isole ensuite les deux phrases qui diffèrent. |

## Pour faire évoluer le moteur

- [DirectReadingPage](../../app/services/meka_v2/pupil/direct_reading_page.rb) vérifie le mode de lecture, le matériel imprimé et la structure des champs. [ReadingPassage](../../app/services/meka_v2/pupil/reading_passage.rb) fournit à l’enfant et au tuteur le texte, les devinettes, les positions et les repères visibles. Les stimuli audio obligatoires restent dans leur parcours dédié.
- [ReadingGuidance](../../app/services/meka_v2/pupil/reading_guidance.rb) s’appuie sur l’erreur et les stratégies de la version ouverte. Dix variantes ont des aides différentes de leur référence. Sur une ancienne séance, seule la même révision scellée permet de récupérer le lien entre les propositions et les erreurs.
- [ReadingWorkspace](../../app/services/meka_v2/pupil/reading_workspace.rb) gère les actions réversibles. La cartographie prévoit 326 comparaisons et 39 assemblages. Le changement reste volontaire. Parmi les supports initiaux, 8 proposent des points de comptage et 16 un soulignement. Le guidage peut se poursuivre sur le texte tel quel.
- [ReadingDemonstration](../../app/services/meka_v2/pupil/reading_demonstration.rb) vérifie les réponses avec le correcteur Rails. Après trois erreurs comptées, elle affiche les trois étapes sur le support actif. Le bilan de réussite reprend les réponses de la même version. Les trois étapes correspondent aux textes transmis dans `visual_steps`.
- [Tests d’intégration](../../test/integration/pupil_direct_reading_test.rb) et [parcours Chrome](../../test/system/pupil_direct_reading_test.rb) couvrent notamment le bilan, les erreurs, les réponses partielles, la reprise, les gestes périmés et un modèle inédit avec « papaye ». Les autorisations de distillation restent indépendantes de l’affichage.

## Refaire un contrôle ciblé

Depuis `meka_admin/`, utiliser la base de test isolée. Chaque commande est indépendante. Pour une retouche d’indice D10, la première suffit.

```sh
bin/rails test test/integration/pupil_graphemes_test.rb -i /retained_underline/
bin/rails test test/integration/pupil_direct_reading_test.rb --exclude /real_guidance/
bin/rails test test/integration/pupil_direct_reading_test.rb -i /real_guidance/
bin/rails test test/system/pupil_direct_reading_test.rb
```

La deuxième commande vérifie la couverture des 888 versions et les cas limites du moteur. La troisième rend les 816 nouvelles versions dans Rails jusqu’à la démonstration et au bilan. La quatrième exerce 24 parcours représentatifs dans Chrome, en tactile à 360, 390 et 768 px et au clavier à 1 280 px. Les parcours existants de D06, D10 et D11 complètent cet échantillon.
