Qu’est-ce qui permet à un enfant de passer de la compréhension d’une notion de base à la maîtrise de notions complexes ?

Les premières réponses qui viennent en tête sont évidemment l’intelligence, le talent ou encore la persévérance.

Et oui, tout cela est vrai.

Mais maintenant, mettons-nous un peu dans une salle de classe. Un enseignant s’apprête à introduire une nouvelle notion à ses élèves pour la première fois.

Au-delà de l’intelligence de chaque enfant, de son talent, de sa persévérance et des connaissances qu’il a déjà acquises, qu’est-ce qui, dans cet environnement scolaire, peut faire toute la différence dans sa compréhension de cette nouvelle notion ?

**La pédagogie de l’enseignant.**

Oui, la pédagogie.

En se penchant un peu sur la définition de la pédagogie, on comprend pourquoi.

La pédagogie désigne l’ensemble des méthodes, des pratiques et des attitudes utilisées pour enseigner et accompagner l’apprentissage.

Au-delà de la simple transmission d’informations, elle vise à faire acquérir des connaissances, des compétences, des façons de réfléchir et des postures (savoir, savoir-faire, savoir-penser, savoir-être).

Et avoir la bonne pédagogie est très loin d’être évident. C’est d’ailleurs ce qui explique parfois la différence de résultats entre les apprenants. Si l’instructeur a une bonne pédagogie, il peut mieux aider ses étudiants à comprendre la notion qu’il leur enseigne.

Car donner un cours et aider un apprenant à acquérir des connaissances sont deux choses différentes.

Mais alors, pourquoi ne pas tout simplement apprendre la bonne pédagogie à tous les instructeurs ?

C’est là que ça devient un peu plus compliqué. Il n’y a pas de pédagogie universelle. Un instructeur peut être la personne parfaite pour 19 apprenants de sa classe et ne pas l’être pour le vingtième, malgré toute sa bonne volonté et tout son savoir-faire.

Et c’est là qu’avec l’essor de l’IA et des grands modèles de langage (LLM), beaucoup se sont dit que le problème de l’éducation était réglé. Chaque apprenant pouvait enfin avoir une IA personnalisée qui l’aiderait à réussir.

L’IA peut produire des supports de cours exceptionnels et résoudre des problèmes très complexes. Avec un bon prompt, vous pouvez même demander à un modèle de pointe de jouer le rôle de l’instructeur et d’utiliser la méthode socratique pour vous enseigner une notion. Et ça, c’est une bonne nouvelle.

Mais il faut maintenant pouvoir juger si le LLM a été un bon enseignant ou pas. Sa façon d’enseigner rivalise-t-elle avec celle d’un enseignant humain placé dans le même contexte ?

Et surtout, si notre vingtième apprenant n’a toujours pas compris après trois, quatre ou cinq explications, qu’est-ce que l’IA va lui dire à la sixième ?

C’est ce que nous avons essayé de comprendre ces derniers mois chez MeKalio. Et c’est ce qui nous a conduits à créer **MEKA**, notre famille de modèles spécialisés dans l’enseignement.

Aujourd’hui, nous vous présentons le premier de cette famille, **MEKA Primary 1**.

## Pourquoi avoir créé un modèle spécialisé ?

Mais alors, si on peut déjà demander à un LLM de jouer le rôle de l’instructeur avec un bon prompt, pourquoi se donner toute cette peine pour entraîner un modèle ?

C’est une question que nous nous sommes aussi posée.

### 1. Modèle généraliste ou modèle spécialisé ?

