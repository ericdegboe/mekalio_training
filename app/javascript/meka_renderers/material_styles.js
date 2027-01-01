// Keep the catalogue styles inside the board shadow root.
const paperStyle = `
  :host { display: block; container-type: inline-size; text-align: center; }
  .manuscript { color-scheme: light; background: #fff; padding: 10px; border-radius: 10px;
    font: 16px/1.5 -apple-system, BlinkMacSystemFont, "Segoe UI", Arial, sans-serif;
    letter-spacing: normal; color: var(--ink); overflow-wrap: anywhere; }
  .manuscript [hidden] { display: none !important; }
  .manuscript .board { margin: 8px 0 0; }
  .manuscript .sheet { width: 100%; height: auto; box-shadow: none; }
  .manuscript .guide { font: 550 14px/1.4 system-ui, sans-serif; margin: 0 0 8px; color: var(--ink); }
  .manuscript .board-buttons { margin-top: 8px; }
  .material-toolbar { display: flex; justify-content: center; align-items: center; gap: 6px; margin-bottom: 9px; flex-wrap: wrap; }
  .material-switch { display: inline-flex; gap: 3px; padding: 3px; border-radius: 9px;
    background: var(--bg-surface, #f1f4f6); border: 1px solid var(--border-default, #d2dfe0); }
  .material-switch button { min-height: 34px; padding: 6px 14px; white-space: nowrap; border-radius: 6px; border: 0; background: transparent;
    font: 600 13px/1.3 system-ui, sans-serif; color: var(--text-primary, #16393a); cursor: pointer; }
  .material-switch button[aria-pressed=true] { color: white; background: #11695a; }
  .material-switch button[aria-pressed=false]:hover, .material-toolbar .sheet-zoom:hover { background: #dceee5; color: #133e39; }
  .material-switch button[aria-pressed=true]:hover { background: #0c5347; }
  .material-toolbar button:focus-visible { outline: 3px solid var(--accent-soft, #115e54); outline-offset: 2px; }
  .material-toolbar .sheet-zoom { display: none; min-height: 36px; padding: 5px; border: 0; background: transparent;
    color: var(--text-secondary, #31495e); font: 550 13px/1.3 system-ui, sans-serif; text-decoration: underline;
    text-underline-offset: 3px; cursor: zoom-in; }
  .material-toolbar .sheet-zoom[aria-pressed=true] { cursor: zoom-out; }
  .paper-window { overflow-x: auto; overscroll-behavior-inline: contain; }
  .paper-window:focus-visible { outline: 2px solid var(--sea); outline-offset: 2px; }
  @container (max-width: 560px) {
    .material-toolbar .sheet-zoom:not([hidden]) { display: block; }
    .paper-window.enlarged .sheet { min-width: min(155%, 638px); }
  }
  .box-key { display: flex; flex-wrap: wrap; justify-content: center; gap: 9px 22px;
    font-size: 14px; font-weight: 600; margin-top: 4px; }
  @container (max-width: 340px) {
    .manuscript { padding: 6px; }
    .material-switch button { padding-inline: 9px; }
  }
`

