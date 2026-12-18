Qu’est-ce qui permet à un enfant de passer de la compréhension d’une notion de base à la maîtrise de notions complexes ?

Les premières réponses qui viennent en tête sont évidemment l’intelligence, le talent ou encore la persévérance.

Maintenant, mettons-nous dans un cadre de classe. Un enseignant s’apprête à introduire une nouvelle notion à ses élèves pour la première fois. Au-delà de l’intelligence de chaque enfant, de son talent, de sa persévérance et des connaissances qu’il a déjà acquises, qu’est-ce qui, dans cet environnement scolaire, peut faire toute la différence dans sa compréhension de cette nouvelle notion ?

**La pédagogie de l’enseignant.** En se penchant un peu sur la définition de la pédagogie, on comprend pourquoi. La pédagogie désigne un ensemble de méthodes, de pratiques et d’attitudes utilisées pour enseigner et accompagner l’apprentissage. Au-delà de la simple transmission d’informations, elle vise à faire acquérir des connaissances, des compétences, des façons de réfléchir et des postures (savoir, savoir-faire, savoir-penser, savoir-être).

Et avoir la bonne pédagogie est très loin d’être évident. C’est d’ailleurs ce qui explique parfois la différence de résultats entre les apprenants. Si l’instructeur a une bonne pédagogie, il peut aider ses étudiants à s’approprier les notions qu’il leur enseigne, à les maîtriser et à les mobiliser de façon autonome dans des situations nouvelles. Car donner un cours, aider un apprenant à résoudre un exercice et s’assurer qu’il a acquis les connaissances qu’on voulait lui transmettre sont trois choses différentes.

C’est pour cela que chez MeKalio, nous travaillons sur **MEKA**, une famille de modèles d’IA spécialisés dans l’enseignement. Et aujourd’hui, nous vous présentons le premier de cette famille, **MEKA Primary One**, dont les premiers résultats sont encourageants.

Nous avons évalué plusieurs modèles en utilisant [KoniBench Primary v1.1](/konibench).

[comparatif-meka-primary-one]

- Parmi les six modèles de la catégorie « Local », **MEKA Primary One arrive en tête avec une moyenne de 3,10/5**. Il devance de 0,48 point le deuxième, Gemma 4 E4B (2,62/5).
- Quand on ajoute les six modèles cloud, dont ceux d’OpenAI, d’Anthropic et de Google, **MEKA Primary One se classe 7ᵉ sur 12**, à 0,19 point de DeepSeek V4.1 Flash (3,29/5).

## 1. Pourquoi avoir construit un modèle spécialisé en pédagogie ?

Comme on l’a vu plus haut, la pédagogie de l’enseignant peut faire toute la différence. Et ce qui complique un peu les choses, c’est qu’une explication qui a permis à 19 élèves d’une classe de comprendre une notion peut ne pas avoir aidé le vingtième.