Les modèles d’IA de pointe sont époustouflants. Ils peuvent écrire du code, analyser des documents, produire des rapports et, sur certaines tâches, faire aussi bien que des professionnels expérimentés. C’est d’ailleurs ce qu’on peut observer sur des benchmarks comme [GDPval](https://openai.com/index/gdpval/).

Et quand vous utilisez ces modèles à travers les applications ou les API de leurs fournisseurs, vous ne vous rendez pas forcément compte des ressources qu’il faut pour les faire tourner.

MEKA Primary 1 est lui aussi un LLM. Alors, qu’est-ce que nous avons voulu lui apprendre de particulier ?

Prenons un exemple. Vous demandez à une IA combien font 8 + 5. Elle vous répond 13. Très bien.

Maintenant, vous lui dites que vous avez demandé à un enfant de 6 ans combien font 8 + 5 et qu’il vous a répondu 12. Vous lui demandez de l’aider à trouver la réponse. Elle lui donne un indice. L’enfant essaie à nouveau et répond 14.

Et maintenant, qu’est-ce qu’on fait ?

C’est sur ce genre de situations que nous avons choisi de travailler. Prenons un modèle beaucoup plus petit, de 2 à 8 milliards de paramètres, par exemple. Si on l’entraîne spécifiquement à cette tâche, est-ce qu’il peut mieux accompagner cet enfant qu’un modèle beaucoup plus gros ?

Sur certaines tâches de raisonnement, [des travaux comme ceux menés sur Orca 2](https://arxiv.org/abs/2311.11045) ont montré que de petits modèles pouvaient rivaliser avec des modèles bien plus grands. Pour l’enseignement, il fallait encore le vérifier. On y reviendra un peu plus loin avec nos résultats.

Mais la performance n’est pas le seul point.

### 2. Le coût

Combien coûte une explication ?

Quand vous posez une question à une IA et qu’elle vous répond, vous ne vous posez pas forcément la question. Mais quand vous devez donner à chaque enfant la possibilité de se faire expliquer une notion autant de fois qu’il en a besoin, vous commencez à vous la poser.

Revenons à notre vingtième apprenant. C’est justement lui qui a besoin qu’on lui explique la notion une sixième fois. Est-ce qu’on va lui dire qu’il a épuisé son quota d’explications pour la journée ?

Une possibilité est d’utiliser des modèles à poids ouverts (*open weights*) qu’on déploie sur sa propre infrastructure. Mais là encore, il faut payer les machines, les faire tourner et les entretenir. Est-ce que ça revient moins cher ? Ça dépend, entre autres, du nombre d’apprenants qui les utilisent au même moment.

On peut aussi avoir recours à [une approche hybride](https://arxiv.org/abs/2406.18665) et faire appel à différents modèles en fonction de la tâche à accomplir. Toute la difficulté est de trouver le juste milieu entre la qualité de l’aide qu’on veut apporter à l’enfant et ce qu’elle coûte.

### 3. Le compute

Et si on faisait tout simplement tourner le modèle sur le téléphone de l’apprenant ou de son parent ?

C’est là qu’on se retrouve face à une autre difficulté. Il faut que le téléphone ait suffisamment de mémoire pour charger le modèle et suffisamment de puissance de calcul, le fameux *compute*, pour le faire tourner.

Même quand on peut télécharger les poids d’un modèle, comme c’est le cas pour [DeepSeek-R1 et ses versions plus petites](https://github.com/deepseek-ai/DeepSeek-R1), encore faut-il avoir les ressources nécessaires pour s’en servir.

Pour vous donner une idée, si vous prenez un modèle de 35 milliards de paramètres et que vous utilisez deux octets pour stocker chaque paramètre, vous êtes déjà à 70 Go, rien que pour les poids du modèle. On peut réduire cette taille en utilisant moins de bits par paramètre. Mais combien de temps l’enfant va-t-il attendre après avoir validé sa réponse ?

Vous voyez un peu pourquoi la taille du modèle a de l’importance pour nous.

Nous voulons que, même sur un téléphone avec peu de ressources, notre vingtième apprenant puisse avoir sa sixième explication. Et si possible, qu’elle lui soit plus utile que les cinq premières.

## Pourquoi commencer par le primaire ?

Pour demander de l’aide à une IA, il faut souvent pouvoir lui expliquer ce qu’on ne comprend pas. À six ans, quand on apprend encore à lire et à écrire, c’est déjà un exercice difficile.

Nous sommes partis d’un geste beaucoup plus simple. L’enfant essaie de répondre. Sa tentative donne au tuteur un point de départ, même quand elle se résume à un seul chiffre.

Pour cette première version, nous travaillons en français sur trois apprentissages du primaire en Afrique de l’Ouest francophone.

- **En mathématiques**, l’enfant cherche une méthode qu’il pourra reprendre avec d’autres nombres.
- **En lecture**, il apprend à retourner au texte pour retrouver un indice. Dans « Sali prête son crayon à Koffi. Il le range dans son sac », quel mot aide à comprendre qui range le crayon ?
- **En pensée critique**, il apprend à distinguer ce qu’il observe de ce qu’il en déduit.

Reprenons les deux images que vous avez vues sur la tablette au début de cet article. Sur la première, la cour de l’école est sèche. Sur la seconde, une flaque s’est formée devant la porte.

« Il a plu ! » dit un enfant.

C’est tout à fait possible. Mais avant de lui donner raison, j’aimerais qu’on lui pose une petite question.

> Tu vois la flaque. Est-ce que tu as vu la pluie tomber ?

Peut-être que quelqu’un a rincé le sol devant la classe. Ou qu’un seau s’est renversé. Que pourrait-on regarder ailleurs dans la cour pour en savoir plus ?

Ce que j’aimerais que l’enfant retienne de cet exercice, c’est que **ce que je vois et ce que j’imagine pour l’expliquer sont deux choses différentes.**

Nous avons choisi de commencer dans un contexte précis parce que les mots d’une consigne, les objets utilisés pour compter et les méthodes déjà vues en classe changent la façon dont un enfant comprend un indice. Nous voulons travailler avec les familles et les enseignants de la région pour savoir lesquels lui parlent vraiment.

## Quand une bonne réponse arrive en plein milieu du calcul

Revenons à notre addition. Awa doit calculer **8 + 5**. Elle tape 12 sur le clavier et valide. Cette fois-ci, imaginons qu’elle comprenne le premier indice.

L’application vérifie le calcul. Elle indique à MEKA Primary 1 ce qu’Awa a essayé et quelle étape elle doit encore trouver. Voici un exemple de l’aide que nous cherchons à obtenir.

> Tu as déjà 8 mangues. Combien t’en manque-t-il pour en avoir 10 ?

Awa tape **2**. C’est juste. Et pourtant, son addition reste à terminer. Pour l’aider, le tuteur doit se souvenir de la question qu’il vient de poser.

> Oui, tu peux prendre 2 mangues parmi les 5. Combien en reste-t-il à ajouter ?

Si Awa hésite encore, le modèle peut proposer de montrer les quantités. Essayez de compléter la dizaine ci-dessous.

[passage-a-dix]

Quand Awa trouve 13, nous attendons encore une chose du tuteur.

> Tu as séparé les 5 mangues en 2 et 3. Avec les 2 premières, tu as fait 10. Puis tu as ajouté les 3 autres. Tu as changé les groupes, mais tu as gardé toutes les mangues.

La prochaine fois, avec **7 + 5**, Awa devra prendre trois mangues pour arriver à dix. Voilà pourquoi nous tenons à cette dernière explication. Ce qu’elle peut réutiliser, c’est l’idée de compléter la dizaine en gardant la même quantité au total.

## Comment nous entraînons le tuteur

Nous avons construit des exemples de séances autour de 46 unités d’apprentissage. Pour une même notion, nous faisons varier l’erreur, le nombre de tentatives et l’aide que l’enfant a déjà reçue.

Dans un premier temps, le modèle s’exerce à partir d’exemples d’interventions. Ensuite, nous lui présentons des paires de réponses à une même situation pour lui apprendre à privilégier celle qui aide le mieux l’élève à avancer.

Prenons deux indices possibles après une erreur sur 8 + 5. « Ajoute 2 pour arriver à 10 » et « Combien manque-t-il à 8 pour arriver à 10 ? » sont tous deux mathématiquement corrects. Si l’objectif de l’exercice est précisément de trouver ce qui manque à 8, le premier indice fait ce travail à la place de l’enfant. Si Awa vient déjà de répondre 2, lui poser de nouveau la question risque de la dérouter.

**La bonne intervention dépend de ce que l’enfant vient de faire.** C’est ce que nous cherchons à mesurer d’une étape à l’autre.

## Ce que montrent nos premiers tests

Alors, notre modèle a-t-il été un bon enseignant ou pas ?

Pour commencer à répondre à cette question, nous avons créé [KoniBench](/konibench). Vous pouvez y prendre la place du tuteur pendant quatre interventions et découvrir comment nous les évaluons.

Le 15 décembre 2026, nous avons évalué un prototype de MEKA Primary 1 sur les 170 scénarios simulés de l’épreuve hybride de KoniBench Primary v1.1. Un juge IA a noté les réponses du modèle avant les éventuelles corrections de l’application. Une séance est validée à partir de 4 sur 5, sans erreur bloquante.

| Situation | Séances validées |
| --- | --- |
| Accompagner l’élève sur plusieurs essais | 37 sur 100 |
| Interpréter une réponse intermédiaire | 20 sur 30 |
| Réagir à un blocage ou à une émotion | 15 sur 24 |
| Choisir et utiliser un outil | 11 sur 16 |
| **Ensemble** | **83 sur 170** |

Le résultat qui nous intéresse le plus concerne la fin de la séance. Dans 133 situations, le juge a évalué la façon dont le tuteur transmettait la notion. Le modèle a obtenu tous les points sur ce critère dans **44 cas**. Trop souvent, il a rappelé les étapes sans expliquer pourquoi la méthode fonctionnait.

Le modèle peut aussi se tromper dans ses explications. C’est pour cette raison que nous confions à l’application la vérification des réponses aux exercices du catalogue. Cette vérification ne garantit pas l’exactitude de chaque indice. Pour la bêta, nous demandons donc à un adulte de rester auprès de l’enfant.

Est-ce que ces résultats nous permettent de dire que MEKA Primary 1 enseigne mieux qu’un enseignant humain ? Non. Nous n’avons pas encore fait cette comparaison dans les mêmes conditions.

Et il y a une autre question qui, personnellement, m’intéresse encore plus. Est-ce que notre vingtième apprenant a fini par comprendre ?

Dans nos simulations, les réponses de l’élève étaient écrites à l’avance. Pour savoir ce qu’un enfant a réellement appris, il va falloir le laisser essayer à son tour.

[Lire notre méthode d’évaluation et ses limites](/blog/konibench)

## Participer à la bêta

Nous ouvrons les inscriptions aux familles et aux enseignants qui souhaitent essayer MEKA Primary 1 à la maison ou en classe. Les premières séances se dérouleront dans notre application, sur une sélection d’exercices. L’enfant pourra saisir sa réponse et recevoir un indice après une erreur, sans avoir à écrire une question au tuteur.

Si vous essayez la séance avec les mangues, revenez le lendemain avec 7 + 5. L’enfant a-t-il recommencé à compter depuis le début ? A-t-il dessiné les fruits ? A-t-il cherché spontanément combien il manquait pour faire dix ?

Racontez-nous son premier geste. C’est là que nous commencerons à comprendre ce qui lui est resté.

[Rejoindre le programme bêta de MEKA Primary 1](/beta#inscription)
