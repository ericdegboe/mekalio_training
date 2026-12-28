# Relecture locale du catalogue primaire MEKA V2

Le [suivi des validations](VALIDATION_CATALOGUE.md) détaille les preuves, les
statuts des exercices et les deux simulations en lecture seule. Une remise
à plat est bloquée dès qu’elle ferait perdre des justificatifs ou des décisions.

`bin/rails meka_v2:import` importe les références du CI au CM2. Les filtres
`SUBJECT`, `GRADE` et `LOT` permettent de cibler un sous-ensemble. Les reçus se
rattachent à l’unité et au manifeste de son catalogue. Un filtre de lot
historique en maths retrouve les unités concernées et importe leur édition
courante. Les arbres maîtres fournissent les relations entre niveaux et les
passerelles inter-matières.

`bin/rails meka_v2:replace_primary` est le point d’entrée de remise à plat de
`meka_v2_development`. Il vérifie les manifestes, verrouille les tables du
catalogue dans une transaction et calcule les empreintes des autres tables. Il
vérifie ensuite la couverture, les reçus, les révisions, les verrous, le graphe
et la présence de références PDF pour chaque unité. Il rejoue l’import avant
validation de la transaction. Les nouveaux identifiants remplacent les
anciens liens numériques. Les tables hors catalogue gardent leurs empreintes.

## Rendus et pages physiques

- Le CI utilise ses modules extraits, avec les mêmes fichiers générés. Pour
  les maths du CP2 au CM2, chaque iframe ouvre une route du lecteur
  `index.html` scellé. L’ordre des six exercices est rapproché des identifiants
  du lecteur. Pour la pensée critique, `apercu.html` utilise la référence
  aveugle portée par `review.json` et ses routes de cours et de paliers.
- L’iframe possède une origine isolée et une politique qui bloque les requêtes,
  ressources distantes et formulaires. L’adaptateur applique une présentation
  sans navigation dupliquée et transmet la hauteur du lecteur. Les dessins et
  les gestes viennent du HTML vérifié. Les fiches de référence CP2–CM2 sont
  accessibles en relecture, avec le corrigé dans la section adulte.
- Les SVG de Lecture sont servis après contrôle de leurs octets, à partir de
  l’identifiant de la référence et du lot. Lorsque le lot ne fournit pas
  d’aperçu pour une référence, en particulier au CP2, la fiche utilise les
  conventions de Lecture déjà intégrées à l’admin pour le texte et les tracés.
  Le statut oral est pris dans le contrat scellé de l’unité.
- Les PDF sont autorisés à partir de l’intersection entre l’inventaire, les
  pages des arbres ou des catalogues et une référence active en base. Poppler
  reçoit les seuls octets du PDF local vérifié et rend la page physique en
  mémoire. La réponse d’image est privée et envoyée sans mise en cache.
  Toutes les références restent en `INTERNAL_REVIEW_ONLY`, avec
  `source_reuse: BLOCKED`.

## Vérifications locales

```sh
python3 -B script/extract_meka_renderers.py
bin/rails test
bin/rails test test/system/ci_catalogue_test.rb test/system/primary_catalogue_test.rb
```

Les tests système nécessitent Chrome et le module Node Playwright déjà
installés localement. Ils utilisent la base de test et contrôlent le format
1 280 × 960, en clair et en sombre. Le script primaire peut enregistrer des
captures témoins dans `MEKA_PRIMARY_SCREENSHOTS`. Il masque la page PDF dans
ces captures et vérifie séparément son chargement depuis l’interface.

## Bibliothèque SVG des exercices

`bin/rails runner script/build_svg_library.rb` actualise la bibliothèque pour le
catalogue importé de la base locale. Le script ouvre le rendu de référence
dans Chrome à 1 280 × 960, réutilise les composants de la fiche élève et
vérifie les identifiants affichés par les lecteurs scellés. Il recense les SVG
visibles et les deux modes de présentation accessibles en Maths CI. Un SVG
composite compte comme un dessin. La bibliothèque réunit les liens vers les
exercices qui partagent le même SVG.

Le recensement lit PostgreSQL dans une transaction en lecture seule. Chrome
charge les ressources locales et l’index est publié dans `storage/svg_library/`
après vérification de la couverture. Relancer la commande après un réimport ou
une modification du catalogue. Chrome et le module Node Playwright sont requis.

### Pack 3D satinée

`MekaV2::SatinLibrary.open.resolve_svg(svg_id)` renvoie la présentation d'un
dessin couvert, ou `nil` si l'association ou un PNG manque. Le résultat contient
`layout` (`single`, `pair`, `sequence` ou `components`), les entrées `assets`,
un éventuel `preview` et leur `presentation` (`cutout` en RGBA ou `scene` en
RGB). `sequence` conserve les répétitions. Les `placements` désignent des
composants dans le SVG d'origine, par chemin d'élément ou par attribut
`data-figure`. Une vue composée sans placement utilise les assets avec la
mise en page de l'activité. Elle ne doit pas substituer le premier PNG à la
planche entière.

L'aperçu natif applique les remplacements après comparaison de la signature du
SVG affiché. Le SVG d'origine reste visible jusqu'au décodage des PNG. Les
lecteurs scellés restent autonomes. Le recensement désactive les substitutions
pour conserver les mêmes identifiants de référence.

Depuis `meka_admin/`, `python3 script/audit_satin_library.py --baseline
CHEMIN_DU_RELEVÉ_SHA256.json --require-full` contrôle les associations,
les fichiers physiques et la couverture. Le relevé initial est un objet JSON
associant chaque chemin protégé à son empreinte SHA‑256, avec les chemins
relatifs au dossier parent de `meka_admin`.
