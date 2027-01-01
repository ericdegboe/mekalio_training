[CRÉATION IA — DOUBLE-CHECK HUMAIN REQUIS]

# Cahier élève · RC7

**Version 2.2 gelée le 1er janvier 2027 avec l’accord d’Éric.** [Fiche de gel, archive et empreintes](../../../sauvegardes/gel-cahier-eleve-2.2-20270101/GEL.md) · [Charte 2.2](../../../docs/CHARTE-INTERACTIONS-MEKA-V2.2.md) · [Comparatif des illustrations](../../../maquettes/harmonisation-satinee-20270101/comparatif.html) · [Rétrospective et suite](../../../docs/MEKA-V2-RETROSPECTIVE-ET-PASSATION.md#le-cahier-élève-22).

Ce gel couvre le parcours des exercices, ses représentations, les brouillons, les retours, la progression et les démonstrations. Les droits de distillation restent propres à chaque révision. Pour une évolution future, conserver cette archive et ouvrir une nouvelle version.

Le moteur Rails couvre les **3 294 exercices des 549 unités**, du CI au CM2. Les tests confrontent la référence et les trois variantes de chaque exercice à la [cartographie V2.2](../../../docs/cartographie_cahier_v2_2/COMPOSANTS.md). Le moteur utilise le contenu et les stratégies de la version ouverte. Il ne lit jamais la cartographie de contrôle pour composer un écran.

[Contrôle détaillé des 549 unités](couverture.csv) · [Parcours à vérifier en priorité](#parcours-à-vérifier-en-priorité) · [Modifier les paramètres](#modifier-les-paramètres)

| Matière | Exercices | Versions | Parcours élève¹ | Sous réserve |
|---|---:|---:|---:|---:|
| Mathématiques | 1 632 | 6 528 | 6 528 | 0 |
| Lecture | 1 176 | 4 704 | 4 392 | 312 |
| Pensée critique | 486 | 1 944 | 1 944 | 0 |
| **Total** | **3 294** | **13 176** | **12 864** | **312** |

¹ Sur une installation de test disposant de la lecture locale des références vocales compatibles. Pour les exercices d’écoute, le serveur doit disposer de la piste de référence ou du moteur vocal prévu par la fiche.

- **72 exercices du CI, 288 versions** attendent un enregistrement de référence dans `R-CI-D04`, `R-CI-D05` et `R-CI-P01` à `R-CI-P10`. Le texte ne remplace jamais le son à reconnaître.
- **6 exercices du CP2, 24 versions** restent sous le verrou pédagogique de `R-CP2-F04`. Ces deux groupes sont contrôlés [hors du parcours élève](../../test/integration/pupil_held_pages_test.rb), avec les trois étapes visuelles de chaque corrigé.

Le CSV rapproche les écrans obtenus pendant les tests et les supports prévus par la cartographie. Les **4 600 alternatives** comptent les changements proposés pour chaque version. Une même vue peut répondre à plusieurs intentions pédagogiques. La colonne « Brouillons prévus » compte les entrées distinctes de rôle `scratch`. Le support principal peut lui aussi permettre de manipuler, souligner ou écrire.

## Choix des supports en V2.2

Au CI, 248 demandes de schéma en barres ont été réexaminées sur 17 unités. Dans 168 versions, l’enfant poursuit sur le matériel déjà présenté. Il peut par exemple suivre un trajet sur un plan. Dans 48 versions, il dispose d’une autre vue de la semaine ou des longueurs. Dans les 32 autres, il peut recomposer le motif ou placer des repères sur les deux vues d’un objet. Ce changement reste facultatif et ne consomme aucun essai.

Le tuteur local donne un indice court sur le champ à reprendre ou sur le support en cours. Il conserve les réponses correctes. Il laisse au futur tuteur le diagnostic de la démarche de l’enfant. Le brouillon reste indépendant de la note.

Les familles déclarées ont priorité. Pour une unité encore inconnue, le moteur accepte une table numérique de calcul ou un texte autonome compatible avec la politique de lecture. Une fiche exigeant un son, une construction ou un document spécialisé conserve ses conditions d’accès. Voir les [cas de contrôle](../../test/services/meka_v2/notebook_representation_test.rb).

## Parcours à vérifier en priorité

Les captures montrent le rendu Rails dans Chrome en mode clair, avec des profils fictifs. L’aperçu de la BD montre la planche seule.

| Parcours | Ce que l’enfant peut vérifier |
|---|---|
| CI · Ajouter des objets | Le même exercice présente [une tomate et quatre tomates](ci-tomates.png) ou [deux oranges et trois oranges](ci-oranges.png). Mettre une orange de côté laisse le choix libre. La [démonstration de l’ajout](ci-ajout.png) reprend les quantités de la version ouverte. |
| CI · Justifier un choix | L’enfant [compare les rubans et le fil de même couleur](ci-preuve.png), choisit sa réponse puis indique ce qui l’a aidé. Les deux questions sont visibles ensemble, avec un seul bouton « Vérifier ». Changer de support conserve les deux choix. |
| CI · Repérer un jour | Sur [la roue des jours](ci-semaine.png), les activités et les marques correspondent aux jours de la liste. |
| CP2 · Relire une BD | Sur la planche [« La balle »](cp2-bulles.png), l’enfant peut relier la bulle au personnage. Il sélectionne ensuite sa réponse séparément. Les portraits et les objets satinés reprennent les emplacements des dessins d’origine. |
| CE1 · Chercher l’inconnue | Le [brouillon](ce1-case.png) propose une case « ? » à placer librement. L’enfant peut aussi [poser les nombres](ce1-etiquettes.png). La [démonstration](ce1-ecart.png) aligne les deux rubans de 51 et 34 cm et montre ce qui dépasse. Sur [une autre variante](ce1-longueur.png), le « ? » passe sur le ruban jaune. |
| CE2 · Représenter des parts | Après avoir retiré six plants, MEKA [dessine un bloc pour Awa et trois pour Koffi](ce2-blocs.png). Le nombre et la répartition des blocs suivent les données de la variante. |
| CE2 · Partager | Les [rubans](ce2-rubans.png) se découpent et les parts se déplacent librement. Le brouillon peut rester faux, incomplet ou vide. |
| CE2 · Raisonner | [Le jeu des tresses](ce2-raisonnement.png) permet de passer du document au tableau ou à une scène. La sélection reste visible quand le support change. |
| CE2 · Croiser des repères | La démonstration passe du [chant le vendredi](ce2-tableau-2.png) à la [lecture le mardi](ce2-tableau-3.png). Seule la cellule dont parle MEKA est mise en évidence à chaque étape. |
| CM1 · Comparer deux dessins | [Les deux motifs](cm1-motifs.png) ont des erreurs à des positions différentes. Une variante où tout est correct valide les deux dessins sans inventer de défaut. |
| CM1 · Égaliser | [La partie hachurée](cm1-parts.png) prolonge la bande d’Amadou de 1,4 m pour obtenir temporairement deux longueurs identiques. |
| CM1 · Construire | [Le triangle terminé](cm1-triangle.png) joint les deux extrémités de la base à l’intersection des arcs. Les longueurs viennent du tirage courant. |
| CM2 · Comparer des surfaces | Le [premier dessin](cm2-parts.png) garde la fraction de départ. Le [deuxième](cm2-centiemes.png) place les parts sur deux grilles de même aire quand la conversion en centièmes est exacte. |

## Lots de mathématiques

Le classement des [douze lots](../../test/support/math_examples.rb) utilise l’affichage initial de la référence. Chaque variante choisit son matériel à nouveau. **38 variantes de 24 exercices** changent même d’affichage initial.

| Famille | Exercices | Versions |
|---|---:|---:|
| Calcul, énoncés et estimation, dont P11 | 484 | 1 936 |
| Tableaux et factures | 117 | 468 |
| Collections et groupements | 139 | 556 |
| Numération, échanges et monnaie | 152 | 608 |
| Droites graduées, suites et tris | 122 | 488 |
| Fractions et partage | 78 | 312 |
| Heure, durées et calendriers | 66 | 264 |
| Graphiques | 44 | 176 |
| Mesures, plans et échelles | 104 | 416 |
| Quadrillages et transformations | 56 | 224 |
| Géométrie plane | 176 | 704 |
| Solides et patrons | 94 | 376 |
| **Mathématiques** | **1 632** | **6 528** |

## Lots de pensée critique

| Famille | Exercices | Versions |
|---|---:|---:|
| Messages, faits et opinions, dont P29 | 6 | 24 |
| Documents, preuves, liens et comparaisons | 300 | 1 200 |
| Scènes, tris et séries | 138 | 552 |
| Tableaux, légendes et plans | 42 | 168 |
| **Pensée critique** | **486** | **1 944** |

## Lots de lecture

| Support | Exercices | Versions | Contrôle effectué |
|---|---:|---:|---|
| Décodage direct | 222 | 888 | Régression des 22 démonstrations dont l’étape intermédiaire manquait de contexte, avec deux témoins |
| Lettres, imprimés et textes courts | 240 | 960 | Parcours de réponse et de démonstration, aides et gestes, 18 cas navigateur |
| Autres documents | 498 | 1 992 | 1 968 parcours élèves, 24 versions sous réserve vérifiées hors parcours |
| Plans, schémas, tableaux et illustrations | 72 | 288 | Parcours élèves et contrôles des positions du support |
| Écoute | 144 | 576 | 288 parcours avec le réglage local de lecture et 288 projections hors ligne en attente de pistes |
| **Lecture** | **1 176** | **4 704** | Les documents et supports illustrés ont également 18 parcours Chrome en mode clair |

## Fonctionnement du moteur

### Où intervenir après le gel 2.2

| Besoin | Point d’entrée |
|---|---|
| Afficher un exercice de l’élève | [AdaptiveSupport](../../app/services/meka_v2/pupil/adaptive_support.rb) ouvre une page du registre pour une séance enregistrée. Chaque famille indique le type de brouillon qu’elle accepte. |
| Rejouer un pilote signé | [Workshop](../../app/services/meka_v2/pupil/workshop.rb) vérifie la révision pour une séance locale non enregistrée. [ContractAdapter](../../app/services/meka_v2/pupil/contract_adapter.rb) contrôle séparément les droits. Les panneaux propres à l’atelier résident dans [la vue administrateur](../../app/views/admin/support_pilots/panels). |
| Faire évoluer une action commune | [SupportSession](../../app/services/meka_v2/pupil/support_session.rb) gère les références d’action, les observations et la reprise du brouillon. Le format des séances en cours et le contrat `app_sft/2` restent inchangés. |
| Présenter un support sans modèle de cahier associé | [ReaderPresentation](../../app/services/meka_v2/pupil/reader_presentation.rb) lit les [capacités des lecteurs](../../config/meka/reader_supports.yml). [TableCoverage](../../app/services/meka_v2/pupil/table_coverage.rb) conserve les données utiles en comparant le tableau au dessin via [Projection](../../app/services/meka_v2/pupil/table_coverage/projection.rb). |
| Adapter un rendu JavaScript | [material.js](../../app/javascript/meka_renderers/material.js) coordonne la page et les commandes. [material_projection.js](../../app/javascript/meka_renderers/material_projection.js) produit les représentations partagées par le navigateur et les scripts Node. |

### Sélection et déroulement

1. [NotebookRegistry](../../app/services/meka_v2/pupil/notebook_registry.rb) choisit une famille compatible avec l’édition. [FamilyIndex](../../app/services/meka_v2/pupil/family_index.rb) refuse les collisions de noms. Les anciennes références de l’atelier signé restent isolées des parcours élèves.
2. [SealedVariant](../../app/services/meka_v2/pupil/sealed_variant.rb) assemble la variante en mémoire. En lecture, les erreurs possibles et les aides proviennent de la variante. Les indications par champ suivent sa clé `instruction_script_<id>`. Le [plan mathématique](../../app/services/meka_v2/pupil/mathematics/plan.rb) combine la famille, les données, la densité d’objets et les stratégies disponibles.
3. [AdaptiveSupport](../../app/services/meka_v2/pupil/adaptive_support.rb) expose les gestes et les changements de support au cahier et à [PublicScreen](../../app/services/meka_v2/pupil/public_screen.rb). Écrire, déplacer, souligner ou changer d’affichage ne consomme aucun essai. La progression conserve le support et les réponses partielles. Après la première erreur sur un choix binaire, l’enfant peut justifier son choix et changer de représentation sans perdre ce qu’il a sélectionné.
4. [StudyFlow](../../app/services/meka_v2/pupil/study_flow.rb) évalue les champs soumis. Les seuils du catalogue sont de deux erreurs pour 476 versions, trois pour 7 468 et quatre pour 5 232. Après le seuil, [VisualDemonstration](../../app/services/meka_v2/pupil/visual_demonstration.rb) synchronise chaque image et le texte de son étape. Les données de correction restent privées en guidage.
5. Les 29 894 entrées de la cartographie comprennent 13 176 affichages initiaux, 10 058 guidages sur le même matériel, 4 600 alternatives, 1 996 brouillons, 48 retraits, 8 essais de représentation, 4 alignements manuels et 4 destinations de démonstration. Les instruments réservés à la démonstration sont contrôlés séparément sur la version active. Avec les alternatives et les brouillons, 55 variantes de 37 exercices diffèrent de la référence.

### Modifier les paramètres

Le [résolveur existant](../../app/services/meka_v2/resolver.rb) permet de modifier les paramètres au **CI**. Les 516 références, leurs 1 548 variantes et un tirage supplémentaire par référence passent par le [test de reconstruction](../../test/services/meka_v2/ci_parameter_projection_test.rb). Les témoins historiques permettent de retrouver les variables certifiées malgré les retouches de texte de RC7. Le résolveur recalcule les réponses avant de reprendre les libellés de l’édition correspondante. Les [essais de l’éditeur](../../test/integration/pupil_parameter_changes_test.rb) couvrent un changement de quantité, de matériel de lecture et de classement.

Deux contrôles complémentaires ont utilisé l’éditeur Rails dans PostgreSQL isolé. Pour chacun des 516 exercices du CI, deux graines absentes des quatre éditions du catalogue ont été choisies.

| Contrôle supplémentaire | Maths | Lecture | Pensée critique | Total |
|---|---:|---:|---:|---:|
| Premier tirage, écran, erreurs jusqu’au seuil, démonstration et essai correct | 204 | 180 | 60 | 444 |
| Deuxième tirage, changements de représentation après une erreur | 143 | 41 | 12 | 196 |

Les 72 activités en attente d’enregistrement ont bien été recalculées et sont restées fermées. Une nouvelle graine peut produire un contenu déjà vu dans une banque finie. Sur les 444 exercices accessibles, les étapes, champs ou corrections ont changé par rapport à la référence dans 441 cas au premier tirage et 442 au second.

Du CP2 au CM2, le cahier consomme les quatre versions fournies par exercice. L’édition de nouvelles valeurs reste soumise aux droits et aux domaines du catalogue. Les contrôles ne prétendent pas énumérer toutes les combinaisons mathématiquement possibles.

## Portée des contrôles

- Les parcours passent par le formulaire de l’élève, le correcteur déterministe et la démonstration de la version active. Un test de rendu vérifie les repères et les choix avant correction. La note dépend exclusivement des champs soumis.
- Les exercices de lecture sous réserve restent inaccessibles à l’enfant. Pour les enregistrements indisponibles, les tests contrôlent la projection du matériel, les pistes manquantes, le refus de soumettre et le corrigé hors ligne. Ils ne certifient pas la qualité acoustique des sons.
- Le contrôle initial de la V2.1 à 360 px portait sur 32 036 écrans distincts. Pour la V2.2, les contrôles portent sur les supports modifiés, notamment les 248 parcours du CI et des essais ciblés dans Chrome à 360 et 1 280 px. Les grands tableaux et les droites graduées peuvent défiler dans leur zone.
- Les parcours navigateur utilisent des formats de téléphone, tablette et ordinateur en mode clair. Ils complètent les contrôles automatisés de chaque version. Ils ne constituent pas une relecture pédagogique humaine de tout le catalogue.
- Les essais utilisent une base de test isolée. Les permissions de distillation et de publication restent indépendantes de la disponibilité d’une page élève.

### Rejouer un contrôle ciblé

Depuis `meka_admin/`, sur une base de test isolée, choisir le contrôle qui correspond au changement. Les [lots de mathématiques](../../test/support/math_examples.rb) servent de filtres. Pour les rubans, le contrôle du brouillon se trouve dans le lot de calcul et celui des longueurs graduées dans les fractions.

```sh
RAILS_ENV=test bin/rails test test/services/meka_v2/notebook_representation_test.rb
RAILS_ENV=test bin/rails test test/integration/pupil_math_sheets_test.rb -i '/contextual_comparisons/'
RAILS_ENV=test bin/rails test test/system/pupil_{math_sheets,direct_reading,worksheets}_test.rb -i '/paper_review/'
RAILS_ENV=test bin/rails test test/integration/pupil_math_sheets_test.rb -i '/calculation_|fractions_/'
RAILS_ENV=test bin/rails test test/system/pupil_math_sheets_test.rb -i '/binary_vote|calculation_on_the_pupil_screen/'
RAILS_ENV=test bin/rails test test/services/meka_v2/ci_parameter_projection_test.rb
```

Le premier contrôle inclut les proportions des [démonstrations en bandes](../../app/services/meka_v2/pupil/mathematics/worked_bands.rb). Le deuxième exerce les gestes réels dans Chrome. Le dernier vérifie la reconstruction de versions du CI à partir de leurs paramètres.
