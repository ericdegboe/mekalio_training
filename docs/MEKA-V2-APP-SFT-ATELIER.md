[CRÉATION IA — DOUBLE-CHECK HUMAIN REQUIS]

# Essai des aides pédagogiques sur douze exercices

[Ouvrir l’atelier local de MEKA](http://127.0.0.1:3001/admin/supports/P03) avec un compte administrateur. L’entrée **Atelier des aides** figure aussi dans la barre de navigation. Chaque onglet démarre une séance fictive indépendante. La fiche du catalogue et ses pages sources restent accessibles dans un autre onglet.

**Éric**, réponds comme un enfant, puis choisis l’aide dans le panneau de droite. Si un geste ou un nouveau champ juste montre un progrès, conserve le support. En cas de blocage, essaie une autre présentation. Le compteur sert uniquement à annoncer la démonstration en cas d’échec persistant. Le bouton **Recommencer la séance** efface le parcours d’essai courant.

| Exercice | Essai à faire | Point à vérifier |
|---|---|---|
| [P03 · Maths CI](http://127.0.0.1:3001/admin/supports/P03) | Coche « Oui » et écris 3. Choisis les paquets, répète la réponse puis essaie de délier et refaire le paquet. | On peut compter les bâtonnets seuls et ceux du paquet séparément. Recommence pour essayer la barre de dix cases. |
| [P06 · Lecture CI](http://127.0.0.1:3001/admin/supports/P06) | Essaie « al » avec le repère mobile. Recommence avec « li » et le cache. | Le repère suit la flèche. La lettre masquée ne figure pas sur la planche. Aucune syllabe n’est cochée d’avance. Démonstration au troisième échec. |
| [P11 · Maths CP2](http://127.0.0.1:3001/admin/supports/P11) | Propose 54. Recommence, réunis les bâtonnets seuls, forme une dizaine, puis propose à nouveau 54. | Au même rang d’erreur, décomposer peut aider dans le premier cas. Dans le second, garde le paquet déjà formé. Un geste ne consomme aucun essai. Au quatrième échec, vérifie les trois temps de 48 + 16. |
| [P18 · Lecture CP2](http://127.0.0.1:3001/admin/supports/P18) | Coche les suites qui commencent par « ouvrir » et « porter ». Compare les deux ordres par ligne, puis pointe la seconde ligne. | Les quatre choix restent accessibles. Un seul choix ne consomme aucun essai. Les repères temporels et les deux suites résolues apparaissent ensemble lors de la démonstration. |
| [P22 · Maths CE1](http://127.0.0.1:3001/admin/supports/P22) | Saisis 6 et 9. Choisis la bande de jours. Avance, puis recule. | Le premier champ reste rempli. La flèche indique la date pointée. Au quatrième échec, le comptage commence le lendemain et inclut la fête. |
| [P29 · Pensée critique CE1](http://127.0.0.1:3001/admin/supports/P29) | Choisis le second message, le premier message et Afi. Passe au tableau et pointe un prénom. | La personne reste liée à ses paroles. Le récit d’un événement reste à vérifier. |
| [P35 · Maths CE2](http://127.0.0.1:3001/admin/supports/P35) | Choisis B. Aligne les rubans, coche un repère de preuve et découpe les deux rubans. Annule puis refais la découpe. | Le repère reste coché. Les découpes ne consomment aucun essai. Un second vote B déclenche la comparaison à la même échelle. |
| [P38 · Lecture CE2](http://127.0.0.1:3001/admin/supports/P38) | Choisis Fati. Essaie les repères de ligne et de colonne avec « chant » et « vendredi ». Efface-les et recommence. | Le croisement suit le geste, y compris sur une autre case. Le prénom attendu reste à chercher. L’autre aide regroupe les ateliers par jour. |
| [P44 · Maths CM1](http://127.0.0.1:3001/admin/supports/P44) | Réponds « Oui », choisis l’aide au compas. Ouvre à 5 cm et pique en A, puis à 4 cm et pique en B. Relie les points. | Le repère de preuve et le second vote sont sur le même formulaire. Un second « Oui » montre les arcs au-dessus de la base de 7 cm. |
| [P50 · Pensée critique CM1](http://127.0.0.1:3001/admin/supports/P50) | Choisis « Étape 1 » et la justification qui commence par « La règle ». Garde le tableau puis répète cet essai. Compare ensuite le fait à l’étape. | La première réponse reste cochée. La justification reste à chercher. Au troisième échec, même partiel, la démonstration confronte les deux couleurs. |
| [P57 · Lecture CM2](http://127.0.0.1:3001/admin/supports/P57) | Choisis Djeneba et compare les trois fiches. Pointe un prénom puis efface ton repère. | La note accompagne toujours les trois descriptions. Le pronom et l’objet servent ensemble lors de la démonstration. |
| [P60 · Pensée critique CM2](http://127.0.0.1:3001/admin/supports/P60) | Choisis « Dix passages comptés », « Les Lions » et « Mardi ». Répète cet essai sur les cartes puis passe au tableau. Recommence la séance en allant directement au tableau, puis aux trois questions. | Les options dépendent du support réel. Chaque parcours offre deux occasions de guider avant le troisième échec. Le titre corrigé est réservé à la démonstration. |

## Ce qui est réel

Le formulaire et les supports sont communs à l’atelier et à l’espace enfant. Le lecteur Rails calcule les actions possibles et leurs effets. Le correcteur décide de la réussite, du guidage ou de la démonstration. Les images de la démonstration sont calculées sur les données de l’exercice. La lecture audio utilise une voix française locale si elle est disponible.

Dans l’atelier, l’adulte choisit le support et la séance est rejouée en mémoire. Dans l’espace enfant local, un tuteur de test choisit une aide sur les douze révisions pilotes. Les essais dans l’espace enfant ordinaire restent des séances enregistrées. Pour essayer librement sans toucher à un profil, utilise l’atelier.

Le choix du vrai modèle et la qualité de ses explications restent à évaluer. L’atelier et le processus de rejeu acceptent uniquement les douze révisions pilotes autorisées. Les 48 autres exercices de la sélection restent hors de cet essai.

## Message à transmettre à Gemini

> Les 12 prototypes Rails sont disponibles. Dans `sft_v2/` uniquement, finalise le raccord `app_sft/1` pour P03, P18, P22, P29, P35, P38, P57 et P60 en conservant P06, P11, P44 et P50. Utilise les options renvoyées par Rails et garde les protections A et B.
>
> Dans le test d’intégration complet, exige `probe["all_12_ready"]` et les 16 parcours des huit nouvelles fiches en `app` et `app_memory`. Contrôle les deux choix parmi quatre de P18, les champs partiels, la preuve P35, le tableau P38 et les deux parcours P60. Rejoue les tests avec le vrai processus Rails et des acteurs fictifs.
>
> Sans nouvelle couche ni changement de Rails, du contrat, des catalogues, de KoniBench ou des campagnes historiques. Aucun appel payant, aucune régénération, aucun entraînement, arrêt à 12. Rends un bilan court avec les écarts éventuels.

### Historique des premiers contrôles Python sur quatre fiches

La version gelée de [MEKA-V2-CONTRAT-APP-SFT.md](../../docs/MEKA-V2-CONTRAT-APP-SFT.md) porte l’empreinte SHA-256 `98bc0ceffe9dc6c3e2f00dfb1c36b3a561b8322d6c2283edd4d838556c7c67f4`. Les constats ci-dessous datent de la première intégration sur quatre fiches, avant les correctifs de Gemini. Ils servent de cas de régression.

| Contrôle | Observation à reproduire |
|---|---|
| Client réel | Dans `test_app_sft.py`, `test_10` utilise un sous-processus simulé et appelle la sonde dans le seul cas où le fichier Rails manque. Quand il est présent, prévoir un test d’intégration local explicite. Les 8 séances classiques ont abouti avec le vrai processus. |
| Révision de prérequis | Avec `run_app_sft_session` et l’exercice exporté tel quel, P06 (élève CP2 sur CI), P11 (CE2 sur CP2) et P50 (CM2 sur CM1) sont refusés dès l’ouverture. Les trois aboutissent lorsque la classe transmise vient de `contexte_parcours_harness.classe_eleve` et l’âge de `AGE_CIBLE_BY_GRADE`. Garder `niveau_activite` et la révision de la fiche. Le graphe ne fournit pas cette situation sur P44. |
| Mémoire | L’objet `{"efficaces":["…"]}` de `test_07` donne `Liste mémoire invalide`. Le pilote emploie `[{"methode":"…","effet":"efficace","contexte":"reussi_avec_aide"}]`. Les 31 profils que le graphe et le générateur de mémoire permettent de construire sur ces quatre fiches ont été acceptés avec les bonnes classes. |
| Voix | Sur P06 en `DEMONTRER`, prendre les trois phrases de `etapes_visuelles`, puis retirer la dernière ou ajouter « Voilà. ». `validate_visual_demo_voice_alignment` accepte les trois variantes. Rails accepte uniquement les trois phrases pour les trois étapes. Contrôler aussi l’ordre et les quantités. |

## Raccord local

Sur P18, `nombre_de_choix` vaut 4 et `nombre_attendu` vaut 2. Envoyer une liste de deux références distinctes pour ce champ. Sur P35, le second vote et son repère voyagent ensemble.

Sur P60, essayer deux parcours indépendants. Le carnet initial propose les cartes ou le tableau. Depuis les cartes, le tableau est accessible. Depuis le tableau, les trois questions de vérification sont accessibles. Le passage direct au tableau rend cette dernière transition testable sans repousser le seuil. Garder le support reste possible à chaque décision.

Le [contrat gelé](../../docs/MEKA-V2-CONTRAT-APP-SFT.md) définit les événements et les cinq états. Le [processus Rails](../script/app_sft.rb) lit le catalogue de développement en lecture seule et utilise une étude fictive non enregistrée sur la base de test. Chaque requête contient le préfixe complet et se termine par une annulation de transaction. Il faut disposer des deux bases locales. La génération hors ligne ne nécessite ni serveur web ni navigateur.

Les commandes suivantes s’exécutent depuis `meka_admin/`. La première lance le processus et attend une ligne JSON par requête. Fermer son entrée pour l’arrêter.

```sh
bin/rails runner script/app_sft.rb
bin/rails test test/services/meka_v2/app_sft_contract_test.rb test/integration/support_pilots_test.rb
bin/rails test test/system/support_pilots_test.rb
```

Pour contrôler un changement de support, compare le `tour` public avant le choix à celui émis après son application. Seules les actions de la nouvelle vue sont utilisables. Toute manipulation antérieure conservée sur la planche est distincte d’un nouveau geste observé. Une nouvelle séance redémarre avec un historique vide.
