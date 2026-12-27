'use strict'

// The readers keep their signed SVGs. Match their existing control geometry
// within known UI classes, without treating every SVG in a button as chrome.
module.exports = {
  controls: {
    'M3 9h12a6 6 0 0 1 0 12h-2M9 3 3 9l6 6': 'undo-2',
    'M9 17Q9 15 7 13a7 7 0 1 1 10 0q-2 2-2 4ZM10 21h4': 'lightbulb',
    'M4 9a9 9 0 1 1 0 7M4 3v6h6': 'rotate-ccw',
    'm4 13 5 5L20 6': 'check',
    'M5 5l14 14M19 5 5 19': 'x',
    'M4 10a8 8 0 1 1 0 5M4 4v6h6': 'rotate-ccw',
    'M4 13l5 5L20 6': 'check',
    'M5 15 16 4l4 4L9 19l-6 2Z M13 7l4 4': 'pencil',
    'M12 6Q7 2 2 5v15q5-3 10 0 5-3 10 0V5Q17 2 12 6v14': 'book-open',
    'm4 12 5 5L20 6': 'check',
    'M16 16l5 5M10 7v6m-3-3h6M18 10a8 8 0 1 1-16 0 8 8 0 0 1 16 0': 'zoom-in',
    'M9 5h12M9 12h12M9 19h12M3 5h1M3 12h1M3 19h1': 'list',
    'M5 6v6h6M5 12a8 8 0 1 1 2 6': 'rotate-ccw',
    'm5 12 4 4L19 6': 'check',
    'M4 12h16m-7-7 7 7-7 7': 'arrow-right',
    'M3 8h17l-4-4M21 16H4l4 4': 'arrow-left-right',
    'M5 5l14 14m0-14L5 19': 'x',
    'M20 12H4m7-7-7 7 7 7': 'arrow-left',
    'M10 4H4v6m0-6 4 4a8 8 0 1 1-4 9': 'rotate-cw',
    'M5 12H19M13 6L19 12 13 18': 'arrow-right',
    'M7 4v16l13-8z': 'play',
    'M4 19V5M4 19h16M8 5l10 10m-7 0h7V8': 'trending-down',
    'M4 19V5M4 19h16M8 15 18 5m-7 0h7v7': 'trending-up',
    'M19 12H5M11 6L5 12 11 18': 'arrow-left',
    'M5 12h14M12 5v14': 'plus'
  },
  gameControls: {
    'M-12-12 12 12M-12 12 12-12': 'x',
    'M-14 0-4 11 15-12': 'check',
    'M-12 0H12M0-12V12': 'plus',
    'M-12 0H12': 'minus'
  },
  sourceIndicators: {
    'M8 5h33l9 8v30H8z': 'file-text',
    'M5 10q0-5 6-5h34q6 0 6 6v17q0 6-6 6H27L15 43v-9h-4q-6 0-6-6Z': 'message-square-more'
  },
  positions: {
    'M2 12h5m3 0h4m3-4h5v8h-5zm2 2v4': 'Position à droite',
    'M2 8h5v8H2zM10 12h4m3 0h5M4 10v4': 'Position à gauche',
    'M2 12h5M10 8h5v8h-5zm7 4h5m-10-2v4': 'Position au milieu'
  },
  teachingIndicators: [
    'Je garde', 'Je corrige', 'L’enfant laisse un doute', 'L’enfant parle comme si c’était sûr',
    'La règle ne dit rien ici', 'La place libre'
  ],
  orderNames: ['Adama', 'Awa', 'Fatou', 'Issa', 'Moussa', 'Safi', 'Yao', 'Yaro'],
  diagramArtwork: ['apply', 'verify'],
  objects: [
    'ci-stage', 'ci-upper-object', 'ci-upper-avatar', 'ci-upper-story', 'ci-upper-tiny', 'ci-upper-small',
    'ci-portrait',
    'ci-mini-object', 'ci-mini-pair', 'ci-mini-scene', 'ci-mini-strip', 'ci-mini-result', 'ci-mini-move',
    'ci-mini-sample', 'ci-zoom-pair', 'ci-vessel', 'cp-sign', 'story-art', 'mp-object', 'calc-piece',
    'g-tile', 'items', 'water-cup', 'calc-sachet', 'vignette'
  ]
}
