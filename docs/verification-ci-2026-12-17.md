# Vérification de la bêta CI du 17 décembre 2026

Les dix profils fictifs du même compte de démonstration ont terminé chacun les 46 niveaux. Pour chaque profil, les 149 acquis distincts sont réussis en autonomie et en bilan. Les dix tableaux de bord affichent 22/22, 12/12 et 12/12. Les données restent dans PostgreSQL local.

## Méthode

Le compte et les profils ont été créés par les formulaires. Les réponses ont été choisies en lisant les consignes et en cliquant dans le navigateur intégré et dans Chrome. Des clics sur plusieurs onglets ont été regroupés lorsque les profils avaient la même activité. Les essais n’ont utilisé aucun envoi direct de réponse à l’API, aucun remplissage de progression en base et aucun chargement des corrigés pour choisir les réponses. Les tests de code sont séparés.

| Profil | Interactions | Erreurs validées | Indices demandés | Exemple à consulter |
|---|---:|---:|---:|---|
| Aya | 449 | 2 | 0 | [Première écoute en lecture](http://127.0.0.1:4370/app/journal?child_id=1&unit=L01) |
| Boni | 448 | 1 | 0 | [Reprise après erreur](http://127.0.0.1:4370/app/journal?child_id=2&unit=M01&kind=PRAC) |
| Coco | 448 | 0 | 1 | [Demande d’indice](http://127.0.0.1:4370/app/journal?child_id=3&result=help) |
| Didi | 450 | 4 | 0 | [Blocage répété et démonstration](http://127.0.0.1:4370/app/journal?child_id=4&unit=M01&kind=PRAC) |
| Eli | 449 | 1 | 0 | [Nouvel exercice après erreur autonome](http://127.0.0.1:4370/app/journal?child_id=5&unit=M08) |
| Fifi | 448 | 1 | 0 | [Inversion de 12 et 21](http://127.0.0.1:4370/app/journal?child_id=6&unit=M13&kind=PRAC) |
| Gabi | 459 | 2 | 0 | [9 + 5 et boîte de mangues](http://127.0.0.1:4370/app/journal?child_id=7&unit=M15&kind=PRAC) |
| Hana | 448 | 1 | 0 | [8 + 5 après ajustement du vocabulaire](http://127.0.0.1:4370/app/journal?child_id=8&unit=M15&kind=PRAC) |
| Ido | 448 | 1 | 0 | [Correction ciblée sur les unités](http://127.0.0.1:4370/app/journal?child_id=9&unit=M19&kind=PRAC) |
| Jojo | 450 | 1 | 0 | [Reprise du seul acquis manqué au bilan](http://127.0.0.1:4370/app/journal?child_id=10&unit=M01&kind=ASMT) |

Le parcours principal compte 4 487 interactions, dont 2 655 en mathématiques, 1 111 en lecture et 721 en pensée critique. Gabi a ensuite réalisé 10 activités de révision libre sur M05 et M21. Le total est de 4 497 interactions, dont 4 482 réponses justes, 14 fausses et une demande d’indice. Les erreurs intermédiaires et corrections avant validation se trouvent dans les gestes.

## Contrôle du journal

Les 259 appels HTTP vers `meka-primary2-3:latest` ont tous reçu une réponse HTTP 200. Les corps de requête et de réponse ont été relus en base. Les 46 références de fiches ont été retrouvées. Les messages associés à des réponses acceptées correspondent au texte du modèle, après retrait des espaces de début et de fin. Aucune tentative ni aucun appel ne restait en attente.

| Traitement de l’interaction | Nombre |
|---|---:|
| Réponse directe de MEKA acceptée | 236 |
| Réponse de MEKA partagée dans la famille, reliée à l’appel initial | 1 245 |
| Message de secours après rejet | 23 |
| Correction par Rails | 2 993 |
| Total | 4 497 |

Les temps d’attente mesurés pour les appels au modèle vont de 790 à 7 605 ms. La médiane est de 1 492 ms. Le 95ᵉ centile est de 3 014 ms. Ces mesures concernent ce Mac et ce scénario de démonstration.

## Points à relire

- Les [23 rejets](http://127.0.0.1:4370/app/journal?exchange=rejected) incluent 20 faux positifs sur les formulations avec « solution » et le signe inférieur. Les trois autres motifs enregistrés sont une solution dévoilée, une démonstration incomplète et un calcul signalé comme contradictoire. Pour ce dernier, la somme de trois termes était juste, mais le modèle confondait valeur et nombre de pièces. Les contrôles ont été affinés sans réécrire l’historique.
- Le modèle a évoqué des mains sur M01 et des cailloux sur M15. Les messages historiques restent consultables. Des contrôles ont été ajoutés et la scène des mangues est précisée dans la demande. La tentative 3396 d’Hana illustre le guidage obtenu après correction.
- Les essais ont couvert 453 codes d’activité distincts sur 1 008, dont toutes les notions. Les variantes restantes et les rappels à J+3 n’ont pas tous été parcourus dans un navigateur. Les règles de rappel ont été testées avec des dates contrôlées dans les tests automatisés.
- Le navigateur a été vérifié aux formats téléphone, tablette et ordinateur. La synthèse vocale française a été écoutée sur une consigne de maths. Les dictées ont été parcourues avec la transcription adulte. Les exercices sont des adaptations tactiles de fiches encore marquées « À relire ». La validation pédagogique auprès d’enfants et d’enseignants reste à faire.

La suite complète de Rails a terminé avec **143 tests, 15 941 assertions, aucun échec, aucune erreur et aucun test ignoré**. Ces tests utilisent la base de test et un transport contrôlé pour les appels au modèle.