En Afrique de l’Ouest, nous avons encore beaucoup de défis à relever dès le primaire. D’après les résultats du [PASEC 2024](https://api-services.pasec.confemen.org/uploads/pasec2024/RESUME_EXECUTIF-PASEC2024-PRIMAIRE-FR-1792710078491-243607605.pdf#page=23), en fin de primaire, environ 74 % des élèves au Bénin, 76 % au Togo et 77 % en Côte d’Ivoire n’atteignaient pas le seuil minimal de compétences en mathématiques.

Et pourtant, c’est sur ces bases que ces enfants vont devoir s’appuyer pour la suite de leur scolarité.

Alors, comment peut-on, grâce à l’IA, aider chaque enfant à acquérir ces bases ? C’est la question qu’on s’est posée au début de nos travaux de recherche. Et dès le départ, nous avions deux objectifs.

### La performance

Les grands modèles de langage (LLM) sont époustouflants. Ils peuvent produire des supports de cours, jouer le rôle d’un enseignant et résoudre des problèmes mathématiques extrêmement complexes. En septembre 2026, OpenAI a même publié une [proposition de démonstration pour le problème de Navier-Stokes](https://openai.com/index/navier-stokes-solution/), l’un des sept problèmes du millénaire. Et c’est l’un de ses modèles internes qui l’a produite.

Alors, est-ce qu’un LLM peut aider un enfant à trouver la bonne réponse à un exercice ? Bien sûr que oui. Est-ce qu’il peut aussi se rendre compte que l’enfant n’a pas compris et trouver une autre façon de lui expliquer la notion ? Oui, il peut le faire aussi.

Mais est-ce qu’il y arrive à tous les coups ? Et quand l’enfant finit par trouver la bonne réponse, est-ce que ça veut forcément dire qu’il a acquis la compétence visée ?

Maintenant, pour savoir ce que l’enfant a réellement appris, il faut aussi le voir à l’œuvre. Si demain on lui donne un autre exercice qui fait appel à la même notion, est-ce qu’il saura le résoudre tout seul ?

### Le coût

À quoi servirait d’avoir construit un excellent pédagogue si les enfants qui en ont le plus besoin ne pouvaient pas se permettre de l’utiliser ?

Si notre vingtième élève n’a toujours pas compris après cinq explications, est-ce qu’on va lui dire qu’il a épuisé son quota pour la journée ?

Nous voulions que chaque enfant puisse avoir son propre enseignant avec lui, sur son téléphone, sa tablette ou son ordinateur. Et idéalement, qu’il puisse l’utiliser gratuitement.

D’où l’intérêt pour nous d’entraîner un modèle plus petit, spécialisé en pédagogie, qui puisse fonctionner directement sur l’appareil de l’enfant. On évite ainsi de faire appel à un serveur chaque fois qu’il a besoin d’une explication.

Nous disposons également d’une version cloud.

## 2. Comment avons-nous construit MEKA Primary One ?

Quand on crée un modèle de langage à partir de zéro, on lui fait d’abord lire énormément de textes. On lui donne le début d’une phrase et on lui demande d’en prédire la suite. À force de faire cet exercice, le modèle apprend comment les mots s’emploient et comment les phrases se construisent. Il acquiert aussi des connaissances sur le monde. C’est ce qu’on appelle le **préentraînement**.

Et comme vous vous en doutez, préparer et entraîner un tel modèle peut prendre plusieurs années et coûter des millions de dollars.

Nous avons donc décidé de partir d’un modèle à poids ouverts (*open weights*). Nous avons choisi [Gemma 4 E4B](https://huggingface.co/google/gemma-4-E4B-it) de Google.

Alors, qu’est-ce qu’on lui a appris, nous ?

### Le fine-tuning

Nous avons constitué des corpus d’exercices et d’échanges simulés entre élèves et enseignants en nous inspirant des réalités du primaire en Afrique de l’Ouest francophone. Nous nous en sommes servis pour entraîner le modèle à repérer ce que l’enfant n’a pas compris, à adapter ses explications et à l’aider à retenir la notion enseignée.

### La Direct Preference Optimization (DPO)

Pour une même situation, on peut avoir plusieurs réponses tout à fait justes. Mais laquelle aidera le mieux l’enfant à comprendre ? Nous avons comparé les réponses deux à deux et indiqué au modèle celle que nous préférions sur le plan pédagogique. C’est à partir de ces préférences que nous avons poursuivi son entraînement.

[comparatif-meka-gemma]

## 3. Et après MEKA Primary One ?

Nous avons commencé par le primaire. Mais notre vision ne s’arrête pas là. L’enfant qui apprend aujourd’hui à faire ses premières additions aura aussi besoin qu’on l’aide à comprendre une équation au collège et, peut-être un jour, les probabilités à l’université.

Nous voulons donc, au fil des prochaines versions de MEKA, accompagner aussi les élèves du secondaire et les étudiants à l’université.

Et vous vous souvenez du préentraînement dont on parlait un peu plus haut ? Dans un avenir très proche, nous voulons **préentraîner nous-mêmes un modèle de la famille MEKA à partir de zéro**. Nous pourrons ainsi choisir, dès cette première étape, les langues, les contenus et les méthodes d’enseignement que nous voulons faire découvrir au modèle.

Notre ambition, c’est de faire de MEKA une IA experte en enseignement, capable de s’adapter aux besoins de chaque apprenant, d’abord en Afrique de l’Ouest francophone, puis partout dans le monde.

Et d’une version à l’autre, nous voulons réduire l’écart avec les modèles de pointe d’OpenAI, d’Anthropic et de Google quand il s’agit d’enseigner aux enfants d’Afrique de l’Ouest francophone.

### Où en sommes-nous aujourd’hui ?

Sur les six modèles locaux que nous avons évalués, MEKA Primary One arrive en tête. Mais prenons un critère qui nous tient particulièrement à cœur. Sur la transmission de la notion, notre modèle obtient **1,29 sur 2**, contre **1,97 pour GPT-6.2 Sol**. Une fois que l’enfant a trouvé la bonne réponse, est-ce que MEKA prend le temps de lui expliquer pourquoi sa méthode fonctionne et quand il pourra s’en servir à nouveau ? C’est là qu’on veut encore progresser.

[criteres-konibench-primary]

## 4. Notre premier produit, MeKalio (bêta)

Et concrètement, comment votre enfant va-t-il pouvoir utiliser MEKA Primary One ?

Le premier produit que nous avons développé avec ce modèle, c’est **MeKalio**. C’est une application que nous avons conçue pour accompagner les enfants tout au long du primaire en Afrique de l’Ouest francophone. Notre objectif, c’est de les aider à maîtriser, une à une, les notions qu’ils doivent acquérir en mathématiques, en lecture et en pensée critique.

Votre enfant rentre de l’école avec un exercice qu’il n’arrive pas à faire ? Il peut le prendre en photo dans MeKalio. Le rôle de l’application, c’est de l’aider à trouver lui-même la solution, sans lui donner directement la réponse. Et si le premier indice ne l’aide pas, MeKalio essaie de lui expliquer la notion autrement.

Maintenant, comment savoir s’il a vraiment compris ? MeKalio lui propose plusieurs exercices différents qui font appel à la même notion. Avant de passer à la suivante, l’application vérifie qu’il arrive à réutiliser tout seul ce qu’il vient d’apprendre.

Les inscriptions à la bêta sont ouvertes. Si vous êtes parent ou enseignant, nous vous invitons à essayer MeKalio à la maison ou en classe et à partager vos observations avec nous.

Le modèle peut se tromper dans ses explications. Pour la bêta, nous demandons donc à un adulte de rester auprès de l’enfant.

[Rejoindre la bêta de MeKalio](/beta#inscription)