// The admin font variable crosses the shadow boundary, its CSS selectors do not.
export function panelFont(canvas) {
  if (canvas.closest(".pupil-space")) {
    return `
      :host button, :host input, :host label, :host p, :host h2, :host h3 { font-family: Nunito, system-ui, sans-serif; }
      :host .material-switch { background: #f3f3f3; border-color: #dedede; }
      :host .material-switch button[aria-pressed=true], :host .material-switch button[aria-pressed=true]:hover {
        background: #171717; color: #fff;
      }
      :host .material-switch button[aria-pressed=false]:hover, :host .material-toolbar .sheet-zoom:hover { background: #ececec; }
      :host .collection-stage { --ci-green: var(--soft); --ci-gold: var(--soft); background: var(--paper); }
      :host .collection-stage .story-row, :host .collection-stage .bag-row { border-color: var(--line); }
      :host .collection-stage .pupil-reference-card { cursor: default; }
      :host .collection-stage .calc-rim.is-plate { display: none; }
      /* Keep actual baskets, including the empty side of a comparison. */
      :host .pupil-loose-items .calc-vessel:has(.calc-items:not(.is-empty)) .calc-rim { display: none; }
      /* The arrow and the nearest object can be only 40/310 of the plot apart. */
      :host [data-tool=look_around] .g-plot .g-sensor {
        min-width: 0; min-height: 0; width: min(12.8%, 48px); height: min(12.8%, 48px);
      }
      /* Both pots use the same measuring cup, even with different counts. */
      :host .v24 .m-board[data-tool=tap_cups] .m-cup-track {
        display: grid; grid-template-columns: repeat(var(--count), minmax(0, 64px)); justify-content: start;
      }
      :host .v24 .m-board[data-tool=tap_cups][data-revealed=false] .m-cup-track { gap: 4px; }
      @container (max-width: 430px) {
        :host .v24 .m-board .m-cup-row { grid-template-columns: minmax(0, 1fr) 22px minmax(0, 2.5fr); gap: 4px; }
        :host .v24 .m-cup-row .water-pot, :host .v24 .m-cup-row .water-arrow { width: 100%; }
        :host .v24 .m-cup-row .jar-column { min-width: 0; font-size: 13px; }
      }
      @container (max-width: 310px) {
        :host .v24 .m-board .m-cup-row { grid-template-columns: 1fr; justify-items: center; }
        :host .v24 .m-cup-row .jar-column { display: flex; align-items: center; gap: 5px; }
        :host .v24 .m-cup-row .water-pot { width: 70px; }
        :host .v24 .m-cup-row .water-arrow { width: 24px; margin: 6px auto; transform: rotate(90deg); }
        :host .v24 .m-board .m-cup-track { width: 100%; }
        :host .v24 .m-board[data-tool=tap_cups][data-revealed=false] .m-cup-track { display: flex; justify-content: center; }
        :host .v24 .m-board .m-cup-track .m-cup { flex: 0 0 min(64px, calc((100% - 12px) / 4)); }
      }
      @container (max-width: 320px) {
        :host .v24 .m-board .m-week-circle { aspect-ratio: .9; }
        :host .v24 .m-board .m-week-circle .m-day { font-size: clamp(11px, 4.2cqi, 14px); }
        :host .v24 .m-board .m-week-circle .vignette { width: 38px; height: 38px; }
      }
      /* Keep the first ten together, with the loose units alongside or below. */
      :host .v24 .calc-stage .calc-items.calc-packed { flex-wrap: wrap; justify-content: center; }
      :host .v24 .calc-stage[data-kind=mental_more] .calc-pair:has(.calc-packed) {
        grid-template-columns: minmax(0, 1.65fr) auto minmax(0, 1fr);
      }
      :host .v24 .calc-stage[data-kind=mental_more] .calc-packed { --piece: clamp(18px, 6.5cqi, 32px); }
      :host .v24 .calc-stage .calc-packed:has([data-calc-action=strike]) {
        --piece: 44px;
      }
      :host .v24 .calc-packed:has([data-calc-action=strike]) .calc-loose {
        grid-template-columns: repeat(5, var(--piece));
      }
      :host .collection-stage .op-sign, :host .collection-stage .choice-card[aria-pressed=true] .choice-title {
        background: var(--action); color: var(--on-action);
      }
      :host .collection-stage :is(.move-toggle, .restart-move, .move-pieces button) { min-height: 44px; min-width: 44px; }
    `
  }
  return canvas.closest(".admin-space") ? "\n:host * { font-family: var(--font-ui) !important; }" : ""
}

export function pageStyles(css) {
  // A card can be much narrower than its viewport, especially in a split view.
  const catalogue = css.replaceAll(":root", ".manuscript")
    .replaceAll("@media(max-width:", "@container (max-width:")
    .replace(/(\d)vw\b/g, "$1cqw")
  // Keep the original button states in the board without allowing its global
  // hover rule to recolor the controls on a dark host.
  return `@layer catalogue { ${catalogue} }\n${paperStyle}`
}
