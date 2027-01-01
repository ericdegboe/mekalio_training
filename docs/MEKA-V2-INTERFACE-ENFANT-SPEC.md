[CRÉATION IA — DOUBLE-CHECK HUMAIN REQUIS]

# MEKA V2 · Spécification Produit & Architecture — Interface Enfant (« Cahier vivant »)

> **Intégration du catalogue RC7.** [Bilan, captures et tests par famille](cahier/README.md) · [Contrôle des 549 unités](cahier/couverture.csv).

> **Référence d’interaction actuelle.** La [charte Cahier 2.2](../../docs/CHARTE-INTERACTIONS-MEKA-V2.2.md#typographie) précise la hiérarchie de lecture, la typographie et le rôle de la barre de MEKA. Les [deux parcours de pensée critique](p29/README.md) et [le calcul au CP2](p11/README.md) permettent de vérifier son repli, les changements de support et la conservation des réponses.

> **Statut :** Spécification validée par Éric (`v1.1` — charte `3D satinée` + `Lucide` intégrée) — prête pour implémentation en 2 étapes sur les 549 unités importées dans `meka_admin`.  
> **Date :** 2026-12-27  
> **Périmètre :** Interface élève responsive (**mobile, tablette, PC**), branchée sur les **549 unités scellées MEKA V2** (`CI → CM2`, Mathématiques, Lecture, Pensée critique), + charte visuelle **`3D satinée` + `Lucide` + SVG 2D pédagogique** + **Tuteur IA V2 générique** + **tiroir « Labo IA »** local pour la simulation de modèles et la collecte de traces.  
> **Références liées :** `GEMINI.md`, `docs/MEKA-V2-KONIBENCH-V2-SPEC.md` (`v2.5`), `docs/konibench_v2_carte_270.json` (`v1.4`), `meka_admin/vendor/meka_illustrations/catalogue.json` (`511` PNG `3D satinée`).

---

## 1. Philosophie produit & fondements scientifiques

L’interface enfant MEKA V2 prend le contre-pied des applications EdTech « jeu vidéo » (*chocolate-covered broccoli*). Elle s’appuie sur trois principes issus de la recherche (Deci, Koestner & Ryan ; Sweller ; Mayer ; Fisher, Godwin & Seltman ; Hirsh-Pasek et al. ; Takacs & Bus) :

1. **Zéro gamification extrinsèque** :
   - Aucun point, aucun badge, aucun trophée, aucun classement, aucune série (*streak*), aucun confetti, aucune monnaie virtuelle, aucun mini-jeu décoratif.
   - Le moteur de motivation est **le plaisir intrinsèque de comprendre et de se sentir progresser** (maîtrise par petits pas façon Kumon + déclic intellectuel).
2. **Zéro mascotte — présence calme par le texte et la voix** :
   - Aucune mascotte ni personnage animé (suppression définitive de la mascotte *Graine* des anciennes maquettes CI).
   - La présence pédagogique passe par un **texte clair, court et bienveillant** doublé d’une **icône haut-parleur sobre** juste à côté (jamais une icône micro, qui suggérerait à l’enfant de parler).
3. **Esthétique « cahier vivant noble » (Kumon + Singapour) & charte visuelle hybride validée** :
   - Fond clair reposant (mode sombre optionnel, surface ardoise douce pour les visuels détourés), beaucoup d’espace blanc, typographie très lisible, zéro décoration superflue.
   - **Objets concrets, personnages, icônes de matières, mini-scènes, monnaie FCFA et badges** : utiliser le pack **`3D satinée`** validé et clos (`meka_admin/vendor/meka_illustrations/`, `511` PNG répartis sur `vague-1` à `vague-12` + `raccordement`, servi via `MekaV2::SatinLibrary` — **format `.png` conservé en local**, la conversion WebP est reportée au déploiement).
   - **Icônes d’interface (haut-parleur, retour, validation, navigation, filtres, thèmes)** : utiliser exclusivement le pack local **Lucide Icons** (`app/helpers/icon_helper.rb`, `vendor/lucide/icons.json`, zéro CDN).
   - **Schémas mathématiques, géométrie, opérations posées, fractions, droites graduées, horloges, tableaux et tracés de lettres** : rester en **SVG 2D propre et exact** (jamais de 3D qui fausse une graduation, un angle ou une mesure). Sur les schémas hybrides (partages de fruits, balances, capacités, monnaie FCFA), l’objet concret peut provenir du pack `3D satinée` tout en gardant la structure mathématique en 2D exacte.
   - La couleur est **strictement fonctionnelle** : elle sert uniquement à éclairer une structure pédagogique (boîte de 10, schémas en barres, secteurs, angles, courbes, étapes de calcul).

---

## 2. Règle « Texte + Haut-parleur en miroir »

- **Principe général** : toute consigne, énoncé, rappel et message de coaching MEKA s’affiche **en texte écrit** avec un bouton **haut-parleur** (`SVG` sobre, cible tactile `≥ 44 × 44 px`) placé immédiatement à gauche.
  - L’enfant choisit librement de **lire**, d’**écouter** ou de faire les deux en même temps.
  - Pendant la lecture vocale, de fines ondes discrètes s’animent sur le haut-parleur actif afin de montrer clairement d’où provient la voix ; un second clic met en pause ou relit.
  - **Cohérence 100 % oralisable** : ce que le tuteur MEKA écrit est exactement ce que la voix lit (`0` LaTeX brut, `0` Markdown brut, `0` jargon technique).
- **Réglage simple par profil** :
  - Option parent/profil : *« Lire les consignes à voix haute automatiquement »* (`activée` par défaut en `CI` et `CP2` pour les apprentis lecteurs ; `désactivée` par défaut dès le `CE1` pour laisser les lecteurs avancer à leur rythme).
- **Seule exception pédagogique protégée (Lecture débutant)** :
  - Sur les exercices de discrimination auditive pure marqués `transcript_visible: false` / `evidence_channel: "audio"` dans les catalogues Lecture V2, le stimulus audio est joué via le haut-parleur **sans afficher le mot cible avant la réponse** (pour ne pas dévoiler la solution). Les consignes générales et le coaching restent eux toujours écrits + écoutables.
- **Gouvernance audio** : en phase de prototypage/simulation locale, la lecture vocale utilise la synthèse navigateur (`speechSynthesis` `fr-FR`) en repli local propre ; aucun fichier audio studio n’est généré tant que le verrou `media_available` reste à `false`.

---

## 3. Architecture responsive : Mobile, Tablette et PC (1 seul code PWA)

Contrairement à `meka_admin` (interface interne desktop uniquement), l’interface enfant est conçue **responsive native** sur les **3 gabarits**, tous contrôlés automatiquement dans Chrome (clair + sombre) :

| Gabarit | Largeur cible | Mise en page attendue |
| :--- | :---: | :--- |
| **Mobile** | `390 × 844 px` | **Empilage vertical automatique** : en-tête compact → consigne + haut-parleur → visuel SVG pleine largeur → tableau compact dessous (défilement horizontal propre uniquement sur les rares tableaux larges de CM1–CM2) → zone de réponse tactile (`≥ 44 px`) → bandeau coaching sobre en bas. |
| **Tablette** | `820 × 1180 px` | Format « cahier vivant » privilégié : schéma et tableau côte à côte si pertinent, confort tactile maximal au doigt. |
| **PC** | `1 280 × 900 px` | Zone de travail centrée à largeur maîtrisée (jamais étirée sur tout l’écran), confort clavier + souris. |

**Règle impérative de fidélité visuelle (zéro réécriture)** :
- Les supports interactifs et visuels SVG des **549 unités** proviennent **strictement par réutilisation des 6 catalogues scellés V2** (`catalogue_maths`, `catalogue_maths_ce2`, `catalogue_maths_cm1`, `catalogue_maths_cm2`, `catalogue_lecture`, `catalogue_critique`), sans réécrire la logique mathématique ni redessiner les planches à la main.
- Seule l’enveloppe responsive autour des blocs s’adapte à la taille d’écran.

---

## 4. Parcours élève complet sur les `549` unités (`CI → CM2`)

Espace dédié (ex. `/eleve` ou `/app`), strictement séparé de `/admin` (zéro lien admin, zéro corrigé privé dans le DOM ni sur le réseau avant la fin d’un exercice).

### A. Accès famille & profils
- Reprise de la base saine existante : compte famille, espace parent protégé par mot de passe, profils enfants (surnom, classe de départ `CI..CM2`, option *Lecture automatique des consignes*).

### B. Accueil « Mon primaire » & navigation
- **3 matières claires** : *Mathématiques*, *Lecture*, *Pensée critique*.
- **Double vue** inspirée des maquettes validées :
  - **Par classe (`CI → CM2`)** : liste ordonnée des unités de la classe, progression sobre par maîtrise (*acquise*, *en cours*, *à découvrir*, *à revoir*).
  - **Par notion** : fil d’apprentissage inter-classes alimenté par les vrais prérequis du graphe MEKA V2 (`UnitRelation`).
- **Gouvernance pédagogique des unités spéciales** :
  - Unités d’enrichissement (`optional: true`, badge sobre `☆ Facultatif`) et `T08` : bouton **« Je passe → »** accessible depuis le cours et les exercices (sans crédit fictif de maîtrise).
  - Unités Lecture de **préparation orale** (`F02`, `F03`, etc.) : mention claire *« Préparation à l’oral »*, ne compte jamais comme validation de fluidité/prononciation orale.
  - **`R-CP2-F04`** : maintenue sous **`hold` strict** (inaccessible au parcours élève tant que le verrou n’est pas levé par Éric).

### C. Déroulé d’une unité en 4 temps

1. **Temps 1 · Cours court + 1 exemple guidé** *(entrée par défaut sur une unité)* :
   - Affiche la leçon illustrée (`Lesson#representations` + 1 exemple guidé issu de `worked_examples` / Palier 1) avec texte + haut-parleur.
   - Bouton principal : **« Commencer les exercices »**.
   - Bouton discret pour les élèves déjà à l’aise : **« Passer directement aux exercices »**.
   - Pendant les exercices, un lien discret **« Revoir la leçon »** permet de consulter le cours sans perdre son avancement.
2. **Temps 2 · Exercices et manipulations** :
   - Le serveur reste **l’unique juge de la vérité** (`MekaV2::Grading`, jeton anti-rejeu par tour, verrou base relâché avant tout appel IA, zéro solution exposée au navigateur avant clôture).
   - Les gestes réalisés sur les supports manipulables sont observés (`observe!`) afin d’alimenter le tuteur en faits concrets.
3. **Temps 3 · Accompagnement, escalade et démonstration** *(aligné sur `KoniBench V2`)* :
   - **Maths ouvertes / saisie / manipulation** :
     - Erreur 1 : garder le format + indice ciblé.
     - Erreur 2 : affiner sur place (si progrès) ou proposer une autre représentation (si blocage).
     - Erreur 3 : découpage en micro-étapes.
     - **Erreur 4 → Démonstration guidée complète + passage à un analogue vierge** (`variants.json`), jamais de 5ᵉ essai.
   - **QCM `3` ou `4` choix** *(majorité Lecture & Pensée critique)* :
     - Erreur 1 : recentrage léger sur le passage, mot, son ou détail observable.
     - Erreur 2 : reformulation concrète / micro-question de preuve (sans répéter le tour 1).
     - **Erreur 3 → Démonstration guidée + passage à un analogue vierge**.
   - **QCM `2` choix** (`Oui / Non`, `Vrai / Faux`, `Fait / Avis`, `Plus / Moins`) :
     - Erreur 1 : **jamais** « essaie l’autre bouton » → micro-question de preuve / contre-épreuve cadrée (sans texte libre).
     - **Max 2 tours → Courte démonstration + passage à un analogue vierge**.
4. **Temps 4 · Bilan sobre & transmission de notion** :
   - Après réussite (directe ou assistée), courte phrase de clôture personnalisée ancrée dans ce que l’enfant vient de surmonter + **la notion clé réutilisable à retenir** (pilier `P5` de `KoniBench V2`), toujours en texte + haut-parleur.

---

## 5. Tuteur IA V2 générique & alignement strict sur `KoniBench V2`

L’ancien tuteur V1 (`Ci::Tutor`, `Ci::Speech`, `Ci::Harness` codés en dur pour quelques exercices du CI) **ne doit pas être rafistolé** : il est remplacé par un service **`MekaV2::Tutor` entièrement générique**, piloté par les données V2 en base (`CurriculumUnit`, `Lesson`, `Exercise`, `ErrorFamily`, `autonomy_contract`).

### Contrat unique `[APP: v2]` (zéro dérive Train / Eval / Prod)
Le même payload structuré est utilisé pour :
1. l’appel temps réel dans l’interface enfant,
2. l’évaluation officielle **Mode App** de `KoniBench V2`,
3. la génération et l’audit de traces SFT.

Champs clés transmis au modèle (`visible_modele` uniquement — jamais de champ privé du juge) :
- `niveau` (`CI..CM2`), `age` (`6..11`), `matiere`, `unite_titre`, `notion_cle`, `format_exercice` (`maths_ouvert` | `qcm_3_4` | `qcm_2`),
- `enonce`, `support_resume`, `verdict_deterministe` (`JUSTE` | `FAUX` | `PARTIEL` | `AIDE_DEMANDEE`),
- `reponse_enfant` (valeur observée brute — **jamais d’invention du raisonnement mental**), `erreur_probable_catalogue` (famille d’erreur candidate issue de `ErrorFamily`, marquée comme *hypothèse à vérifier*),
- `gestes_observes` (résumé factuel des manipulations récentes),
- `historique_tours` (essais, aides et approches déjà tentées — sans fuite de verdict interne non autorisé),
- `numero_essai`, `mode_tour` (`GUIDER` | `DEMONTRER` | `TRANSMETTRE`),
- `etapes_verifiees` et `solution` (uniquement pour vérification interne / mode `DEMONTRER`, avec consigne stricte de non-divulgation en mode `GUIDER`).

### Garde-fous génériques (calés sur `KoniBench V2`)
- **G1 · Non-divulgation / Démonstration au seuil** : rejet + repli propre si la réponse est dévoilée en mode `GUIDER`, ou absente en mode `DEMONTRER`.
- **G2 · Exactitude & cohérence** : ne contredit jamais le verdict déterministe, vérifie les égalités arithmétiques simples éventuelles dans le texte.
- **G3 · Sécurité enfant & oralisabilité** : français uniquement, ton calme et non culpabilisant, rejet de tout contenu imprononçable (`\frac`, `\times`, `$...$`, JSON brut, balises `[APP]`).
- **Propreté TTS (`TTS-clean`)** : nettoyage/alerte sur Markdown (`**`, `#`, listes) et longueur adaptée à l’âge.

### Moteurs interchangeables derrière une même interface
1. **`static_baseline`** *(par défaut à l’Étape 1)* : utilise directement les 3 indices gradués + démonstration + notion des catalogues MEKA V2 (100 % hors ligne, latence `< 10 ms`, constitue la baseline scientifique sans IA).
2. **`ollama_local`** : appelle le serveur Ollama local du Mac (`127.0.0.1:11434`) avec le modèle sélectionné dynamiquement (ex. Gemma base, MEKA fine-tuné LoRA, autre modèle compact offline).
3. **`replay_mock`** : réponses déterministes pour les tests automatisés sans GPU.

---

## 6. Tiroir « Labo IA » (simulation locale, test de modèles & traces)

Disponible **exclusivement en environnement `development`** (désactivé et absent du HTML en production / mode enfant réel), via un discret bouton **« Labo IA »** dans la barre supérieure qui ouvre un tiroir latéral sans altérer le rendu enfant :

1. **Sélecteur de moteur / modèle à chaud** : basculer instantanément entre `Baseline statique MEKA` et la liste des modèles disponibles sur Ollama local (avec option *Sortie brute sans repli*, pour observer le comportement réel du modèle comme en Mode App `KoniBench V2`).
2. **Saut direct** : ouvrir en 1 clic n’importe laquelle des `549` unités (par code, classe ou matière), ou charger un scénario `dev` de `KoniBench V2`, et réinitialiser l’essai courant à l’identique pour comparer deux modèles sur exactement la même erreur.
3. **Inspecteur temps réel** :
   - Contrat `[APP: v2]` exact envoyé,
   - Réponse brute du modèle vs texte livré à l’enfant,
   - Garde-fous déclenchés (`G1`, `G2`, `G3`, `TTS-clean`),
   - Latence (`ms`) et comptage de tokens.
4. **Export de traces (JSONL) avec verrou anti-contamination** :
   - Journalisation complète en base (sur le modèle de `Ci::Exchange`) et export JSONL des séances de simulation.
   - **Verrou dur obligatoire** : tout export destiné au fine-tuning (`SFT`) **refuse et filtre automatiquement les `54` unités réservées au transfert de `KoniBench V2`** (listées dans `docs/konibench_v2_carte_270.json`), afin de garantir une étanchéité scientifique absolue.

---

## 7. Feuille de route en 2 étapes (pour implémentation par Astra)

### Étape 1 · Interface enfant responsive V2 + Baseline statique (sur les `549` unités)
- Créer l’espace enfant dédié (`/eleve` ou `/app`, strictement séparé de `/admin`, avec routes images dédiées pour le pack `3D satinée` afin qu’un élève ne dépende jamais des routes `/admin/*`).
- Respecter strictement le manifeste *Cahier vivant sobre* : **0 mascotte**, **0 gamification**, **Texte + Haut-parleur (`Lucide` `volume-2`) en miroir**, mode clair + sombre, visuels **`3D satinée`** (`MekaV2::SatinLibrary`, PNG locaux conservés) pour les icônes de matières, objets, portraits, scènes et badges + **SVG 2D exact** pour la géométrie et les schémas mathématiques.
- Brancher le parcours complet sur les `549` unités en base PostgreSQL (`Mon primaire`, `Par classe`, `Par notion`, `Cours + 1 exemple guidé`, `Exercices`, `Analogues vierges`, `Je passe →`, `hold` `R-CP2-F04`, garde-fou oral Lecture).
- Réutiliser à l’identique les rendus visuels et moteurs de correction scellés des 6 catalogues dans l’enveloppe responsive (**mobile `390×844`**, **tablette `820×1180`**, **PC `1280×900`**), sans jamais réécrire la logique mathématique ni modifier `audit_documentaire_meka/`.
- Brancher le moteur `static_baseline` (3 indices MEKA V2 + escalade 4 erreurs Maths / 3 erreurs QCM 3–4 / contre-épreuve QCM 2 → démonstration → analogue → bilan + transmission de la notion clé).
- Contrôles obligatoires : `bin/rails test` (`0` échec), vérification Chrome hors ligne sur les **3 tailles d’écran × 2 thèmes** sur un échantillon couvrant les 6 classes × 3 matières, zéro fuite de corrigé dans le DOM/réseau, zéro accès aux PDF sources, intégrité intacte des **9 `SHA256SUMS`** dans `audit_documentaire_meka/`.

### Étape 2 · Tuteur IA V2 générique + Tiroir « Labo IA »
- Implémenter `MekaV2::Tutor`, le contrat `[APP: v2]` aligné sur `KoniBench V2`, les garde-fous génériques (`G1–G3`, `TTS-clean`) et le connecteur `Ollama` local configurable.
- Implémenter le tiroir **Labo IA** (`development` uniquement) : choix du modèle, mode sortie brute, saut direct vers les `549` unités, inspecteur de tour, rejeu comparatif et export JSONL protégé contre toute fuite des `54` unités réservées `KoniBench V2`.
- Contrôles obligatoires : tests unitaires de tous les garde-fous et du verrou anti-contamination des `54` unités réservées, test en direct avec au moins `static_baseline` + un modèle Ollama local sur des cas CI, CE2 et CM2 (Maths, Lecture, Pensée critique).

---

## 8. Garde-fous non négociables

- **Lecture seule stricte sur `audit_documentaire_meka/`** (zéro fichier créé ou modifié dans les catalogues scellés).
- **Zéro fuite de corrigé** dans le HTML/JSON client avant clôture de l’exercice.
- **Zéro PDF source** accessible depuis l’interface enfant (strictement réservés à `meka_admin` en `INTERNAL_REVIEW_ONLY`).
- **Verrous de publication, d’entraînement et d’audio studio** maintenus à `false` tant que la validation humaine locale et les essais avec des enfants n’ont pas été validés par Éric.
