# Relecture de MEKA V2 · Réunir ou ajouter

**21 décembre 2026 · Brouillon · Arrêt après M-CI-C01**

La [fiche d’unité](http://127.0.0.1:3001/admin/catalogue/units/559) réunit le cours, les six exercices et la comparaison avec les pages sources. La [charte](../../docs/MEKA-V2-standard-clarte-exemples.md) et la [maquette](../../docs/MEKA-V2-maquette-M-CI-C01.html) servent de références. Les liens HTTP de cette page ouvrent le serveur local et demandent une session de relecture.

**Pour la contre-vérification de Gemini**, commencer uniquement par les [24 questions anonymes](../../audit_documentaire_meka/etape_2/catalogue_maths/units/M-CI-C01/blind.json). Figer les réponses avant d’ouvrir les corrigés et de les comparer. Aucun document ni exercice n’a été envoyé à un service externe.

## Parcours visuel d’Éric

| Action | Première fiche | Seconde fiche |
| --- | --- | --- |
| Réunir deux plats | [TAS1 · Afi et les oranges](http://127.0.0.1:3001/admin/catalogue/exercises/1) | [TAS2 · Komi et les bananes](http://127.0.0.1:3001/admin/catalogue/exercises/2) |
| Ajouter dans un panier | [PLUS1 · Ibrahim et les mangues](http://127.0.0.1:3001/admin/catalogue/exercises/3) | [PLUS2 · Dossi et les cahiers](http://127.0.0.1:3001/admin/catalogue/exercises/4) |
| Vérifier le contenu du sac | [TEST1 · Aïcha et les billes](http://127.0.0.1:3001/admin/catalogue/exercises/5) | [TEST2 · Koffi et les cauris](http://127.0.0.1:3001/admin/catalogue/exercises/6) |

1. Commencer par le bloc « Ce que voit l’élève ». Sans ouvrir le cours ni regarder la correction, vérifier si l’on comprend immédiatement ce qui arrive et ce qu’il faut choisir. Pour un enfant, lire la consigne à voix haute et observer sa compréhension du dessin. Le test chronométré des trois secondes reste à faire.
2. Comparer les deux groupes, puis toucher un choix. Sur PLUS1, « Manipuler » permet de déplacer les mangues apportées et de recommencer. Cette simulation ne modifie aucune fiche.
3. Ouvrir PAAME2 aux pages physiques 31 et 43, puis PNAPAS aux pages 40 et 60. Cliquer sur l’image pour l’agrandir. Sur petit écran, les liens « Voir les sources PDF » et « Revenir à l’exercice » conservent la page et le choix.
4. Pour tester une autre situation, ouvrir « Modifier les variables ». Le volet indique les objets et les contraintes du modèle. **Vérifier et enregistrer** modifie réellement le brouillon. Les essais d’édition ont été effectués dans la base de test.

## Contrôles du pilote Maths

| Mesure | Résultat |
| --- | --- |
| Contenu | 6 témoins, 6 modèles `meka.template/1`, 3 paires, 18 variantes |
| Échantillon | 24 situations mathématiques distinctes et 8 objets illustrés |
| Cours | 5 paliers, 2 exemples résolus, 1 illustration de référence, 3 familles d’erreurs, 9 indices |
| Domaine | 180 cas mathématiques, 2 664 configurations structurelles, 49 968 présentations distinctes |
| Notation | 199 872 sondes Ruby dont les 24 sondes fixes, 4 verdicts par présentation |
| Répartition | `gap = 0` sur chaque modèle et chaque série de quatre. Deux réponses de chaque côté dans chaque série |
| Contrôle du dessin | 24 recomptages automatisés à partir de la vue publique, 24 concordances avec le moteur |
| Originalité | 69 867 textes distincts comparés aux 962 suites de six mots des quatre pages physiques. Aucune suite commune détectée |
| Voix | 345 passages JSON, dont 43 scripts de cours. Chaque fiche de référence dispose de trois scripts. Zéro audio |

Les quantités vont de 1 à 9 et leur somme ne dépasse pas 10. Chaque dessin conserve le même objet dans l’histoire et les réponses. Dans les séries TAS et PLUS, le choix erroné contient deux fois un objet de moins et deux fois un objet de plus. Le choix juste change de position à données identiques. La démonstration après quatre erreurs est suivie de l’analogue.

| Modèle | Présentations | Première option juste | Seconde option juste |
| --- | ---: | ---: | ---: |
| TAS1 | 6 480 | 3 240 | 3 240 |
| TAS2 | 5 184 | 2 592 | 2 592 |
| PLUS1 | 10 944 | 5 472 | 5 472 |
| PLUS2 | 13 680 | 6 840 | 6 840 |
| TEST1 | 7 600 | 3 800 | 3 800 |
| TEST2 | 6 080 | 3 040 | 3 040 |

**Lecture et double passe CLI.** Les histoires complètes atteignent 27 mots, 150 caractères et 3 phrases. Pour conserver les formulations validées, les seuils CI de 12 mots, 80 caractères et 2 phrases s’appliquent aux groupes de sens du pilote. Les maxima mesurés par groupe sont de 10 mots, 62 caractères et 2 phrases. Les contrôles de structure et les métadonnées Ruby passent. La première passe CLI directe conserve le refus historique d’alignement externe entre `M-CI-C01` et `CI-M-C01`. La seconde passe valide le même lot avec la correspondance réversible des identifiants. Voir la [validation des exercices](../../audit_documentaire_meka/etape_2/catalogue_maths/units/M-CI-C01/validation.json) et le [rapport du pilote](../../audit_documentaire_meka/etape_2/catalogue_maths/pilot_audit.json).

## Relecture interne des sources

Les 549 unités et les 750 exercices des trois matières ont des références consultables. Les 754 couples distincts de document et page ont tous produit un PNG dont le grand côté mesure 1 200 pixels. Les 95 empreintes PDF concordent. Les documents sont lus depuis `Documents externe/`, avec les quatre seules exceptions autorisées ci-dessous. Les chemins sont relatifs à `audit_documentaire_meka/collecte/`.

| Fichier | SHA-256 autorisé |
| --- | --- |
| `FR/2026-CE2-intervention-problemes.pdf` | `d79a96192e610210114f31fd80cd65c3d04a730af5bf3c6bede895e44e833104` |
| `CA/on_monav_math.pdf` | `e210d428504ce4f8948116950bd21f5a9842da4af023577c2e6aecab26f1396b` |
| `CA/qc_allo_sous.pdf` | `8f031cfa9dd4c07870bcf56466db13ab4515c80e2826ac355ef271ec389679e9` |
| `CA/qc_allo_add.pdf` | `6c3a654f9a3a39f6960cf8d889fb1d310e1a4ce87bad67ae0c26792a95924859` |

- La [route admin](../app/controllers/admin/sources_controller.rb) exige une session habilitée. Chaque page demandée doit être présente dans les références scellées et dans l’arbre ou le cours importé actif. Une session absente ou désactivée reçoit un refus 403. Une page hors liste reçoit un refus 404.
- Le [rendu local](../app/services/meka_v2/source_preview.rb) transmet directement à Poppler les octets dont le SHA-256 vient d’être vérifié. L’aperçu transite en mémoire avec `Cache-Control: private, no-store`. Aucun texte ni image extrait des PDF n’est ajouté à PostgreSQL, au corpus, à Git ou à un cache disque.
- Les constats et adaptations viennent des notes du catalogue et des références pédagogiques disponibles. Pour les quatre pages principales du pilote, les adaptations absentes des notes viennent de la [maquette validée](../config/review_applications.json) et sont identifiées à l’écran. Quand une adaptation manque, notamment en Lecture, l’interface le signale. Les trois autres repères de l’unité sont repliés.

## Lecture CI et vérification visuelle

- **60 fiches distinctes** sont couvertes par les quatre correctifs. Les 18 consignes de D07, D12 et D13 incluent les 16 devinettes et deux consignes de repérage de lettres. Les 21 fiches de typographie comprennent les cadres, soulignements, graisses et séparations. Les 12 fiches D02 et T02 contiennent 63 tracés. Les 12 fiches D04 et D05 présentent les 14 stimuli avec API et articulation. Les fiches 268, 270 et 314 relèvent de deux catégories.
- Seules les 12 fiches sonores 265 à 276 ont nécessité un complément en base pour la Lecture. Une seconde passe n’a produit aucune modification.
- Dans Chrome local, les fiches 3, 256, 265, 283, 337, 428, 433 et 637 ont été vérifiées dans les deux thèmes. La fiche 438 a aussi été vérifiée en largeur mobile. Les sept onglets de classe tiennent sur une ligne à 1 280 px. « Rattachement » reste entier.
- Les six fiches du pilote ont été examinées dans les deux thèmes à 1 280 et 360 px, soit 24 affichages et 48 contrôles des pages PAAME2. À 1 280 px, les colonnes sont côte à côte. À 360 px, les deux groupes illustrés restent côte à côte et le panneau PDF passe sous la fiche sans débordement. Les pages PNAPAS, le zoom, le retour à la fiche et les choix interactifs ont aussi été vérifiés. Les ressources HTTP observées dans la page viennent du serveur local. La connexion réseau du poste est restée inchangée.

## Intégrité et reproduction

| Élément | SHA-256 |
| --- | --- |
| [Manifeste V1 archivé](../../audit_documentaire_meka/etape_2/catalogue_maths/v1_ci.sha256) | `1e1e3d8b19c17894099b38a07d439a6cd7595f18d2c059ce986cfa2ca73aea04` |
| [Manifeste Maths V2](../../audit_documentaire_meka/etape_2/catalogue_maths/SHA256SUMS) | `b36e4db5865358e1ace7ef05773b77c3fc041b1f597a8740af9910aaf8b042dd` |
| [Catalogue HTML](../../audit_documentaire_meka/etape_2/catalogue_maths/index.html) | `1d9177daf1dea69143e56b2e80e9fd64fef98ee53cbc1b4e564c20276006408c` |

Les 487 fichiers de la V1 sont vérifiables à leur emplacement initial ou dans [l’archive de compatibilité](../../audit_documentaire_meka/etape_2/catalogue_maths/compatibility/v1_ci/). Les 297 fichiers des 33 autres unités sont identiques à l’octet. Le contrôle du manifeste couvre 537 fichiers et 180 fichiers amont. Le rejeu exhaustif du domaine est limité à M-CI-C01.

L’import ciblé dans `meka_v2_development` a conservé les identifiants. Après le complément Lecture, la comparaison des empreintes des lignes de onze tables montre des changements sur les six exercices, un cours et trois familles d’erreurs, avec un reçu ajouté. L’ancien reçu 1 reste disponible avec le nouveau reçu 126. Les 125 lots sont cohérents. Un deuxième import n’a changé aucune ligne. Le vérificateur reconnaît cette succession précise des deux manifestes. Les modifications locales d’un brouillon empêchent son écrasement lors de la mise à niveau.

| Commande de vérification | Résultat |
| --- | --- |
| `python3 -B tools/verify.py` dans le catalogue Maths | Rejeu complet du pilote et 9 tests réussis |
| `python3 -B tools/verify.py --manifest-only` | Empreintes conformes |
| `python3 -B script/extract_meka_renderers.py` dans `meka_admin` | 5 modules conformes |
| `node --test test/javascript/*.mjs test/javascript/knowledge_space_test.js` | 9 tests réussis |
| `bin/rails test` dans `meka_admin` | 172 tests, 58 059 assertions, zéro échec, erreur ou omission |
| `LOT=M-CI-C01 REPLAY=1 bin/rails runner script/v2_verify.rb` | Lecture seule, 6 régénérations identiques et 24 verdicts conformes |

**Décision attendue.** Les 750 exercices restent en brouillon. Zéro publication pédagogique, entraînement ou audio. Les bases V1, le moteur Ruby et sa configuration restent intacts. L’essai humain de compréhension, la validation pédagogique et linguistique et la contre-vérification indépendante de Gemini restent ouverts. Aucune autre unité Maths CI n’a été engagée.
