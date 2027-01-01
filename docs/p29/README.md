# CE1 · Distinguer un fait d’un avis

[Ouvrir la leçon](http://127.0.0.1:3001/eleve/unites/2321) · [Reprendre les exercices](http://127.0.0.1:3001/eleve/unites/2321/exercices) · [Charte 2.1, règle de la barre](../../../docs/CHARTE-INTERACTIONS-MEKA-V2.1.md#la-barre-de-meka)

Ces liens pointent vers la base de développement d’Éric. L’enfant retrouve sa position dans le parcours. Les captures ci-dessous proviennent d’un profil fictif en base de test, en mode clair.

| Ce que voit l’enfant | P29 · Après la danse | Après la partie |
| --- | --- | --- |
| Ouverture | [360 px](start-360.png) · [768 px](start-768.png) · [1 280 px](start-1280.png) | [360 px](football-360.png) · [768 px](football-768.png) · [1 280 px](football-1280.png) |
| Barre ouverte | [360 px](progress-360.png) · [390 px](progress-390.png) · [768 px](progress-768.png) · [1 280 px](progress-1280.png) | [Premier essai sans brouillon](football-retry-360.png) |
| Barre repliée | [Après une modification](collapsed-360.png) | [Après un soulignement](football-table-360.png) |
| Tableau | [Afi et Moussa](table-360.png) | [Amadou et Aminata](football-table-360.png) |
| Démonstration | [Fait](demo-1-360.png) · [Avis](demo-2-360.png) · [Auteur](demo-3-360.png) | [Fait](football-demo-1-360.png) · [Avis](football-demo-2-360.png) · [Auteur](football-demo-3-360.png) |
| Bilan après réussite | [Danse](success-1280.png) | [Partie](football-success-1280.png) |

## Essai rapide

1. Depuis [la liste](list-360.png), commencer la notion « Ce qui est dit et ce que l’on pense ». Le cahier est libre jusqu’au premier message. Appuyer directement sur **Vérifier** pour tester le [rappel de saisie](missing-360.png). La première question incomplète reçoit le focus. Aucun essai consommé.
2. Sur la version où Afi raconte le salut des danseurs, [souligner un message](mark-360.png) en touchant le portrait ou les paroles. Choisir « Premier message », « Premier message » puis « Afi ». Appuyer sur **Vérifier**. Une seule croix et un indice apparaissent en bas. Les trois réponses restent modifiables.
3. Faire défiler le cahier. L’indice reste accessible et la dernière réponse comme **Vérifier** restent atteignables. Toucher **MEKA · Coup de pouce** pour replier ou rouvrir la barre. Au clavier, utiliser Entrée ou Espace sur le titre. Échap replie la barre.
4. Vérifier à nouveau sans modification. Le rappel remplace provisoirement l’indice et le compteur reste à un. Modifier un choix ou souligner une bulle. La barre se replie en 48 px et la croix disparaît. Rouvrir la barre pour retrouver l’indice. Basculer entre tableau et bulles conserve le trait et les choix.
5. Pour tester le blocage sur cette version, modifier uniquement le premier choix en « Second message » sans ajouter de trait. Vérifier. Le tableau aide à suivre chaque ligne du prénom aux paroles. « Voir les bulles » permet le retour. Un premier essai entièrement faux ou une progression conserve le support.
6. À la troisième erreur comptabilisée, parcourir les trois étapes de la démonstration, puis ouvrir l’exercice analogue vierge. En cas de réussite, retrouver les deux messages légendés et continuer. Aucun indice de l’exercice terminé ne suit l’enfant.

## Ce que partagent les six histoires

- Le modèle `opinion` de la [cartographie V2.1](../../../docs/cartographie_cahier_v2_1/COMPOSANTS.md) s’ouvre si les deux messages, les deux personnes et les trois champs de choix concordent. Le titre, les paroles et leur ordre viennent du support actif. Une illustration absente ne bloque pas la page.
- Les six références et leurs dix-huit variantes RC7 sont couvertes par les tests Rails. [Le repas de la fête](meal-360.png) montre le [passage au tableau](meal-table-360.png). [Le mur de la cour](wall-360.png), [Le conte du soir](story-360.png) et [La sortie au jardin](garden-360.png) utilisent les mêmes composants. [Voir le tableau sur ordinateur](story-table-1280.png).
- Dans [app_sft/2](../../../docs/MEKA-V2-CONTRAT-APP-SFT-2.md), les mêmes libellés alimentent les questions, le contexte du tuteur et l’écran simulé. Seul le tuteur reçoit le détail des trois verdicts. Les références de gestes sont celles de l’écran actif. Un envoi identique dans la même phase est ignoré. Un nouveau repère est enregistré en interne comme `supplement` avec le compteur et les verdicts inchangés. Aucune clé de transport supplémentaire.
- La [barre de MEKA](../../app/views/eleve/units/adaptive/_tutor_bar.html.erb) occupe une ligne distincte sous le cahier dans l’espace enfant et l’atelier. Le [comportement local](../../app/javascript/meka_renderers/adaptive_supports.js) conserve les choix et le dernier indice. Replier et relire n’envoie aucune requête. L’énoncé, le bilan et la démonstration restent sur le support sans haut-parleur. Chaque étape illustrée conserve sa phrase.
- Les droits SFT restent indépendants du choix de l’écran. L’atelier utilise uniquement les pilotes autorisés. Un exercice compatible ne reçoit aucune autorisation supplémentaire.

## Tests ciblés de P29

Depuis `meka_admin/`, avec Node 22 et la base de test isolée, lancer `RAILS_ENV=test PARALLEL_WORKERS=1 bin/rails test test/integration/pupil_messages_test.rb`.

Les [tests de correspondance](../../test/support/notebook_mapping.rb) sélectionnent les références et variantes dans la cartographie. Rails utilise directement le modèle et les données de la version affichée, sans charger le fichier de cartographie pendant une séance.

Les captures à 360 px proviennent de Chrome en émulation tactile. Les contrôles sur téléphone physique et auprès d’enfants restent à faire. Le relevé `SHA256SUMS` correspond à l’intégration initiale.
