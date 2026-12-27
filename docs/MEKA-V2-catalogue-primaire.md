# Relecture locale du catalogue primaire MEKA V2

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
