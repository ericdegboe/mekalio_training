# Pilote CI avec mémoire individuelle

Le 18 décembre 2026, Aya et Boni ont parcouru les trois matières dans la démo locale. Les actions ont été réalisées dans le navigateur par clics sur les commandes de l’application. Aucun envoi direct de réponses aux routes Rails, aucune insertion de résultats en base. La campagne `memoire-ci-v1` a son propre historique. Les exercices, le matériel, la vérification des réponses et le modèle Ollama `meka-primary2-3:latest` sont ceux de la bêta. Les deux profils de démonstration ont fait des erreurs volontaires.

## Où relire les résultats

Ouvrir le [journal du pilote](http://127.0.0.1:4370/app/journal?campaign=pilot) dans la famille de démonstration. Les filtres donnent accès aux [rappels](http://127.0.0.1:4370/app/journal?campaign=pilot&recall=yes), aux [ateliers conservés](http://127.0.0.1:4370/app/journal?campaign=pilot&recall=carry), aux [quatrièmes erreurs](http://127.0.0.1:4370/app/journal?campaign=pilot&errors=4) et aux [réponses écartées](http://127.0.0.1:4370/app/journal?campaign=pilot&exchange=rejected). Sur une même tentative, la dernière phrase affichée peut avoir remplacé le rappel initial après un geste. Lire l’appel « Affichage » pour retrouver la première phrase.

## Première série avec Aya et Boni

Chaque enfant a fait quatre exercices distincts par matière et une reprise ciblée par matière. Cela donne 12 fiches distinctes et 30 passages achevés. On compte 13 réussites directes, 13 réussites avec aide et 4 démonstrations. Les 62 interactions se répartissent en 26 réponses justes, 30 erreurs et 6 demandes d’aide ou de changement.

| Matière | Passages | Erreurs finales soumises | Démonstrations | Appels acceptés | Appels écartés |
|---|---:|---:|---:|---:|---:|
| Mathématiques | 10 | 11 | 1 | 34 | 6 |
| Lecture | 10 | 7 | 1 | 21 | 4 |
| Pensée critique | 10 | 12 | 2 | 26 | 7 |
| Total | 30 | 30 | 4 | 81 | 17 |

Les 98 appels ont reçu une réponse HTTP 200. Ils comprennent 2 choix contraints, 26 conclusions et 70 paroles sur le matériel, dont 35 après geste. Neuf paroles concernent une étape vérifiée. Les 36 interventions sur erreur ou demande d’aide comprennent 10 conservations du matériel, 4 changements demandés et 3 changements pour blocage. Dix interventions ont utilisé une réussite antérieure, cinq pour aider et cinq pour conclure. Pour huit rappels, MEKA a fourni la formulation retenue. Deux ont nécessité le secours de Rails.

## Cas à examiner

- Sur 9 + 2, les deux enfants répondent 10. Aya retrouve sa boîte de dix (17656) et Boni sa piste (17657), suivant leurs gestes sur 9 + 5. La première phrase d’Aya dévoilait 11 et a été écartée. Celle de Boni reprenait les cinq pas sans distinguer clairement l’ancien calcul du nouveau.
- Sur 12 − 5, le rappel d’Aya cite 8 + 5 (17662), celui de Boni cite 9 + 2 (17668). Le 8 + 5 de Boni était une démonstration, donc exclu des réussites.
- Dans la reprise de 9 + 5, les réponses 3 puis 4 sur les fruits du bas restent dans l’atelier (17704). Après 13, la boîte et les quatre fruits restent visibles (17707). La conclusion d’Aya (17708) reprend le passage par dix et celle de Boni (17710) les cinq pas.
- Le premier « ballon » d’Aya (17678) a reçu une explication erronée sur « om ». La reprise (17701) contenait encore une comparaison confuse. Des contrôles et tests ciblés couvrent ces deux formulations. Le dernier passage de Boni (17711) a bien associé « on » et « ballon ».
- En pensée critique, la réponse sur la machine à cartes a d’abord confondu les deux ateliers (17694). La conclusion de Boni (17700) explique que le carré rouge vérifie une seule règle. Une consigne hors écran avec une ardoise a été acceptée (17692), puis interceptée lors de la reprise (17703).

## Limites de la première série

Le code a évolué pendant le pilote. Les chiffres incluent les essais antérieurs aux corrections. Pendant une modification, une erreur de syntaxe a empêché le départ de trois appels de parole, deux gestes (17693 et 17694) et un affichage (17695). Le journal garde les observations. Le cas du jeton blanc a été repris jusqu’à la quatrième erreur (17706), avec une démonstration de secours. Aucun historique n’a été réécrit.

La conservation des objets vaut entre deux essais dans la même page. Un rechargement restaure le parcours et les échanges, puis réinitialise le matériel. La petite sélection ne mesure ni l’apprentissage réel ni la qualité des 1 008 variantes. Avant une campagne plus large, contrôler en priorité les rappels qui mélangent les anciennes quantités et les nouvelles, et les indices qui associent une règle à un mauvais objet.

## Complément sur les quatre profils

Aya et Boni ont repris les cas manquants. Coco et Didi ont suivi le pilote complet. Les réponses et les manipulations ont été saisies par clics dans le navigateur. Seule la file d’exercices de la démo a été prolongée. Les critères de correction et les réponses antérieures sont inchangés.

**Les 48 combinaisons sont couvertes.** Chaque numéro ouvre le journal de la fiche et désigne la dernière interaction du passage. Les trois premières colonnes d’erreurs se terminent par une réussite, la quatrième par une démonstration. Les erreurs ont été recomptées depuis le premier essai de chaque passage et comparées au compteur enregistré. Les demandes d’aide et les manipulations ne comptent pas. Le filtre « Erreur n° » du journal retrouve une erreur en cours de passage, même si d’autres erreurs ont suivi.

| Profil | Matière | 1 erreur | 2 erreurs | 3 erreurs | 4 erreurs |
|---|---|---|---|---|---|
| Aya | Lecture | [17667](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=1&item_code=L01.1-PRAC-1#tentative-17667), [17672](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=1&item_code=L01.1-PRAC-2#tentative-17672), [17677](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=1&item_code=L12.3-PRAC-1#tentative-17677) | [17755](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=1&item_code=L12.3-PRAC-2#tentative-17755) | [17771](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=1&item_code=L01.1-IND-1#tentative-17771) | [17783](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=1&item_code=L12.2-PRAC-2#tentative-17783) |
| Aya | Mathématiques | [17659](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=1&item_code=M15.1-PRAC-2#tentative-17659) | [17655](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=1&item_code=M15.1-PRAC-1#tentative-17655), [17708](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=1&item_code=M15.1-PRAC-1#tentative-17708) | [17724](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=1&item_code=M15.2-PRAC-2#tentative-17724) | [17741](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=1&item_code=M16.1-ASMT-1#tentative-17741) |
| Aya | Pensée critique | [17684](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=1&item_code=PC01.1-PRAC-1#tentative-17684), [17688](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=1&item_code=PC01.1-PRAC-2#tentative-17688), [17698](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=1&item_code=PC03.2-PRAC-1#tentative-17698) | [17804](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=1&item_code=PC01.1-IND-1#tentative-17804) | [17821](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=1&item_code=PC01.2-IND-1#tentative-17821) | [17835](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=1&item_code=PC03.2-IND-1#tentative-17835) |
| Boni | Lecture | [17759](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=2&item_code=L12.3-PRAC-2#tentative-17759) | [17766](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=2&item_code=L01.1-IND-1#tentative-17766) | [17784](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=2&item_code=L12.2-PRAC-2#tentative-17784) | [17683](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=2&item_code=L12.2-PRAC-1#tentative-17683) |
| Boni | Mathématiques | [17658](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=2&item_code=M15.1-PRAC-2#tentative-17658), [17710](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=2&item_code=M15.1-PRAC-1#tentative-17710) | [17720](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=2&item_code=M15.2-PRAC-2#tentative-17720) | [17738](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=2&item_code=M16.1-ASMT-1#tentative-17738) | [17666](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=2&item_code=M15.2-PRAC-1#tentative-17666) |
| Boni | Pensée critique | [17700](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=2&item_code=PC03.2-PRAC-1#tentative-17700) | [17802](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=2&item_code=PC01.1-IND-1#tentative-17802) | [17820](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=2&item_code=PC01.2-IND-1#tentative-17820) | [17695](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=2&item_code=PC01.2-PRAC-1#tentative-17695), [17706](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=2&item_code=PC01.2-PRAC-1#tentative-17706) |
| Coco | Lecture | [17765](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=3&item_code=L01.1-PRAC-1#tentative-17765) | [17785](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=3&item_code=L01.1-PRAC-2#tentative-17785) | [17794](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=3&item_code=L12.3-PRAC-1#tentative-17794) | [17805](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=3&item_code=L12.2-PRAC-1#tentative-17805) |
| Coco | Mathématiques | [17719](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=3&item_code=M15.1-PRAC-1#tentative-17719) | [17727](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=3&item_code=M15.1-PRAC-2#tentative-17727) | [17743](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=3&item_code=M15.2-PRAC-1#tentative-17743) | [17753](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=3&item_code=M16.1-PRAC-1#tentative-17753) |
| Coco | Pensée critique | [17815](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=3&item_code=PC01.1-PRAC-1#tentative-17815) | [17829](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=3&item_code=PC01.1-PRAC-2#tentative-17829) | [17838](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=3&item_code=PC01.2-PRAC-1#tentative-17838) | [17847](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=3&item_code=PC03.2-PRAC-1#tentative-17847) |
| Didi | Lecture | [17808](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=4&item_code=L12.2-PRAC-1#tentative-17808) | [17792](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=4&item_code=L12.3-PRAC-1#tentative-17792) | [17787](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=4&item_code=L01.1-PRAC-2#tentative-17787) | [17772](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=4&item_code=L01.1-PRAC-1#tentative-17772) |
| Didi | Mathématiques | [17746](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=4&item_code=M15.2-PRAC-1#tentative-17746) | [17756](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=4&item_code=M16.1-PRAC-1#tentative-17756) | [17725](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=4&item_code=M15.1-PRAC-1#tentative-17725) | [17742](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=4&item_code=M15.1-PRAC-2#tentative-17742) |
| Didi | Pensée critique | [17841](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=4&item_code=PC03.2-PRAC-1#tentative-17841) | [17846](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=4&item_code=PC01.2-PRAC-1#tentative-17846) | [17831](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=4&item_code=PC01.1-PRAC-2#tentative-17831) | [17822](http://127.0.0.1:4370/app/journal?campaign=pilot&child_id=4&item_code=PC01.1-PRAC-1#tentative-17822) |

### Nouvelle série seule

Les interactions 17712 à 17848 ajoutent 45 passages, dont 15 pour les deux premiers profils et 30 pour les deux suivants. Les 137 réponses comprennent 101 erreurs et 36 bonnes réponses. Le parcours a abouti à 6 réussites immédiates, 30 réussites après erreur et 9 démonstrations.

| Matière | Passages | Erreurs | Démonstrations | Appels acceptés | Appels écartés |
|---|---:|---:|---:|---:|---:|
| Mathématiques | 14 | 32 | 3 | 51 | 5 |
| Lecture | 16 | 35 | 3 | 50 | 8 |
| Pensée critique | 15 | 34 | 3 | 43 | 10 |
| Total | 45 | 101 | 9 | 144 | 23 |

Les 167 appels à `meka-primary2-3:latest` ont chacun une requête et une réponse HTTP 200 enregistrées. Les 129 appels de parole comprennent 28 réactions à un geste. Chaque observation nécessitant une parole a son échange. Deux félicitations génériques ont réutilisé une réponse existante (17758 et 17807). La base conserve le lien vers l’appel d’origine.

L’application a conservé l’atelier 50 fois, dont 8 fois pour une démonstration. Elle a changé d’approche 11 fois après blocage. Les 16 rappels pointent tous vers une réussite antérieure du même profil. Sur 17759, Boni retrouve la méthode de l’histoire du bonjour pour repérer qui roule la boule.

### Explications à relire

Sur les neuf nouvelles démonstrations, deux formulations de MEKA ont été retenues (17742 et 17847). L’application a remplacé les sept autres. Cinq ont été classées comme incomplètes, une comme exemple sonore hors fiche et une comme contradiction sur le son. Ces décisions techniques méritent une revue pédagogique.

- Sur 17741, MEKA propose de reculer de trois depuis 15 pour résoudre 16 − 9. La correction affichée passe par 10 et aboutit à 7. Sur 17835, MEKA élimine les mauvais choix sans nommer la bonne carte. Le texte de secours montre le tambour sur fond bleu.
- Deux rejets semblent excessifs. MEKA explique correctement la graphie « om » dans « ombre » (17783) et situe la feuille sur le panier de gauche (17822).
- Des phrases acceptées contredisent encore le matériel. Pour 8 + 3, MEKA décrit une boîte pleine avec neuf mangues (17718), puis trois mangues restantes au lieu d’une (17721). Pour 8 + 5, il décrit une boîte pleine avec huit mangues (17735). Relire la réponse à l’affichage avant les réactions aux gestes.

### Cumul des deux séries

Les 75 passages sur 20 fiches distinctes se répartissent entre 20 passages sans erreur, 17 avec une erreur, 13 avec deux, 12 avec trois et 13 avec quatre. Les 199 interactions comprennent 131 réponses fausses, 62 justes et 6 demandes d’aide ou de changement. Les 265 appels enregistrés comptent 225 acceptations et 40 rejets. Les trois observations sans appel de la première série restent identifiées ci-dessus. La couverture porte sur les profils, les matières et les nombres d’erreurs. Elle ne mesure ni la réussite d’enfants réels ni la couverture de chaque fiche du catalogue.
