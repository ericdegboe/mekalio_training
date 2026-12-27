// Moteurs SVG paramétriques des 10 outils visuels officiels Mekalio (§ 0.6) — Mathématiques CI (M01–M22)
// 100 % hors-ligne, zéro dépendance, palette accessible (contraste + formes), adapté aux non-lecteurs de 6 ans.
(function (global) {
  const W = 400;
  const H = 220;
  const FONT = "Nunito, system-ui, -apple-system, sans-serif";

  function esc(v) {
    return String(v ?? "")
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;");
  }

  function svgWrap(inner, { width = W, height = H, label = "Outil mathématique Mekalio" } = {}) {
    return `<svg viewBox="0 0 ${width} ${height}" width="100%" preserveAspectRatio="xMidYMid meet" class="scene-svg tool-svg" role="img" aria-label="${esc(label)}">
      <rect x="0.75" y="0.75" width="${width - 1.5}" height="${height - 1.5}" rx="12" fill="#FFFDF7" stroke="#E6DEC8" stroke-width="1.5"/>
      ${inner}
    </svg>`;
  }

  function miniIcon(type, x, y, { scale = 1, color = null, crossed = false, faded = false } = {}) {
    let body = "";
    switch (type) {
      case "batonnet":
        body = `<rect x="-13" y="-3" width="26" height="6" rx="3" transform="rotate(-14)" fill="${color || "#C68B59"}" stroke="#6E4726" stroke-width="1.3"/>`;
        break;
      case "caillou":
        body = `<path d="M-10,2 Q-11,-6 -2,-8 Q8,-8 10,0 Q9,7 0,8 Q-8,8 -10,2 Z" fill="${color || "#8D99AE"}" stroke="#4A5568" stroke-width="1.3"/>`;
        break;
      case "graine":
        body = `<ellipse cx="0" cy="0" rx="8" ry="5.5" transform="rotate(-18)" fill="${color || "#8D5524"}" stroke="#4E2A0E" stroke-width="1.3"/>
                <path d="M-4,-1 Q0,-3 4,1" fill="none" stroke="#E6C39C" stroke-width="1"/>`;
        break;
      case "bouton":
      case "capsule":
        body = `<circle cx="0" cy="0" r="9" fill="${color || "#2E7D6B"}" stroke="#164238" stroke-width="1.4"/>
                <circle cx="-2.6" cy="-1.5" r="1.4" fill="#FFFDF7"/><circle cx="2.6" cy="-1.5" r="1.4" fill="#FFFDF7"/>
                <circle cx="-2.6" cy="2.5" r="1.4" fill="#FFFDF7"/><circle cx="2.6" cy="2.5" r="1.4" fill="#FFFDF7"/>`;
        break;
      case "bille":
        body = `<circle cx="0" cy="0" r="8.5" fill="${color || "#3B82F6"}" stroke="#1D4ED8" stroke-width="1.4"/>
                <ellipse cx="-2.8" cy="-3" rx="3" ry="1.8" transform="rotate(-25)" fill="#DBEAFE" opacity="0.85"/>`;
        break;
      case "mangue":
        body = `<ellipse cx="0" cy="0" rx="10" ry="7.2" transform="rotate(-18)" fill="${color || "#F59E0B"}" stroke="#9A5B00" stroke-width="1.3"/>
                <path d="M6,-6 Q10,-10 12,-6 Q9,-4 6,-6 Z" fill="#2E7D32"/>`;
        break;
      case "orange":
        body = `<circle cx="0" cy="0" r="8.5" fill="${color || "#FB8C00"}" stroke="#A84A00" stroke-width="1.3"/>
                <path d="M0,-8.5 Q4,-13 7,-9.5 Q3,-7 0,-8.5 Z" fill="#2E7D32"/>`;
        break;
      case "banane":
        body = `<path d="M-12,3 Q-3,12 12,-3 Q7,5 -5,5 Q-10,5 -12,3 Z" fill="${color || "#F4C430"}" stroke="#9C7500" stroke-width="1.4"/>`;
        break;
      case "gobelet":
        body = `<polygon points="-7.5,-8.5 7.5,-8.5 5.5,8.5 -5.5,8.5" fill="${color || "#38A3A5"}" stroke="#1F5E60" stroke-width="1.3"/>`;
        break;
      case "cahier":
        body = `<rect x="-8" y="-10" width="16" height="20" rx="2" fill="${color || "#3B82A6"}" stroke="#1F4F69" stroke-width="1.3"/>
                <line x1="-4" y1="-10" x2="-4" y2="10" stroke="#1F4F69" stroke-width="1.2"/>`;
        break;
      case "etoile":
        body = `<polygon points="0,-10 2.9,-3.2 10,-3.2 4.3,1.2 6.4,8.5 0,4.2 -6.4,8.5 -4.3,1.2 -10,-3.2 -2.9,-3.2" fill="${color || "#EAB308"}" stroke="#92400E" stroke-width="1.2"/>`;
        break;
      case "carre":
        body = `<rect x="-8.5" y="-8.5" width="17" height="17" rx="2" fill="${color || "#2563EB"}" stroke="#1E3A8A" stroke-width="1.4"/>`;
        break;
      case "triangle":
        body = `<polygon points="0,-9.5 9.5,8 -9.5,8" fill="${color || "#DC2626"}" stroke="#7F1D1D" stroke-width="1.4"/>`;
        break;
      case "jeton":
      default:
        body = `<circle cx="0" cy="0" r="9.5" fill="${color || "#D95D39"}" stroke="#7A2B14" stroke-width="1.5"/>
                <circle cx="-2.5" cy="-2.5" r="2.5" fill="#FFFDF7" opacity="0.35"/>`;
        break;
    }
    const cross = crossed
      ? `<line x1="-11" y1="-11" x2="11" y2="11" stroke="#B91C1C" stroke-width="2.6" stroke-linecap="round"/>
         <line x1="11" y1="-11" x2="-11" y2="11" stroke="#B91C1C" stroke-width="2.6" stroke-linecap="round"/>`
      : "";
    return `<g transform="translate(${x.toFixed(1)},${y.toFixed(1)}) scale(${scale})" opacity="${faded ? 0.35 : 1}">${body}${cross}</g>`;
  }

  function badgeText(x, y, text, { bg = "#F4EFE2", border = "#D6CCB4", color = "#3D3426", size = 12 } = {}) {
    const padX = 10;
    const estW = Math.max(28, String(text).length * (size * 0.62) + padX * 2);
    return `<g>
      <rect x="${(x - estW / 2).toFixed(1)}" y="${(y - 12).toFixed(1)}" width="${estW.toFixed(1)}" height="24" rx="12" fill="${bg}" stroke="${border}" stroke-width="1.2"/>
      <text x="${x.toFixed(1)}" y="${(y + 4).toFixed(1)}" text-anchor="middle" font-family="${FONT}" font-size="${size}" font-weight="700" fill="${color}">${esc(text)}</text>
    </g>`;
  }

  // ---------------------------------------------------------------------------
  // 1. batonnets_cailloux — Manipulation concrète (compter, réunir, retirer, cacher)
  // ---------------------------------------------------------------------------
  function renderBatonnetsCailloux(state = {}) {
    const obj = state.object || "mangue";
    const total = Math.max(0, Number(state.count ?? state.total ?? 7));
    const crossed = Math.max(0, Number(state.crossed ?? 0));
    const hidden = Math.max(0, Number(state.hidden ?? 0));
    const visible = Math.max(0, total - hidden);
    const secondCount = Math.max(0, Number(state.second_count ?? 0));
    const secondObj = state.second_object || obj;
    const highlightZone = state.highlight_zone || null;
    let g = "";

    // Tapis de manipulation
    g += `<rect x="20" y="34" width="360" height="162" rx="14" fill="#F8F3E6" stroke="#D9CEB4" stroke-width="1.5"/>`;
    if (state.title) g += badgeText(200, 22, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42" });

    if (secondCount > 0 || hidden > 0) {
      // Deux zones côte à côte (réunion ou partie visible + partie cachée sous tissu)
      const leftHighlight = highlightZone === "left" ? `stroke="#D97706" stroke-width="2.6" stroke-dasharray="6 4"` : `stroke="#D4C7A8" stroke-width="1.4"`;
      const rightHighlight = highlightZone === "right" ? `stroke="#D97706" stroke-width="2.6" stroke-dasharray="6 4"` : `stroke="#D4C7A8" stroke-width="1.4"`;
      g += `<rect x="34" y="50" width="156" height="128" rx="12" fill="#FFFDF7" ${leftHighlight}/>`;
      g += `<rect x="210" y="50" width="156" height="128" rx="12" fill="#FFFDF7" ${rightHighlight}/>`;

      const cols = 5;
      for (let i = 0; i < visible; i++) {
        const col = i % cols;
        const row = Math.floor(i / cols);
        const ix = 54 + col * 29;
        const iy = 86 + row * 34;
        g += miniIcon(obj, ix, iy, { scale: 0.95, crossed: i >= visible - crossed });
      }
      if (hidden > 0) {
        // Tissu / bol qui cache une partie
        g += `<path d="M232,146 Q236,72 288,72 Q340,72 344,146 Z" fill="#6366F1" stroke="#3730A3" stroke-width="2"/>
              <path d="M236,136 Q288,128 340,136" fill="none" stroke="#A5B4FC" stroke-width="2" stroke-dasharray="5 4"/>
              <text x="288" y="118" text-anchor="middle" font-family="${FONT}" font-size="28" font-weight="800" fill="#FFFFFF">?</text>`;
        if (state.show_total_badge !== false) {
          g += badgeText(200, 186, `En tout : ${total}`, { bg: "#FEF3C7", border: "#F59E0B", color: "#92400E" });
        }
      } else {
        for (let i = 0; i < secondCount; i++) {
          const col = i % cols;
          const row = Math.floor(i / cols);
          const ix = 230 + col * 29;
          const iy = 86 + row * 34;
          g += miniIcon(secondObj, ix, iy, { scale: 0.95, color: state.second_color || "#2563EB" });
        }
      }
    } else {
      const cols = Math.min(total, 5) || 1;
      const rows = Math.ceil(total / 5) || 1;
      const stepX = 54;
      const startX = 200 - ((cols - 1) * stepX) / 2;
      const startY = rows === 1 ? 115 : 88;
      for (let i = 0; i < total; i++) {
        const col = i % 5;
        const row = Math.floor(i / 5);
        const isCrossed = i >= total - crossed;
        g += miniIcon(obj, startX + col * stepX, startY + row * 46, { scale: 1.15, crossed: isCrossed });
      }
    }
    return svgWrap(g, { label: state.title || `Manipulation concrète (${total} ${obj})` });
  }

  // ---------------------------------------------------------------------------
  // 2. collections_bulles — Tri, intrus, correspondance 1-pour-1 (M02, M03)
  // ---------------------------------------------------------------------------
  function renderCollectionsBulles(state = {}) {
    const mode = state.mode || "pairs"; // "pairs" | "sort" | "intrus"
    let g = "";
    if (state.title) g += badgeText(200, 18, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42" });

    if (mode === "pairs") {
      const top = state.top || { object: "mangue", count: 5, stretched: false };
      const bottom = state.bottom || { object: "gobelet", count: 5, stretched: true };
      const links = Number(state.links ?? 0);
      const topCoords = [];
      const botCoords = [];

      const topSpan = top.stretched ? 310 : 170;
      const botSpan = bottom.stretched ? 310 : 170;
      const topStart = 200 - topSpan / 2;
      const botStart = 200 - botSpan / 2;

      g += `<rect x="24" y="42" width="352" height="62" rx="30" fill="#F4F8FB" stroke="#93C5FD" stroke-width="1.6"/>`;
      g += `<rect x="24" y="132" width="352" height="62" rx="30" fill="#FDF8F0" stroke="#FCD34D" stroke-width="1.6"/>`;

      for (let i = 0; i < top.count; i++) {
        const x = top.count === 1 ? 200 : topStart + (i * topSpan) / (top.count - 1);
        topCoords.push([x, 73]);
      }
      for (let i = 0; i < bottom.count; i++) {
        const x = bottom.count === 1 ? 200 : botStart + (i * botSpan) / (bottom.count - 1);
        botCoords.push([x, 163]);
      }
      // Liens 1-pour-1
      const nLinks = Math.min(links, topCoords.length, botCoords.length);
      for (let i = 0; i < nLinks; i++) {
        g += `<line x1="${topCoords[i][0].toFixed(1)}" y1="84" x2="${botCoords[i][0].toFixed(1)}" y2="152" stroke="#16A34A" stroke-width="2.2" stroke-dasharray="5 3"/>`;
      }
      topCoords.forEach(([x, y]) => { g += miniIcon(top.object, x, y, { scale: 1.05, color: top.color }); });
      botCoords.forEach(([x, y]) => { g += miniIcon(bottom.object, x, y, { scale: 1.05, color: bottom.color }); });
    } else if (mode === "intrus") {
      const items = state.items || [
        { type: "mangue" }, { type: "orange" }, { type: "cahier" }, { type: "banane" },
      ];
      g += `<ellipse cx="200" cy="118" rx="164" ry="72" fill="#F8F5EE" stroke="#94A3B8" stroke-width="2" stroke-dasharray="7 4"/>`;
      const step = 260 / Math.max(1, items.length - 1);
      items.forEach((it, idx) => {
        const x = items.length === 1 ? 200 : 70 + idx * step;
        const ring = it.highlight ? `<circle cx="${x}" cy="118" r="24" fill="none" stroke="#DC2626" stroke-width="2.4" stroke-dasharray="4 3"/>` : "";
        g += ring + miniIcon(it.type, x, 118, { scale: 1.35, color: it.color });
      });
    } else {
      // Tri en 2 bulles + réserve en bas
      const left = state.left || { label: "Famille 1", items: [{ type: "carre", color: "#2563EB" }, { type: "carre", color: "#2563EB" }] };
      const right = state.right || { label: "Famille 2", items: [{ type: "triangle", color: "#DC2626" }] };
      const reserve = state.reserve || [{ type: "carre", color: "#2563EB" }, { type: "triangle", color: "#DC2626" }];
      g += `<ellipse cx="110" cy="96" rx="82" ry="54" fill="#EFF6FF" stroke="#3B82F6" stroke-width="2"/>`;
      g += `<ellipse cx="290" cy="96" rx="82" ry="54" fill="#FEF2F2" stroke="#EF4444" stroke-width="2"/>`;
      (left.items || []).forEach((it, i) => { g += miniIcon(it.type, 78 + i * 32, 96, { scale: 1.0, color: it.color }); });
      (right.items || []).forEach((it, i) => { g += miniIcon(it.type, 260 + i * 32, 96, { scale: 1.0, color: it.color }); });
      g += `<rect x="64" y="164" width="272" height="40" rx="10" fill="#F4EFE2" stroke="#D6CCB4" stroke-width="1.3"/>`;
      reserve.forEach((it, i) => { g += miniIcon(it.type, 108 + i * 48, 184, { scale: 0.95, color: it.color }); });
    }
    return svgWrap(g, { label: state.title || "Bulles de collections" });
  }

  // ---------------------------------------------------------------------------
  // 3. feuille_a_points — Subitisation & constellations 1..10 (M04, M05)
  // ---------------------------------------------------------------------------
  function constellationCoords(n) {
    const presets = {
      0: [],
      1: [[0, 0]],
      2: [[-22, -16], [22, 16]],
      3: [[-24, -18], [0, 0], [24, 18]],
      4: [[-22, -18], [22, -18], [-22, 18], [22, 18]],
      5: [[-24, -20], [24, -20], [0, 0], [-24, 20], [24, 20]],
      6: [[-26, -20], [0, -20], [26, -20], [-26, 20], [0, 20], [26, 20]],
      7: [[-28, -22], [0, -22], [28, -22], [-28, 2], [0, 2], [28, 2], [0, 26]],
      8: [[-30, -18], [-10, -18], [10, -18], [30, -18], [-30, 18], [-10, 18], [10, 18], [30, 18]],
      9: [[-28, -24], [0, -24], [28, -24], [-28, 0], [0, 0], [28, 0], [-28, 24], [0, 24], [28, 24]],
      10: [[-36, -18], [-18, -18], [0, -18], [18, -18], [36, -18], [-36, 18], [-18, 18], [0, 18], [18, 18], [36, 18]],
    };
    return presets[Math.max(0, Math.min(10, n))] || [];
  }

  function renderFeuilleAPoints(state = {}) {
    const cards = Array.isArray(state.cards) ? state.cards : [{ count: Number(state.count ?? 7), split_5: Boolean(state.split_5 ?? true) }];
    let g = "";
    if (state.title) g += badgeText(200, 20, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42" });
    const cw = cards.length === 1 ? 180 : 148;
    const ch = 128;
    const gap = 26;
    const startX = 200 - (cards.length * cw + (cards.length - 1) * gap) / 2;

    cards.forEach((card, idx) => {
      const cx = startX + idx * (cw + gap) + cw / 2;
      const cy = 116;
      const n = Number(card.count ?? 0);
      g += `<rect x="${(cx - cw / 2).toFixed(1)}" y="${(cy - ch / 2).toFixed(1)}" width="${cw}" height="${ch}" rx="14" fill="#FFFFFF" stroke="#475569" stroke-width="2"/>`;
      if (card.split_5 && n > 5) {
        // Structure visuelle 5 + (n - 5) en 2 couleurs
        const left5 = constellationCoords(5);
        const rightR = constellationCoords(n - 5);
        left5.forEach(([dx, dy]) => {
          g += `<circle cx="${(cx - 34 + dx * 0.78).toFixed(1)}" cy="${(cy + dy * 0.85).toFixed(1)}" r="8.5" fill="#1D4ED8"/>`;
        });
        g += `<line x1="${cx.toFixed(1)}" y1="${(cy - 44).toFixed(1)}" x2="${cx.toFixed(1)}" y2="${(cy + 44).toFixed(1)}" stroke="#CBD5E1" stroke-width="1.5" stroke-dasharray="4 3"/>`;
        rightR.forEach(([dx, dy]) => {
          g += `<circle cx="${(cx + 36 + dx * 0.78).toFixed(1)}" cy="${(cy + dy * 0.85).toFixed(1)}" r="8.5" fill="#D97706"/>`;
        });
      } else {
        constellationCoords(n).forEach(([dx, dy]) => {
          g += `<circle cx="${(cx + dx).toFixed(1)}" cy="${(cy + dy).toFixed(1)}" r="9.5" fill="#1E293B"/>`;
        });
      }
      if (card.show_number) {
        g += badgeText(cx, cy + ch / 2 + 16, String(n), { bg: "#EFF6FF", border: "#93C5FD", color: "#1E40AF" });
      }
    });
    return svgWrap(g, { label: state.title || "Feuille à points" });
  }

  // ---------------------------------------------------------------------------
  // 4. boite_de_5 & boite_de_10 (simple ou double boîte 20 cases — M04..M16)
  // ---------------------------------------------------------------------------
  function drawTenFrame(ox, oy, cellW, cellH, { rows = 2, cols = 5, tokensA = 0, tokensB = 0, crossed = 0, colorA = "#D95D39", colorB = "#2563EB", highlightEmpty = false, highlightRow5 = false } = {}) {
    let g = "";
    const totalCells = rows * cols;
    if (highlightRow5 && rows === 2) {
      g += `<rect x="${ox - 4}" y="${oy - 4}" width="${cols * cellW + 8}" height="${cellH + 8}" rx="8" fill="#FEF3C7" stroke="#F59E0B" stroke-width="2"/>`;
    }
    for (let r = 0; r < rows; r++) {
      for (let c = 0; c < cols; c++) {
        const idx = r * cols + c;
        const x = ox + c * cellW;
        const y = oy + r * cellH;
        const filled = idx < tokensA + tokensB;
        const emptyFill = !filled && highlightEmpty ? "#ECFDF5" : "#FFFFFF";
        const emptyStroke = !filled && highlightEmpty ? "#10B981" : "#334155";
        g += `<rect x="${x}" y="${y}" width="${cellW}" height="${cellH}" fill="${emptyFill}" stroke="${emptyStroke}" stroke-width="${!filled && highlightEmpty ? 2.4 : 1.8}"/>`;
        if (filled) {
          const isA = idx < tokensA;
          const isCrossed = idx >= tokensA + tokensB - crossed;
          const cx = x + cellW / 2;
          const cy = y + cellH / 2;
          const rad = Math.min(cellW, cellH) * 0.34;
          g += `<circle cx="${cx}" cy="${cy}" r="${rad.toFixed(1)}" fill="${isA ? colorA : colorB}" stroke="#1E293B" stroke-width="1.3"/>`;
          if (!isA) {
            // Repère daltonisme : anneau interne clair sur les jetons B
            g += `<circle cx="${cx}" cy="${cy}" r="${(rad * 0.45).toFixed(1)}" fill="none" stroke="#FFFFFF" stroke-width="2"/>`;
          }
          if (isCrossed) {
            g += `<line x1="${cx - rad}" y1="${cy - rad}" x2="${cx + rad}" y2="${cy + rad}" stroke="#991B1B" stroke-width="2.6" stroke-linecap="round"/>
                  <line x1="${cx + rad}" y1="${cy - rad}" x2="${cx - rad}" y2="${cy + rad}" stroke="#991B1B" stroke-width="2.6" stroke-linecap="round"/>`;
          }
        }
      }
    }
    if (totalCells === 10) {
      g += `<rect x="${ox}" y="${oy}" width="${cols * cellW}" height="${rows * cellH}" fill="none" stroke="#0F172A" stroke-width="2.4"/>`;
    }
    return g;
  }

  function renderBoiteDe5(state = {}) {
    let g = "";
    if (state.title) g += badgeText(200, 24, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42" });
    g += drawTenFrame(50, 78, 60, 60, {
      rows: 1,
      cols: 5,
      tokensA: Number(state.tokens_a ?? state.count ?? 3),
      tokensB: Number(state.tokens_b ?? 0),
      crossed: Number(state.crossed ?? 0),
      highlightEmpty: Boolean(state.highlight_empty),
    });
    return svgWrap(g, { label: state.title || "Boîte à 5" });
  }

  function renderBoiteDe10(state = {}) {
    let g = "";
    if (state.title) g += badgeText(200, 20, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42" });
    const isDouble = Boolean(state.double || state.second_box || Number(state.tokens_a ?? 0) + Number(state.tokens_b ?? 0) > 10);
    if (isDouble) {
      const b1 = state.first_box || { tokens_a: Math.min(10, Number(state.tokens_a ?? 8)), tokens_b: Number(state.first_b ?? 0), crossed: Number(state.first_crossed ?? 0) };
      const b2 = state.second_box || { tokens_a: Number(state.second_a ?? 0), tokens_b: Number(state.second_b ?? state.tokens_b ?? 5), crossed: Number(state.crossed ?? 0) };
      g += drawTenFrame(24, 68, 33, 38, {
        tokensA: Number(b1.tokens_a ?? 0),
        tokensB: Number(b1.tokens_b ?? 0),
        crossed: Number(b1.crossed ?? 0),
        highlightEmpty: Boolean(state.highlight_empty),
        highlightRow5: Boolean(state.highlight_5),
      });
      g += drawTenFrame(211, 68, 33, 38, {
        tokensA: Number(b2.tokens_a ?? 0),
        tokensB: Number(b2.tokens_b ?? 0),
        crossed: Number(b2.crossed ?? 0),
        highlightEmpty: false,
      });
      if (state.show_transfer_arrow) {
        g += `<path d="M225,62 Q188,36 168,62" fill="none" stroke="#16A34A" stroke-width="2.4" stroke-dasharray="5 3"/>
              <polygon points="164,65 174,62 168,54" fill="#16A34A"/>`;
      }
      if (state.caption) g += badgeText(200, 184, state.caption, { bg: "#FEF3C7", border: "#F59E0B", color: "#92400E" });
    } else {
      g += drawTenFrame(60, 56, 56, 56, {
        tokensA: Number(state.tokens_a ?? state.count ?? 7),
        tokensB: Number(state.tokens_b ?? 0),
        crossed: Number(state.crossed ?? 0),
        highlightEmpty: Boolean(state.highlight_empty),
        highlightRow5: Boolean(state.highlight_5),
      });
      if (state.caption) g += badgeText(200, 192, state.caption, { bg: "#EFF6FF", border: "#93C5FD", color: "#1E3A8A" });
    }
    return svgWrap(g, { label: state.title || (isDouble ? "Double boîte à 10" : "Boîte à 10") });
  }

  // ---------------------------------------------------------------------------
  // 5. liaison_numerique — Number Bond dans les 4 orientations (M07, M08, M09..M16)
  // ---------------------------------------------------------------------------
  function renderLiaisonNumerique(state = {}) {
    const orient = state.orientation || "top"; // "top" | "bottom" | "left" | "right"
    const whole = state.whole ?? 10;
    const left = state.part_a ?? 7;
    const right = state.part_b ?? "?";
    const showDots = Boolean(state.show_dots);
    const hlWhole = state.highlight === "whole";
    const hlParts = state.highlight === "parts";

    const coords = {
      top: { w: [200, 62], a: [118, 158], b: [282, 158] },
      bottom: { w: [200, 162], a: [118, 66], b: [282, 66] },
      left: { w: [96, 114], a: [286, 62], b: [286, 166] },
      right: { w: [304, 114], a: [114, 62], b: [114, 166] },
    }[orient] || { w: [200, 62], a: [118, 158], b: [282, 158] };

    let g = "";
    if (state.title) g += badgeText(200, 18, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42" });

    // Branches
    g += `<line x1="${coords.w[0]}" y1="${coords.w[1]}" x2="${coords.a[0]}" y2="${coords.a[1]}" stroke="#475569" stroke-width="3.2"/>`;
    g += `<line x1="${coords.w[0]}" y1="${coords.w[1]}" x2="${coords.b[0]}" y2="${coords.b[1]}" stroke="#475569" stroke-width="3.2"/>`;

    function drawNode([cx, cy], val, isWhole, highlighted) {
      const r = isWhole ? 34 : 29;
      const fill = val === "?" ? "#FEF3C7" : isWhole ? "#EEF2FF" : "#FFFFFF";
      const stroke = highlighted ? "#D97706" : val === "?" ? "#F59E0B" : isWhole ? "#4338CA" : "#334155";
      const sw = highlighted ? 3.5 : isWhole ? 2.8 : 2.2;
      let node = `<circle cx="${cx}" cy="${cy}" r="${r}" fill="${fill}" stroke="${stroke}" stroke-width="${sw}"/>`;
      if (showDots && typeof val === "number" && val >= 0 && val <= 10) {
        const pts = constellationCoords(val);
        pts.forEach(([dx, dy]) => {
          node += `<circle cx="${(cx + dx * 0.45).toFixed(1)}" cy="${(cy + dy * 0.45).toFixed(1)}" r="3.4" fill="#1E293B"/>`;
        });
      } else {
        node += `<text x="${cx}" y="${cy + 9}" text-anchor="middle" font-family="${FONT}" font-size="${isWhole ? 26 : 24}" font-weight="800" fill="${val === "?" ? "#B45309" : "#0F172A"}">${esc(val)}</text>`;
      }
      if (state.show_pictos) {
        const tag = isWhole ? "Tout" : "Partie";
        node += `<text x="${cx}" y="${cy + r + 13}" text-anchor="middle" font-family="${FONT}" font-size="10.5" font-weight="700" fill="#64748B">${tag}</text>`;
      }
      return node;
    }

    g += drawNode(coords.w, whole, true, hlWhole);
    g += drawNode(coords.a, left, false, hlParts);
    g += drawNode(coords.b, right, false, hlParts);
    return svgWrap(g, { label: state.title || `Liaison numérique (${whole} : ${left} et ${right})` });
  }

  // ---------------------------------------------------------------------------
  // 6. droite_numerique / bande_numerique (M02 rythmes, M05..M18 sauts & repères)
  // ---------------------------------------------------------------------------
  function renderDroiteNumerique(state = {}) {
    let g = "";
    if (state.title) g += badgeText(200, 20, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42" });

    if (state.mode === "rhythm") {
      const cells = state.cells || ["mangue", "banane", "mangue", "banane", "mangue", "?"];
      const cw = 50;
      const startX = 200 - (cells.length * cw) / 2;
      g += `<path d="M${startX - 18},112 L${startX - 4},112" stroke="#16A34A" stroke-width="2.6"/><polygon points="${startX - 2},112 ${startX - 10},106 ${startX - 10},118" fill="#16A34A"/>`;
      cells.forEach((c, i) => {
        const x = startX + i * cw;
        const isQ = c === "?";
        g += `<rect x="${x}" y="84" width="${cw}" height="56" rx="6" fill="${isQ ? "#FEF3C7" : "#FFFFFF"}" stroke="${isQ ? "#F59E0B" : "#475569"}" stroke-width="${isQ ? 2.4 : 1.6}"/>`;
        if (isQ) {
          g += `<text x="${x + cw / 2}" y="121" text-anchor="middle" font-family="${FONT}" font-size="24" font-weight="800" fill="#B45309">?</text>`;
        } else {
          g += miniIcon(c, x + cw / 2, 112, { scale: 1.05 });
        }
      });
      return svgWrap(g, { label: state.title || "Bande de rythme" });
    }

    const min = Number(state.min ?? 0);
    const max = Number(state.max ?? 10);
    const step = Math.max(1, Number(state.step ?? 1));
    const hidden = new Set(state.hidden || []);
    const ticks = [];
    for (let v = min; v <= max; v += step) ticks.push(v);

    const x0 = 30;
    const x1 = 370;
    const yAxis = 132;
    const mapX = (v) => x0 + ((v - min) / Math.max(1, max - min)) * (x1 - x0);

    g += `<line x1="${x0 - 8}" y1="${yAxis}" x2="${x1 + 10}" y2="${yAxis}" stroke="#1E293B" stroke-width="2.6"/>`;
    g += `<polygon points="${x1 + 14},${yAxis} ${x1 + 5},${yAxis - 5} ${x1 + 5},${yAxis + 5}" fill="#1E293B"/>`;

    ticks.forEach((v) => {
      const tx = mapX(v);
      const isTen = v % 10 === 0;
      const isFive = v % 5 === 0 && !isTen;
      const tickH = isTen ? 12 : isFive ? 9 : 6;
      const color = isTen ? "#DC2626" : isFive ? "#2563EB" : "#334155";
      g += `<line x1="${tx.toFixed(1)}" y1="${yAxis - tickH}" x2="${tx.toFixed(1)}" y2="${yAxis + tickH}" stroke="${color}" stroke-width="${isTen ? 2.6 : 1.6}"/>`;
      if (hidden.has(v)) {
        g += `<rect x="${(tx - 11).toFixed(1)}" y="${yAxis + 14}" width="22" height="22" rx="5" fill="#FEF3C7" stroke="#F59E0B" stroke-width="1.6"/>
              <text x="${tx.toFixed(1)}" y="${yAxis + 29}" text-anchor="middle" font-family="${FONT}" font-size="13" font-weight="800" fill="#B45309">?</text>`;
      } else {
        const dense = ticks.length > 14;
        g += `<text x="${tx.toFixed(1)}" y="${yAxis + 29}" text-anchor="middle" font-family="${FONT}" font-size="${dense ? 10.5 : 13}" font-weight="${isTen ? 800 : 600}" fill="${color}">${v}</text>`;
      }
    });

    // Sauts (bonds +2, +3, -3, arrêt sur 10)
    (state.jumps || []).forEach((jp) => {
      const sx = mapX(jp.from);
      const ex = mapX(jp.to);
      const mx = (sx + ex) / 2;
      const arcH = Math.min(54, Math.max(24, Math.abs(ex - sx) * 0.45));
      const c = jp.color || (jp.to >= jp.from ? "#16A34A" : "#D97706");
      g += `<path d="M${sx.toFixed(1)},${yAxis - 10} Q${mx.toFixed(1)},${(yAxis - 10 - arcH).toFixed(1)} ${ex.toFixed(1)},${yAxis - 10}" fill="none" stroke="${c}" stroke-width="2.4"/>`;
      const dir = ex >= sx ? 1 : -1;
      g += `<polygon points="${ex.toFixed(1)},${yAxis - 10} ${(ex - 6 * dir).toFixed(1)},${yAxis - 16} ${(ex - 2 * dir).toFixed(1)},${yAxis - 18}" fill="${c}"/>`;
      if (jp.label) {
        g += badgeText(mx, yAxis - 14 - arcH * 0.7, jp.label, { bg: "#FFFFFF", border: c, color: c, size: 11 });
      }
    });

    if (state.marker !== undefined && state.marker !== null) {
      const mx = mapX(Number(state.marker));
      g += `<circle cx="${mx.toFixed(1)}" cy="${yAxis}" r="6" fill="#4F46E5" stroke="#FFFFFF" stroke-width="2"/>`;
    }
    return svgWrap(g, { label: state.title || `Droite numérique ${min}–${max}` });
  }

  // ---------------------------------------------------------------------------
  // 7. grille_de_nombres — Convention officielle 0–99 (10×10) + case 100 (101 cases)
  // ---------------------------------------------------------------------------
  function renderGrilleDeNombres(state = {}) {
    const startRow = Math.max(0, Math.min(9, Number(state.start_row ?? 0)));
    const endRow = Math.max(startRow, Math.min(9, Number(state.end_row ?? 9)));
    const show100 = state.show_100 !== false && endRow === 9;
    const hidden = new Set(state.hidden || []);
    const hlRow = state.highlight_row;
    const hlCol = state.highlight_col;
    const selected = state.selected;

    const numRows = endRow - startRow + 1 + (show100 ? 1 : 0);
    const cellW = 32;
    const cellH = Math.min(28, Math.floor(172 / numRows));
    const ox = 200 - (10 * cellW) / 2;
    const oy = state.title ? 34 : 18;
    let g = "";
    if (state.title) g += badgeText(200, 17, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42", size: 11 });

    for (let r = startRow; r <= endRow; r++) {
      for (let c = 0; c < 10; c++) {
        const val = r * 10 + c;
        const x = ox + c * cellW;
        const y = oy + (r - startRow) * cellH;
        const isSel = selected === val;
        const isH = hidden.has(val);
        const fill = isSel ? "#4F46E5" : isH ? "#FEF3C7" : r === hlRow ? "#DBEAFE" : c === hlCol ? "#DCFCE7" : "#FFFFFF";
        const textCol = isSel ? "#FFFFFF" : isH ? "#B45309" : "#1E293B";
        g += `<rect x="${x}" y="${y}" width="${cellW}" height="${cellH}" fill="${fill}" stroke="#CBD5E1" stroke-width="1"/>`;
        g += `<text x="${x + cellW / 2}" y="${(y + cellH * 0.68).toFixed(1)}" text-anchor="middle" font-family="${FONT}" font-size="${cellH < 18 ? 9.5 : 11.5}" font-weight="${isSel || isH ? 800 : 600}" fill="${textCol}">${isH ? "?" : val}</text>`;
      }
    }
    if (show100) {
      const y100 = oy + (endRow - startRow + 1) * cellH;
      const isH100 = hidden.has(100);
      const isSel100 = selected === 100;
      g += `<rect x="${ox}" y="${y100}" width="${cellW}" height="${cellH}" fill="${isSel100 ? "#4F46E5" : isH100 ? "#FEF3C7" : "#FEE2E2"}" stroke="#DC2626" stroke-width="1.5"/>`;
      g += `<text x="${ox + cellW / 2}" y="${(y100 + cellH * 0.68).toFixed(1)}" text-anchor="middle" font-family="${FONT}" font-size="${cellH < 18 ? 9.5 : 11}" font-weight="800" fill="${isSel100 ? "#FFFFFF" : "#991B1B"}">${isH100 ? "?" : "100"}</text>`;
    }
    return svgWrap(g, { label: state.title || "Grille de nombres 0–99 et 100" });
  }

  // ---------------------------------------------------------------------------
  // 8. fagots_dizaines & tableau_d_u (M13, M14, M17, M18, M19)
  // ---------------------------------------------------------------------------
  function drawFagot(x, y, { scale = 1 } = {}) {
    let f = `<g transform="translate(${x},${y}) scale(${scale})">`;
    for (let i = -3; i <= 3; i++) {
      f += `<rect x="${i * 3.2 - 1.5}" y="-28" width="3" height="56" rx="1.2" fill="#C68B59" stroke="#6E4726" stroke-width="0.8"/>`;
    }
    f += `<rect x="-13" y="-4" width="26" height="8" rx="3" fill="#DC2626" stroke="#7F1D1D" stroke-width="1.1"/>`;
    f += `<text x="0" y="39" text-anchor="middle" font-family="${FONT}" font-size="10.5" font-weight="800" fill="#991B1B">10</text>`;
    f += `</g>`;
    return f;
  }

  function renderFagotsDizaines(state = {}) {
    const tens = Math.max(0, Math.min(9, Number(state.tens ?? 1)));
    const ones = Math.max(0, Math.min(9, Number(state.ones ?? 4)));
    let g = "";
    if (state.title) g += badgeText(200, 20, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42" });

    // Zone fagots (dizaines) à gauche, tiges libres (unités) à droite
    g += `<rect x="20" y="40" width="212" height="156" rx="12" fill="#FEF9EE" stroke="#F59E0B" stroke-width="1.6"/>`;
    g += `<text x="126" y="58" text-anchor="middle" font-family="${FONT}" font-size="12" font-weight="800" fill="#92400E">Fagots de 10 (d)</text>`;
    g += `<rect x="244" y="40" width="136" height="156" rx="12" fill="#F0FDFA" stroke="#14B8A6" stroke-width="1.6"/>`;
    g += `<text x="312" y="58" text-anchor="middle" font-family="${FONT}" font-size="12" font-weight="800" fill="#115E59">Tiges libres (u)</text>`;

    const perRow = Math.min(5, tens) || 1;
    for (let i = 0; i < tens; i++) {
      const col = i % 5;
      const row = Math.floor(i / 5);
      const scale = tens > 5 ? 0.66 : 0.92;
      const stepX = tens > 5 ? 36 : 40;
      const startX = 126 - ((Math.min(5, tens - row * 5) - 1) * stepX) / 2;
      const fy = tens > 5 ? 92 + row * 62 : 122;
      g += drawFagot(startX + col * stepX, fy, { scale });
    }
    for (let i = 0; i < ones; i++) {
      const col = i % 5;
      const row = Math.floor(i / 5);
      g += `<rect x="${262 + col * 22}" y="${82 + row * 52}" width="6" height="40" rx="2.5" fill="#C68B59" stroke="#6E4726" stroke-width="1.2"/>`;
    }
    return svgWrap(g, { label: state.title || `${tens} dizaine(s) et ${ones} unité(s)` });
  }

  function renderTableauDU(state = {}) {
    const freeMode = Boolean(state.free_mode);
    const op = state.operator || null; // "+" | "−" | null
    const a = state.a !== undefined ? String(state.a) : "14";
    const b = state.b !== undefined ? String(state.b) : null;
    const res = state.result !== undefined ? String(state.result) : (op ? "??" : null);
    const hlCol = state.highlight_col || null; // "d" | "u"

    const splitDU = (str) => {
      if (str === null || str === undefined) return ["", ""];
      const s = String(str).trim();
      if (s.length === 1) return ["", s];
      return [s.slice(0, -1), s.slice(-1)];
    };

    const [ad, au] = splitDU(a);
    const [bd, bu] = splitDU(b);
    const [rd, ru] = splitDU(res);

    let g = "";
    if (state.title) g += badgeText(200, 18, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42" });

    const ox = 132;
    const oy = 38;
    const cw = 72;
    const rh = 38;
    const rows = op ? 3 : 1;

    // Colonnes colorées
    if (!freeMode) {
      g += `<rect x="${ox}" y="${oy}" width="${cw}" height="${rh}" fill="${hlCol === "d" ? "#FDE68A" : "#FEF3C7"}" stroke="#D97706" stroke-width="1.8"/>`;
      g += `<rect x="${ox + cw}" y="${oy}" width="${cw}" height="${rh}" fill="${hlCol === "u" ? "#99F6E4" : "#CCFBF1"}" stroke="#0D9488" stroke-width="1.8"/>`;
      g += `<text x="${ox + cw / 2}" y="${oy + 25}" text-anchor="middle" font-family="${FONT}" font-size="18" font-weight="800" fill="#92400E">d</text>`;
      g += `<text x="${ox + cw * 1.5}" y="${oy + 25}" text-anchor="middle" font-family="${FONT}" font-size="18" font-weight="800" fill="#115E59">u</text>`;
    }

    const bodyY = freeMode ? oy + 12 : oy + rh;
    const rowData = op ? [[ad, au], [bd, bu], [rd, ru]] : [[ad, au]];
    rowData.forEach(([dVal, uVal], rIdx) => {
      const y = bodyY + rIdx * rh + (rIdx === 2 ? 6 : 0);
      const isRes = op && rIdx === 2;
      g += `<rect x="${ox}" y="${y}" width="${cw}" height="${rh}" fill="${isRes ? "#F8FAFC" : "#FFFFFF"}" stroke="${hlCol === "d" ? "#D97706" : "#94A3B8"}" stroke-width="${hlCol === "d" ? 2.2 : 1.4}"/>`;
      g += `<rect x="${ox + cw}" y="${y}" width="${cw}" height="${rh}" fill="${isRes ? "#F8FAFC" : "#FFFFFF"}" stroke="${hlCol === "u" ? "#0D9488" : "#94A3B8"}" stroke-width="${hlCol === "u" ? 2.2 : 1.4}"/>`;
      g += `<text x="${ox + cw / 2}" y="${y + 27}" text-anchor="middle" font-family="${FONT}" font-size="23" font-weight="800" fill="${dVal === "?" ? "#B45309" : "#0F172A"}">${esc(dVal)}</text>`;
      g += `<text x="${ox + cw * 1.5}" y="${y + 27}" text-anchor="middle" font-family="${FONT}" font-size="23" font-weight="800" fill="${uVal === "?" ? "#B45309" : "#0F172A"}">${esc(uVal)}</text>`;
      if (op && rIdx === 1) {
        g += `<text x="${ox - 24}" y="${y + 27}" text-anchor="middle" font-family="${FONT}" font-size="26" font-weight="800" fill="#1D4ED8">${esc(op)}</text>`;
        g += `<line x1="${ox - 34}" y1="${y + rh + 3}" x2="${ox + cw * 2 + 8}" y2="${y + rh + 3}" stroke="#0F172A" stroke-width="2.8"/>`;
      }
    });

    if (state.with_fagots) {
      const nA = Number(a);
      if (!Number.isNaN(nA)) {
        const t = Math.floor(nA / 10);
        for (let i = 0; i < Math.min(t, 4); i++) {
          g += drawFagot(36 + i * 22, 118, { scale: 0.55 });
        }
      }
    }
    return svgWrap(g, { label: state.title || "Tableau dizaines / unités" });
  }

  // ---------------------------------------------------------------------------
  // 9. diagramme_barres — Modèle en barres Singapour (5 structures — M20)
  // ---------------------------------------------------------------------------
  function renderDiagrammeBarres(state = {}) {
    const structure = state.structure || "part_whole"; // "part_whole" | "compare"
    let g = "";
    if (state.title) g += badgeText(200, 19, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42" });

    if (structure === "compare") {
      const top = state.top || { label: "Awa", value: 11, color: "#3B82F6" };
      const bottom = state.bottom || { label: "Sami", value: "?", color: "#10B981" };
      const diff = state.diff ?? 4;
      const topLen = 250;
      const botLen = state.bottom_longer ? 250 : 162;
      const realTopLen = state.bottom_longer ? 162 : topLen;

      // Barre 1
      g += `<text x="24" y="88" font-family="${FONT}" font-size="13" font-weight="800" fill="#1E293B">${esc(top.label)}</text>`;
      g += `<rect x="88" y="64" width="${realTopLen}" height="38" rx="6" fill="${top.color || "#DBEAFE"}" fill-opacity="0.22" stroke="${top.color || "#2563EB"}" stroke-width="2.2"/>`;
      g += `<text x="${88 + realTopLen / 2}" y="89" text-anchor="middle" font-family="${FONT}" font-size="19" font-weight="800" fill="#0F172A">${esc(top.value)}</text>`;

      // Barre 2
      g += `<text x="24" y="150" font-family="${FONT}" font-size="13" font-weight="800" fill="#1E293B">${esc(bottom.label)}</text>`;
      g += `<rect x="88" y="126" width="${botLen}" height="38" rx="6" fill="${bottom.color || "#D1FAE5"}" fill-opacity="0.22" stroke="${bottom.color || "#059669"}" stroke-width="2.2"/>`;
      g += `<text x="${88 + botLen / 2}" y="151" text-anchor="middle" font-family="${FONT}" font-size="19" font-weight="800" fill="${bottom.value === "?" ? "#B45309" : "#0F172A"}">${esc(bottom.value)}</text>`;

      // Zone d'écart (différence)
      const diffX = 88 + Math.min(realTopLen, botLen);
      const diffW = Math.abs(realTopLen - botLen);
      const diffY = state.bottom_longer ? 64 : 126;
      g += `<line x1="${diffX}" y1="60" x2="${diffX}" y2="170" stroke="#94A3B8" stroke-width="1.5" stroke-dasharray="4 3"/>`;
      g += `<rect x="${diffX}" y="${diffY}" width="${diffW}" height="38" rx="6" fill="#FEF3C7" stroke="#D97706" stroke-width="2" stroke-dasharray="5 3"/>`;
      g += `<text x="${diffX + diffW / 2}" y="${diffY + 25}" text-anchor="middle" font-family="${FONT}" font-size="17" font-weight="800" fill="#92400E">${esc(diff)}</text>`;
    } else {
      const partA = state.part_a || { label: "Départ", value: 8, color: "#2563EB" };
      const partB = state.part_b || { label: "Ajout", value: 5, color: "#D97706" };
      const whole = state.whole ?? "?";
      const totalW = 320;
      const numA = typeof partA.value === "number" ? partA.value : 6;
      const numB = typeof partB.value === "number" ? partB.value : 4;
      const wA = Math.max(92, Math.min(228, Math.round((totalW * numA) / Math.max(1, numA + numB))));
      const wB = totalW - wA;
      const ox = 40;
      const oy = 94;

      // Accolade du Tout au-dessus
      g += `<path d="M${ox},${oy - 10} Q${ox},${oy - 24} ${ox + 16},${oy - 24} L${200 - 12},${oy - 24} Q200,${oy - 24} 200,${oy - 36} Q200,${oy - 24} ${200 + 12},${oy - 24} L${ox + totalW - 16},${oy - 24} Q${ox + totalW},${oy - 24} ${ox + totalW},${oy - 10}" fill="none" stroke="#4338CA" stroke-width="2.2"/>`;
      g += badgeText(200, oy - 48, `Tout : ${whole}`, { bg: whole === "?" ? "#FEF3C7" : "#EEF2FF", border: whole === "?" ? "#F59E0B" : "#6366F1", color: whole === "?" ? "#92400E" : "#3730A3", size: 13 });

      g += `<rect x="${ox}" y="${oy}" width="${wA}" height="52" rx="6" fill="#DBEAFE" stroke="#2563EB" stroke-width="2.2"/>`;
      g += `<text x="${ox + wA / 2}" y="${oy + 32}" text-anchor="middle" font-family="${FONT}" font-size="21" font-weight="800" fill="${partA.value === "?" ? "#B45309" : "#1E3A8A"}">${esc(partA.value)}</text>`;
      if (partA.label) g += `<text x="${ox + wA / 2}" y="${oy + 70}" text-anchor="middle" font-family="${FONT}" font-size="12" font-weight="700" fill="#475569">${esc(partA.label)}</text>`;

      g += `<rect x="${ox + wA}" y="${oy}" width="${wB}" height="52" rx="6" fill="#FEF3C7" stroke="#D97706" stroke-width="2.2"/>`;
      g += `<text x="${ox + wA + wB / 2}" y="${oy + 32}" text-anchor="middle" font-family="${FONT}" font-size="21" font-weight="800" fill="${partB.value === "?" ? "#B45309" : "#92400E"}">${esc(partB.value)}</text>`;
      if (partB.label) g += `<text x="${ox + wA + wB / 2}" y="${oy + 70}" text-anchor="middle" font-family="${FONT}" font-size="12" font-weight="700" fill="#475569">${esc(partB.label)}</text>`;
    }
    return svgWrap(g, { label: state.title || "Diagramme en barres" });
  }

  // ---------------------------------------------------------------------------
  // 10. outils_specialises (8 sous-outils : M12, M21, M22)
  // ---------------------------------------------------------------------------
  function renderPartage2Paniers(state = {}) {
    const obj = state.object || "mangue";
    const leftCount = Number(state.left ?? 3);
    const rightCount = Number(state.right ?? 3);
    const remainder = Number(state.remainder ?? 0);
    let g = "";
    if (state.title) g += badgeText(200, 19, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42" });

    // 2 paniers
    [[110, leftCount, "#3B82F6"], [290, rightCount, "#10B981"]].forEach(([cx, cnt, col]) => {
      g += `<path d="M${cx - 64},122 L${cx - 50},176 Q${cx},186 ${cx + 50},176 L${cx + 64},122 Z" fill="#F3E5AB" stroke="#9A6B2F" stroke-width="2"/>`;
      g += `<ellipse cx="${cx}" cy="122" rx="64" ry="12" fill="#E6CC80" stroke="#9A6B2F" stroke-width="1.8"/>`;
      for (let i = 0; i < cnt; i++) {
        const dx = ((i % 4) - (Math.min(cnt, 4) - 1) / 2) * 24;
        const dy = Math.floor(i / 4) * -22;
        g += miniIcon(obj, cx + dx, 110 + dy, { scale: 0.92 });
      }
      g += `<circle cx="${cx}" cy="154" r="14" fill="#FFFFFF" stroke="${col}" stroke-width="1.8"/>
            <text x="${cx}" y="159" text-anchor="middle" font-family="${FONT}" font-size="14" font-weight="800" fill="${col}">${cnt}</text>`;
    });
    if (remainder > 0) {
      g += `<rect x="164" y="42" width="72" height="36" rx="10" fill="#FEF2F2" stroke="#EF4444" stroke-width="1.6"/>`;
      for (let i = 0; i < remainder; i++) {
        g += miniIcon(obj, 200 + (i - (remainder - 1) / 2) * 22, 60, { scale: 0.88 });
      }
    }
    return svgWrap(g, { label: state.title || "Partage dans deux paniers" });
  }

  function renderQuadrillage(state = {}) {
    const cols = Number(state.cols ?? 4);
    const rows = Number(state.rows ?? 4);
    const cw = Math.min(38, Math.floor(152 / rows));
    const ox = 46;
    const oy = 42;
    let g = "";
    if (state.title) g += badgeText(200, 19, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42" });

    // Grille vierge sans aucune coordonnée alphanumérique C2/B4 !
    for (let r = 0; r < rows; r++) {
      for (let c = 0; c < cols; c++) {
        g += `<rect x="${ox + c * cw}" y="${oy + r * cw}" width="${cw}" height="${cw}" fill="#FFFFFF" stroke="#64748B" stroke-width="1.4"/>`;
      }
    }
    const start = state.start || [0, rows - 1];
    const target = state.target || [2, 1];
    g += miniIcon(state.start_icon || "etoile", ox + (start[0] + 0.5) * cw, oy + (start[1] + 0.5) * cw, { scale: 0.9, color: "#F59E0B" });
    if (state.show_target !== false) {
      g += miniIcon(state.target_icon || "mangue", ox + (target[0] + 0.5) * cw, oy + (target[1] + 0.5) * cw, { scale: 0.9 });
    }
    // Bande de flèches à droite
    const arrows = state.arrows || ["→", "→", "↑", "↑"];
    g += `<rect x="228" y="64" width="148" height="96" rx="12" fill="#F8FAFC" stroke="#CBD5E1" stroke-width="1.5"/>`;
    g += `<text x="302" y="84" text-anchor="middle" font-family="${FONT}" font-size="11.5" font-weight="800" fill="#475569">Chemin fléché</text>`;
    arrows.forEach((ar, i) => {
      const ax = 248 + (i % 4) * 35;
      const ay = 104 + Math.floor(i / 4) * 32;
      g += `<rect x="${ax - 13}" y="${ay - 12}" width="26" height="24" rx="6" fill="#EEF2FF" stroke="#6366F1" stroke-width="1.4"/>
            <text x="${ax}" y="${ay + 6}" text-anchor="middle" font-family="${FONT}" font-size="16" font-weight="800" fill="#3730A3">${esc(ar)}</text>`;
    });
    return svgWrap(g, { label: state.title || "Quadrillage et déplacements fléchés" });
  }

  function renderCartesFormesSolides(state = {}) {
    const items = state.items || ["carre_pivote", "pave_droit", "triangle", "boule"];
    let g = "";
    if (state.title) g += badgeText(200, 19, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42" });
    const cw = 82;
    const gap = 12;
    const startX = 200 - (items.length * cw + (items.length - 1) * gap) / 2;

    items.forEach((shape, i) => {
      const cx = startX + i * (cw + gap) + cw / 2;
      const cy = 118;
      g += `<rect x="${(cx - cw / 2).toFixed(1)}" y="58" width="${cw}" height="122" rx="12" fill="#FFFFFF" stroke="#94A3B8" stroke-width="1.6"/>`;
      switch (shape) {
        case "carre_pivote":
          g += `<rect x="-20" y="-20" width="40" height="40" transform="translate(${cx},${cy}) rotate(45)" fill="#93C5FD" stroke="#1D4ED8" stroke-width="2.2"/>`;
          break;
        case "carre":
          g += `<rect x="${cx - 22}" y="${cy - 22}" width="44" height="44" fill="#93C5FD" stroke="#1D4ED8" stroke-width="2.2"/>`;
          break;
        case "rectangle":
          g += `<rect x="${cx - 28}" y="${cy - 16}" width="56" height="32" fill="#A7F3D0" stroke="#047857" stroke-width="2.2"/>`;
          break;
        case "triangle":
          g += `<polygon points="${cx},${cy - 25} ${cx + 25},${cy + 20} ${cx - 25},${cy + 20}" fill="#FCA5A5" stroke="#B91C1C" stroke-width="2.2"/>`;
          break;
        case "rond":
        case "cercle":
          g += `<circle cx="${cx}" cy="${cy}" r="23" fill="#FDE68A" stroke="#B45309" stroke-width="2.2"/>`;
          break;
        case "cube":
          g += `<polygon points="${cx - 18},${cy - 8} ${cx + 8},${cy - 8} ${cx + 8},${cy + 18} ${cx - 18},${cy + 18}" fill="#93C5FD" stroke="#1E3A8A" stroke-width="1.8"/>
                <polygon points="${cx - 18},${cy - 8} ${cx - 6},${cy - 20} ${cx + 20},${cy - 20} ${cx + 8},${cy - 8}" fill="#DBEAFE" stroke="#1E3A8A" stroke-width="1.8"/>
                <polygon points="${cx + 8},${cy - 8} ${cx + 20},${cy - 20} ${cx + 20},${cy + 6} ${cx + 8},${cy + 18}" fill="#60A5FA" stroke="#1E3A8A" stroke-width="1.8"/>`;
          break;
        case "pave_droit":
          g += `<polygon points="${cx - 26},${cy - 4} ${cx + 12},${cy - 4} ${cx + 12},${cy + 18} ${cx - 26},${cy + 18}" fill="#FCD34D" stroke="#92400E" stroke-width="1.8"/>
                <polygon points="${cx - 26},${cy - 4} ${cx - 14},${cy - 16} ${cx + 24},${cy - 16} ${cx + 12},${cy - 4}" fill="#FEF3C7" stroke="#92400E" stroke-width="1.8"/>
                <polygon points="${cx + 12},${cy - 4} ${cx + 24},${cy - 16} ${cx + 24},${cy + 6} ${cx + 12},${cy + 18}" fill="#F59E0B" stroke="#92400E" stroke-width="1.8"/>`;
          break;
        case "cylindre":
          g += `<path d="M${cx - 18},${cy - 16} L${cx - 18},${cy + 16} A18,7 0 0,0 ${cx + 18},${cy + 16} L${cx + 18},${cy - 16} Z" fill="#A7F3D0" stroke="#047857" stroke-width="1.8"/>
                <ellipse cx="${cx}" cy="${cy - 16}" rx="18" ry="7" fill="#D1FAE5" stroke="#047857" stroke-width="1.8"/>`;
          break;
        case "boule":
          g += `<circle cx="${cx}" cy="${cy}" r="22" fill="#FDA4AF" stroke="#9F1239" stroke-width="2"/>
                <ellipse cx="${cx - 7}" cy="${cy - 7}" rx="6" ry="3.5" transform="rotate(-30 ${cx - 7} ${cy - 7})" fill="#FFF1F2" opacity="0.8"/>`;
          break;
      }
    });
    return svgWrap(g, { label: state.title || "Formes planes et solides usuels" });
  }

  function renderRegletteBandes(state = {}) {
    const bands = state.bands || [
      { color: "#3B82F6", length: 5, offset: 0 },
      { color: "#D97706", length: 7, offset: 0 },
    ];
    const showZeroLine = state.show_zero_line !== false;
    const unitPx = 30;
    const ox = 54;
    let g = "";
    if (state.title) g += badgeText(200, 19, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42" });

    if (showZeroLine) {
      g += `<line x1="${ox}" y1="44" x2="${ox}" y2="188" stroke="#DC2626" stroke-width="2.4" stroke-dasharray="5 3"/>`;
      g += `<text x="${ox}" y="202" text-anchor="middle" font-family="${FONT}" font-size="11" font-weight="800" fill="#DC2626">Départ (0)</text>`;
    }
    bands.forEach((b, idx) => {
      const y = 64 + idx * 46;
      const x = ox + Number(b.offset ?? 0) * unitPx;
      const w = Number(b.length ?? 4) * unitPx;
      g += `<rect x="${x}" y="${y}" width="${w}" height="28" rx="6" fill="${b.color || "#3B82F6"}" stroke="#1E293B" stroke-width="1.6"/>`;
      if (state.show_units) {
        for (let u = 1; u < b.length; u++) {
          g += `<line x1="${x + u * unitPx}" y1="${y}" x2="${x + u * unitPx}" y2="${y + 28}" stroke="#FFFFFF" stroke-width="1.5" stroke-dasharray="3 2"/>`;
        }
      }
    });
    return svgWrap(g, { label: state.title || "Comparaison de longueurs" });
  }

  function renderBalanceComparaison(state = {}) {
    const tilt = Number(state.tilt ?? -1); // -1 = gauche plus lourd, 0 = équilibre, +1 = droite plus lourd
    const deg = tilt * -13;
    const leftObj = state.left_object || "caillou";
    const rightObj = state.right_object || "banane";
    let g = "";
    if (state.title) g += badgeText(200, 19, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42" });

    // Socle
    g += `<polygon points="172,196 228,196 206,120 194,120" fill="#64748B" stroke="#1E293B" stroke-width="1.8"/>`;
    // Fléau incliné
    const rad = (deg * Math.PI) / 180;
    const lx = 200 - 102 * Math.cos(rad);
    const ly = 114 - 102 * Math.sin(rad);
    const rx = 200 + 102 * Math.cos(rad);
    const ry = 114 + 102 * Math.sin(rad);
    g += `<line x1="${lx.toFixed(1)}" y1="${ly.toFixed(1)}" x2="${rx.toFixed(1)}" y2="${ry.toFixed(1)}" stroke="#334155" stroke-width="5" stroke-linecap="round"/>`;
    g += `<circle cx="200" cy="114" r="7" fill="#F59E0B" stroke="#92400E" stroke-width="1.8"/>`;

    // Plateaux
    [[lx, ly, leftObj, state.left_scale || 1.2], [rx, ry, rightObj, state.right_scale || 1.2]].forEach(([px, py, obj, sc]) => {
      g += `<line x1="${px.toFixed(1)}" y1="${py.toFixed(1)}" x2="${(px - 26).toFixed(1)}" y2="${(py + 34).toFixed(1)}" stroke="#64748B" stroke-width="1.5"/>
            <line x1="${px.toFixed(1)}" y1="${py.toFixed(1)}" x2="${(px + 26).toFixed(1)}" y2="${(py + 34).toFixed(1)}" stroke="#64748B" stroke-width="1.5"/>
            <path d="M${(px - 34).toFixed(1)},${(py + 34).toFixed(1)} Q${px.toFixed(1)},${(py + 46).toFixed(1)} ${(px + 34).toFixed(1)},${(py + 34).toFixed(1)} Z" fill="#E2E8F0" stroke="#334155" stroke-width="1.8"/>`;
      g += miniIcon(obj, px, py + 22, { scale: sc });
    });
    return svgWrap(g, { label: state.title || "Balance de comparaison" });
  }

  function renderRecipients(state = {}) {
    const cupsLeft = Number(state.cups_left ?? 3);
    const cupsRight = Number(state.cups_right ?? 3);
    let g = "";
    if (state.title) g += badgeText(200, 19, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42" });

    // Verre haut-étroit vs bol large-bas (piège perceptif)
    g += `<rect x="78" y="54" width="44" height="114" rx="6" fill="#E0F2FE" stroke="#0284C7" stroke-width="2.2"/>`;
    g += `<rect x="80" y="96" width="40" height="70" rx="3" fill="#38BDF8" opacity="0.65"/>`;
    g += `<path d="M232,118 L242,168 L328,168 L338,118 Z" fill="#E0F2FE" stroke="#0284C7" stroke-width="2.2"/>`;
    g += `<path d="M238,136 L243,166 L327,166 L332,136 Z" fill="#38BDF8" opacity="0.65"/>`;

    // Gobelets-étalons sous chaque récipient
    for (let i = 0; i < cupsLeft; i++) g += miniIcon("gobelet", 76 + i * 24, 192, { scale: 0.72 });
    for (let i = 0; i < cupsRight; i++) g += miniIcon("gobelet", 260 + i * 24, 192, { scale: 0.72 });
    return svgWrap(g, { label: state.title || "Comparaison de contenances" });
  }

  function renderCalendrierSemaine(state = {}) {
    const days = [
      { short: "Lun", col: "#EF4444" },
      { short: "Mar", col: "#F97316" },
      { short: "Mer", col: "#EAB308" },
      { short: "Jeu", col: "#22C55E" },
      { short: "Ven", col: "#06B6D4" },
      { short: "Sam", col: "#3B82F6" },
      { short: "Dim", col: "#8B5CF6" },
    ];
    const today = Number(state.today ?? 2); // 0..6
    const target = state.target;
    let g = "";
    if (state.title) g += badgeText(200, 19, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42" });

    const cw = 48;
    const gap = 5;
    const startX = 200 - (7 * cw + 6 * gap) / 2;
    days.forEach((d, idx) => {
      const x = startX + idx * (cw + gap);
      const isToday = idx === today;
      const isTarget = idx === target;
      g += `<rect x="${x}" y="76" width="${cw}" height="82" rx="10" fill="${isToday ? "#FEF3C7" : isTarget ? "#EEF2FF" : "#FFFFFF"}" stroke="${isToday ? "#D97706" : d.col}" stroke-width="${isToday ? 2.8 : 1.8}"/>`;
      g += `<circle cx="${x + cw / 2}" cy="98" r="10" fill="${d.col}"/>`;
      g += `<text x="${x + cw / 2}" y="128" text-anchor="middle" font-family="${FONT}" font-size="12" font-weight="800" fill="#1E293B">${d.short}</text>`;
      // Icône audio non-lecteur
      g += `<text x="${x + cw / 2}" y="148" text-anchor="middle" font-family="${FONT}" font-size="11" fill="#64748B">🔊</text>`;
      if (isToday) g += badgeText(x + cw / 2, 58, "Aujourd’hui", { bg: "#FEF3C7", border: "#F59E0B", color: "#92400E", size: 10 });
    });
    return svgWrap(g, { label: state.title || "Calendrier audio de la semaine" });
  }

  function renderMonnaieEnfants(state = {}) {
    const coins = state.coins || [50, 25, 10, 5];
    const price = state.price ?? 85;
    const currency = state.currency || "FCFA";
    const item = state.item || "mangue";
    let g = "";
    if (state.title) g += badgeText(200, 19, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42" });

    // Objet et étiquette prix à gauche
    g += `<rect x="24" y="54" width="128" height="128" rx="14" fill="#FFFBEB" stroke="#F59E0B" stroke-width="1.8"/>`;
    g += miniIcon(item, 88, 102, { scale: 2.1 });
    g += badgeText(88, 156, `${price} ${currency}`, { bg: "#FFFFFF", border: "#D97706", color: "#92400E", size: 13 });

    // Pièces à droite
    g += `<rect x="168" y="54" width="208" height="128" rx="14" fill="#F8FAFC" stroke="#CBD5E1" stroke-width="1.5"/>`;
    coins.forEach((val, idx) => {
      const col = idx % 3;
      const row = Math.floor(idx / 3);
      const cx = 208 + col * 64;
      const cy = 92 + row * 54;
      const r = val >= 50 ? 22 : val >= 10 ? 19 : 16;
      const fill = val >= 25 ? "#FDE68A" : "#E2E8F0";
      const stroke = val >= 25 ? "#B45309" : "#475569";
      g += `<circle cx="${cx}" cy="${cy}" r="${r}" fill="${fill}" stroke="${stroke}" stroke-width="2"/>`;
      g += `<circle cx="${cx}" cy="${cy}" r="${r - 4}" fill="none" stroke="${stroke}" stroke-width="0.9" stroke-dasharray="3 2"/>`;
      g += `<text x="${cx}" y="${cy + 5}" text-anchor="middle" font-family="${FONT}" font-size="${val >= 100 ? 11 : 13}" font-weight="800" fill="#1E293B">${val}</text>`;
    });
    return svgWrap(g, { label: state.title || `Monnaie (${price} ${currency})` });
  }

  function renderOutilSpecialise(state = {}) {
    switch (state.subtool) {
      case "partage_2_paniers": return renderPartage2Paniers(state);
      case "quadrillage": return renderQuadrillage(state);
      case "cartes_formes_solides": return renderCartesFormesSolides(state);
      case "reglette_bandes": return renderRegletteBandes(state);
      case "balance_comparaison": return renderBalanceComparaison(state);
      case "recipients": return renderRecipients(state);
      case "calendrier_semaine": return renderCalendrierSemaine(state);
      case "monnaie_enfants": return renderMonnaieEnfants(state);
      default: return renderPartage2Paniers(state);
    }
  }

  // ---------------------------------------------------------------------------
  // 11. scene_spatiale — Moteur paramétrique d'espace M01 (sur/sous, dedans/dehors,
  //     gauche/droite, entre, près/loin, file orientée, grille 3×3, étagère/pile)
  // ---------------------------------------------------------------------------
  function spatialChip(x, y, label, { bg = "#FFFFFF", stroke = "#334155", color = "#0F172A", iconType = null, dashed = false, scale = 0.95 } = {}) {
    let out = "";
    if (iconType) {
      out += miniIcon(iconType, x, y - 6, { scale });
      if (label) {
        out += `<text x="${x.toFixed(1)}" y="${(y + 18).toFixed(1)}" text-anchor="middle" font-family="${FONT}" font-size="11" font-weight="700" fill="${color}">${esc(label)}</text>`;
      }
      return out;
    }
    const w = Math.max(46, Math.min(108, String(label).length * 7.2 + 16));
    out += `<rect x="${(x - w / 2).toFixed(1)}" y="${(y - 14).toFixed(1)}" width="${w.toFixed(1)}" height="28" rx="9" fill="${bg}" stroke="${stroke}" stroke-width="1.8" ${dashed ? 'stroke-dasharray="5 3"' : ""}/>`;
    out += `<text x="${x.toFixed(1)}" y="${(y + 4.5).toFixed(1)}" text-anchor="middle" font-family="${FONT}" font-size="11.5" font-weight="800" fill="${color}">${esc(label)}</text>`;
    return out;
  }

  function renderSceneSpatiale(state = {}) {
    const layout = state.layout || "surface"; // "surface" | "zone" | "row" | "distance" | "grid" | "vertical"
    let g = "";
    if (state.title) g += badgeText(200, 18, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42", size: 11 });

    if (layout === "surface") {
      // Support central (table, pont, lit, corde, passerelle, toit, colline, napperon, crochet)
      const supLabel = state.support_label || "Table";
      const supStyle = state.support_style || "table"; // "table" | "rope" | "hill" | "bridge" | "mat" | "hook"
      g += `<line x1="20" y1="194" x2="380" y2="194" stroke="#D6CCB4" stroke-width="1.5"/>`;

      if (supStyle === "rope") {
        g += `<line x1="48" y1="108" x2="352" y2="108" stroke="#92400E" stroke-width="3.2" stroke-dasharray="6 3"/>`;
        g += `<text x="358" y="112" font-family="${FONT}" font-size="11" font-weight="700" fill="#78350F">${esc(supLabel)}</text>`;
      } else if (supStyle === "hill") {
        g += `<path d="M40,194 Q200,96 360,194 Z" fill="#BBF7D0" stroke="#15803D" stroke-width="2"/>`;
        g += `<text x="200" y="176" text-anchor="middle" font-family="${FONT}" font-size="12" font-weight="800" fill="#166534">${esc(supLabel)}</text>`;
      } else if (supStyle === "bridge") {
        g += `<path d="M56,144 Q200,92 344,144 L344,158 Q200,112 56,158 Z" fill="#D4A373" stroke="#7F4F24" stroke-width="2"/>`;
        g += `<text x="200" y="136" text-anchor="middle" font-family="${FONT}" font-size="11.5" font-weight="800" fill="#582F0E">${esc(supLabel)}</text>`;
      } else if (supStyle === "mat") {
        g += `<rect x="76" y="102" width="248" height="72" rx="14" fill="#FEF3C7" stroke="#D97706" stroke-width="2"/>`;
        g += `<text x="200" y="186" text-anchor="middle" font-family="${FONT}" font-size="11" font-weight="700" fill="#92400E">${esc(supLabel)}</text>`;
      } else if (supStyle === "hook") {
        g += `<circle cx="200" cy="64" r="7" fill="#64748B" stroke="#1E293B" stroke-width="1.8"/>`;
        g += `<path d="M200,71 L200,82 Q200,90 192,90" fill="none" stroke="#1E293B" stroke-width="2.4"/>`;
        g += `<text x="234" y="69" font-family="${FONT}" font-size="11" font-weight="700" fill="#475569">${esc(supLabel)}</text>`;
      } else {
        // Table / lit / toit
        g += `<rect x="86" y="114" width="228" height="14" rx="4" fill="#C68B59" stroke="#6E4726" stroke-width="1.8"/>`;
        g += `<rect x="100" y="128" width="12" height="66" fill="#A47148" stroke="#6E4726" stroke-width="1.4"/>`;
        g += `<rect x="288" y="128" width="12" height="66" fill="#A47148" stroke="#6E4726" stroke-width="1.4"/>`;
        g += `<text x="200" y="125" text-anchor="middle" font-family="${FONT}" font-size="10.5" font-weight="800" fill="#FFFDF7">${esc(supLabel)}</text>`;
      }

      if (state.show_aplomb) {
        g += `<line x1="112" y1="128" x2="112" y2="194" stroke="#2563EB" stroke-width="2" stroke-dasharray="5 3"/>
              <line x1="288" y1="128" x2="288" y2="194" stroke="#2563EB" stroke-width="2" stroke-dasharray="5 3"/>`;
      }
      (state.items || []).forEach((it) => {
        g += spatialChip(Number(it.x ?? 200), Number(it.y ?? 80), it.label || "", {
          bg: it.bg || "#FFFFFF",
          stroke: it.stroke || "#334155",
          color: it.color || "#0F172A",
          iconType: it.icon || null,
          dashed: Boolean(it.dashed),
        });
      });
    } else if (layout === "zone") {
      // Zones fermées (cercle, pré, mare, enclos haut/bas, drapeau carré, poche)
      const zones = state.zones || [{ label: "Enclos", x: 200, y: 120, rx: 108, ry: 58, fill: "#ECFDF5", stroke: "#059669" }];
      zones.forEach((z) => {
        if (z.shape === "rect") {
          g += `<rect x="${(z.x - z.rx).toFixed(1)}" y="${(z.y - z.ry).toFixed(1)}" width="${(z.rx * 2).toFixed(1)}" height="${(z.ry * 2).toFixed(1)}" rx="12" fill="${z.fill || "#EFF6FF"}" stroke="${z.stroke || "#2563EB"}" stroke-width="2.4" ${z.dashed ? 'stroke-dasharray="6 4"' : ""}/>`;
        } else {
          g += `<ellipse cx="${z.x}" cy="${z.y}" rx="${z.rx}" ry="${z.ry}" fill="${z.fill || "#ECFDF5"}" stroke="${z.stroke || "#059669"}" stroke-width="2.4" ${z.dashed ? 'stroke-dasharray="6 4"' : ""}/>`;
        }
        if (z.label) {
          g += `<text x="${z.x}" y="${(z.y - z.ry + 16).toFixed(1)}" text-anchor="middle" font-family="${FONT}" font-size="11" font-weight="800" fill="${z.stroke || "#065F46"}">${esc(z.label)}</text>`;
        }
      });
      (state.items || []).forEach((it) => {
        g += spatialChip(Number(it.x ?? 200), Number(it.y ?? 120), it.label || "", {
          bg: it.bg || "#FFFFFF",
          stroke: it.stroke || "#334155",
          color: it.color || "#0F172A",
          iconType: it.icon || null,
          dashed: Boolean(it.dashed),
        });
      });
    } else if (layout === "row") {
      // File orientée ou rangée (gauche/droite, entre, devant/derrière, avant/après)
      const dir = state.direction || "right"; // "right" | "left" | "up" | "none"
      const items = state.items || [];
      if (dir === "right" || dir === "left") {
        g += `<line x1="36" y1="62" x2="364" y2="62" stroke="#16A34A" stroke-width="2.4"/>`;
        if (dir === "right") {
          g += `<polygon points="368,62 356,56 356,68" fill="#16A34A"/>`;
        } else {
          g += `<polygon points="32,62 44,56 44,68" fill="#16A34A"/>`;
        }
        if (state.destination_label) {
          g += badgeText(dir === "right" ? 324 : 76, 46, state.destination_label, { bg: "#DCFCE7", border: "#16A34A", color: "#166534", size: 10.5 });
        }
      }
      g += `<line x1="24" y1="168" x2="376" y2="168" stroke="#D6CCB4" stroke-width="1.6"/>`;
      const span = 292;
      const startX = 200 - span / 2;
      items.forEach((it, idx) => {
        const ix = it.x !== undefined ? Number(it.x) : (items.length <= 1 ? 200 : startX + (idx * span) / (items.length - 1));
        const iy = Number(it.y ?? 126);
        if (it.bar) {
          g += `<line x1="${ix.toFixed(1)}" y1="84" x2="${ix.toFixed(1)}" y2="166" stroke="#0F172A" stroke-width="4" stroke-linecap="round"/>`;
        } else {
          g += spatialChip(ix, iy, it.label || "", {
            bg: it.ref ? "#FEF3C7" : (it.bg || "#FFFFFF"),
            stroke: it.ref ? "#D97706" : (it.stroke || "#334155"),
            color: it.ref ? "#92400E" : (it.color || "#0F172A"),
            iconType: it.icon || null,
            dashed: Boolean(it.dashed),
          });
        }
      });
    } else if (layout === "distance") {
      // Près de / loin de un repère unique
      const ref = state.ref || { label: "Puits", x: 74, y: 124 };
      g += `<line x1="24" y1="176" x2="376" y2="176" stroke="#D6CCB4" stroke-width="1.6"/>`;
      g += spatialChip(ref.x, ref.y, ref.label, { bg: "#DBEAFE", stroke: "#1D4ED8", color: "#1E3A8A" });
      (state.items || []).forEach((it) => {
        g += `<line x1="${ref.x + 28}" y1="${ref.y}" x2="${Number(it.x) - 24}" y2="${Number(it.y ?? 124)}" stroke="#CBD5E1" stroke-width="1.3" stroke-dasharray="4 3"/>`;
        g += spatialChip(Number(it.x), Number(it.y ?? 124), it.label || "", { bg: it.bg || "#FFFFFF", stroke: it.stroke || "#334155", iconType: it.icon || null });
      });
    } else if (layout === "grid") {
      // Grille 3×3 (colonne de droite, rangée du milieu, entre...)
      const cw = 76;
      const ch = 46;
      const ox = 200 - (cw * 3) / 2;
      const oy = 46;
      for (let r = 0; r < 3; r++) {
        for (let c = 0; c < 3; c++) {
          const hl = (state.highlight_col === c) || (state.highlight_row === r);
          g += `<rect x="${ox + c * cw}" y="${oy + r * ch}" width="${cw}" height="${ch}" fill="${hl ? "#FEF9EE" : "#FFFFFF"}" stroke="#64748B" stroke-width="1.6"/>`;
        }
      }
      (state.cells || []).forEach((cell) => {
        const cx = ox + (Number(cell.col) + 0.5) * cw;
        const cy = oy + (Number(cell.row) + 0.5) * ch;
        g += spatialChip(cx, cy, cell.label || "", { bg: cell.ref ? "#FEF3C7" : "#EFF6FF", stroke: cell.ref ? "#D97706" : "#2563EB", color: "#0F172A" });
      });
    } else {
      // Vertical : pile de caisses, toboggan, paniers haut/bas, camions montant vers pont
      const items = state.items || [];
      if (state.slope) {
        g += `<line x1="74" y1="68" x2="326" y2="178" stroke="#D97706" stroke-width="5" stroke-linecap="round"/>`;
      } else {
        g += `<line x1="200" y1="42" x2="200" y2="196" stroke="#CBD5E1" stroke-width="2" stroke-dasharray="5 3"/>`;
      }
      if (state.arrow_up) {
        g += `<line x1="336" y1="184" x2="336" y2="54" stroke="#16A34A" stroke-width="2.6"/>
              <polygon points="336,48 330,60 342,60" fill="#16A34A"/>`;
      }
      items.forEach((it, idx) => {
        const ix = Number(it.x ?? 200);
        const iy = Number(it.y ?? (64 + idx * 44));
        g += spatialChip(ix, iy, it.label || "", { bg: it.ref ? "#FEF3C7" : (it.bg || "#FFFFFF"), stroke: it.ref ? "#D97706" : (it.stroke || "#334155"), iconType: it.icon || null });
      });
    }
    return svgWrap(g, { label: state.title || "Scène spatiale M01" });
  }

  // ---------------------------------------------------------------------------
  // 12–17. Outils visuels Lecture CI (L01–L12)
  // ---------------------------------------------------------------------------
  function epistemicPill(x, y, text, { bg = "#F8FAFC", border = "#CBD5E1", color = "#334155", active = false, w = 108 } = {}) {
    const sw = active ? 2.6 : 1.4;
    return `<g>
      <rect x="${(x - w / 2).toFixed(1)}" y="${(y - 12).toFixed(1)}" width="${w}" height="24" rx="12" fill="${bg}" stroke="${border}" stroke-width="${sw}"/>
      <text x="${x.toFixed(1)}" y="${(y + 4).toFixed(1)}" text-anchor="middle" font-family="${FONT}" font-size="10.5" font-weight="800" fill="${color}">${esc(text)}</text>
    </g>`;
  }

  function renderEpistemicBar(y = 198, active = null, labels = ["Oui ✓", "Non ✗", "On ne sait pas encore ?"]) {
    const styles = [
      { bg: "#DCFCE7", border: "#16A34A", color: "#166534", w: 74, x: 76 },
      { bg: "#FEE2E2", border: "#DC2626", color: "#991B1B", w: 74, x: 162 },
      { bg: "#FEF3C7", border: "#D97706", color: "#92400E", w: 164, x: 292 },
    ];
    return labels.map((lbl, idx) => {
      const s = styles[idx] || styles[2];
      return epistemicPill(s.x, y, lbl, { bg: s.bg, border: s.border, color: s.color, w: s.w, active: active === lbl });
    }).join("");
  }

  function childAvatar(x, y, name, { color = "#2563EB", active = false, scale = 1 } = {}) {
    const ring = active ? `<circle cx="0" cy="-4" r="19" fill="none" stroke="#D97706" stroke-width="2.6" stroke-dasharray="4 3"/>` : "";
    return `<g transform="translate(${x.toFixed(1)},${y.toFixed(1)}) scale(${scale})">
      ${ring}
      <circle cx="0" cy="-4" r="15" fill="#FDE68A" stroke="${color}" stroke-width="2"/>
      <circle cx="-4.5" cy="-6" r="1.8" fill="#1E293B"/>
      <circle cx="4.5" cy="-6" r="1.8" fill="#1E293B"/>
      <path d="M-4,1 Q0,4 4,1" fill="none" stroke="#1E293B" stroke-width="1.4" stroke-linecap="round"/>
      <path d="M-12,17 Q0,9 12,17" fill="${color}" stroke="${color}" stroke-width="1.5"/>
      <text x="0" y="29" text-anchor="middle" font-family="${FONT}" font-size="11" font-weight="800" fill="#1E293B">${esc(name)}</text>
    </g>`;
  }

  function renderLivreImages(state = {}) {
    const mode = state.mode || "line";
    let g = "";
    if (state.title) g += badgeText(200, 18, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42", size: 11 });

    if (mode === "book") {
      const books = state.books || [
        { label: "Livre A", orientation: "upside_down" },
        { label: "Livre B", orientation: "upright", highlight: true },
        { label: "Livre C", orientation: "back" },
      ];
      const spacing = 340 / books.length;
      books.forEach((b, idx) => {
        const cx = 30 + spacing * (idx + 0.5);
        const rot = b.orientation === "upside_down" ? 180 : 0;
        const fill = b.orientation === "back" ? "#CBD5E1" : "#FEF3C7";
        const stroke = b.highlight ? "#16A34A" : "#92400E";
        g += `<g transform="translate(${cx.toFixed(1)},108)">
          <rect x="-42" y="-52" width="84" height="96" rx="7" fill="${fill}" stroke="${stroke}" stroke-width="${b.highlight ? 2.8 : 1.8}"/>
          <rect x="-42" y="-52" width="12" height="96" rx="3" fill="#B45309"/>
          <g transform="rotate(${rot})">
            ${b.orientation === "back"
              ? `<line x1="-18" y1="-12" x2="26" y2="-12" stroke="#64748B" stroke-width="2"/><line x1="-18" y1="6" x2="20" y2="6" stroke="#64748B" stroke-width="2"/>`
              : `<circle cx="6" cy="-16" r="14" fill="#F59E0B" stroke="#92400E" stroke-width="1.4"/><polygon points="-14,24 6,-2 28,24" fill="#16A34A" opacity="0.75"/>`}
          </g>
          <text x="0" y="64" text-anchor="middle" font-family="${FONT}" font-size="11" font-weight="800" fill="#1E293B">${esc(b.label || "")}</text>
        </g>`;
      });
    } else if (mode === "characters") {
      const chars = state.characters || [{ name: "Awa", color: "#2563EB", active: true }, { name: "Sami", color: "#059669" }, { name: "Lili", color: "#D97706" }];
      g += `<rect x="24" y="38" width="352" height="156" rx="14" fill="#F8FAFC" stroke="#CBD5E1" stroke-width="1.5"/>`;
      if (state.audio_label) g += badgeText(200, 58, `🔊 ${state.audio_label}`, { bg: "#EFF6FF", border: "#93C5FD", color: "#1E40AF", size: 10.5 });
      const span = 300 / Math.max(1, chars.length);
      chars.forEach((c, idx) => {
        const cx = 50 + span * (idx + 0.5);
        g += childAvatar(cx, 126, c.name, { color: c.color || "#2563EB", active: Boolean(c.active), scale: 1.15 });
        if (c.icon) g += miniIcon(c.icon, cx + 28, 102, { scale: 0.9 });
      });
    } else {
      // "line" ou "two_lines"
      const lines = state.lines || ["●  ○  ○  ○  ○"];
      g += `<rect x="34" y="42" width="332" height="152" rx="12" fill="#FFFFFF" stroke="#B45309" stroke-width="2"/>`;
      g += `<rect x="34" y="42" width="14" height="152" rx="4" fill="#D97706"/>`;
      lines.forEach((line, idx) => {
        const ly = lines.length === 1 ? 116 : 86 + idx * 54;
        g += `<line x1="68" y1="${ly + 14}" x2="344" y2="${ly + 14}" stroke="#E2E8F0" stroke-width="1.5" stroke-dasharray="4 3"/>`;
        if (idx === 0 || state.show_return_arrow) {
          g += `<circle cx="72" cy="${ly}" r="7" fill="#16A34A" stroke="#14532D" stroke-width="1.5"/>`;
        }
        g += `<text x="88" y="${ly + 5}" font-family="${FONT}" font-size="${lines.length === 1 ? 17 : 15}" font-weight="800" fill="#0F172A">${esc(line)}</text>`;
        if (state.show_arrow !== false && idx === 0) {
          g += `<line x1="88" y1="${ly + 24}" x2="328" y2="${ly + 24}" stroke="#16A34A" stroke-width="2.4"/>
                <polygon points="336,${ly + 24} 324,${ly + 18} 324,${ly + 30}" fill="#16A34A"/>`;
        }
      });
      if (state.show_return_arrow && lines.length >= 2) {
        g += `<path d="M332,94 C356,112 94,116 74,132" fill="none" stroke="#2563EB" stroke-width="2.4" stroke-dasharray="5 3"/>
              <polygon points="72,135 82,130 78,121" fill="#2563EB"/>`;
      }
    }
    return svgWrap(g, { label: state.title || "Livre illustré et sens de lecture" });
  }

  function renderFriseRecit(state = {}) {
    const frames = state.frames || [
      { step: 1, label: "Awa prend le chapeau", icon: "mangue" },
      { step: 2, label: "Awa sort dans la cour", icon: "etoile" },
    ];
    let g = "";
    if (state.title) g += badgeText(200, 18, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42", size: 11 });

    if (state.sentences && state.sentences.length > 0) {
      g += `<rect x="20" y="34" width="360" height="${22 + state.sentences.length * 18}" rx="10" fill="#FFFBEB" stroke="#F59E0B" stroke-width="1.4"/>`;
      state.sentences.forEach((s, i) => {
        const txt = typeof s === "string" ? s : s.text;
        const isProof = typeof s === "object" && s.proof && state.highlight_proof !== false;
        const y = 51 + i * 18;
        if (isProof) g += `<rect x="28" y="${y - 12}" width="344" height="16" rx="5" fill="#DCFCE7" stroke="#16A34A" stroke-width="1.2"/>`;
        g += `<text x="36" y="${y}" font-family="${FONT}" font-size="11.5" font-weight="${isProof ? 800 : 700}" fill="${isProof ? "#166534" : "#1E293B"}">${esc(txt)}</text>`;
      });
    }

    const topY = state.sentences && state.sentences.length > 0 ? 44 + state.sentences.length * 18 + 16 : 48;
    const n = Math.max(2, Math.min(3, frames.length));
    const cardW = n === 3 ? 108 : 154;
    const gap = n === 3 ? 14 : 28;
    const startX = 200 - (n * cardW + (n - 1) * gap) / 2;
    const cardH = Math.min(118, 200 - topY);

    frames.slice(0, 3).forEach((f, idx) => {
      const x = startX + idx * (cardW + gap);
      const hl = Boolean(f.highlight);
      g += `<rect x="${x.toFixed(1)}" y="${topY}" width="${cardW}" height="${cardH}" rx="11" fill="${hl ? "#EEF2FF" : "#FFFFFF"}" stroke="${hl ? "#4F46E5" : "#94A3B8"}" stroke-width="${hl ? 2.4 : 1.6}"/>`;
      const num = f.placed_slot ?? f.step ?? (idx + 1);
      g += `<circle cx="${(x + 16).toFixed(1)}" cy="${topY + 16}" r="11" fill="${state.show_numbers !== false ? "#2563EB" : "#E2E8F0"}"/>`;
      g += `<text x="${(x + 16).toFixed(1)}" y="${topY + 20}" text-anchor="middle" font-family="${FONT}" font-size="11" font-weight="800" fill="${state.show_numbers !== false ? "#FFFFFF" : "#64748B"}">${esc(num)}</text>`;
      if (f.icon) g += miniIcon(f.icon, x + cardW / 2, topY + cardH * 0.44, { scale: 1.15 });
      g += `<text x="${(x + cardW / 2).toFixed(1)}" y="${topY + cardH - 12}" text-anchor="middle" font-family="${FONT}" font-size="10" font-weight="700" fill="#1E293B">${esc(String(f.label || "").slice(0, 22))}</text>`;
      if (idx < n - 1) {
        const ax = x + cardW + gap / 2;
        g += `<text x="${ax.toFixed(1)}" y="${topY + cardH / 2 + 4}" text-anchor="middle" font-family="${FONT}" font-size="15" font-weight="800" fill="#16A34A">→</text>`;
      }
    });
    return svgWrap(g, { label: state.title || "Frise de récit" });
  }

  function renderBandeSyllabes(state = {}) {
    const mode = state.mode || "syllables";
    let g = "";
    if (state.title) g += badgeText(200, 18, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42", size: 11 });

    if (mode === "words") {
      // Barrettes rectangulaires (visuellement distinctes des jetons ronds de syllabes)
      g += `<rect x="28" y="42" width="344" height="44" rx="11" fill="#EFF6FF" stroke="#3B82F6" stroke-width="1.6"/>`;
      g += `<text x="200" y="69" text-anchor="middle" font-family="${FONT}" font-size="14" font-weight="800" fill="#1E3A8A">🔊 « ${esc(state.sentence || "Sami lave le vélo")} »</text>`;
      const placed = Number(state.word_bars_placed ?? state.word_bars_expected ?? 4);
      const count = placed > 0 ? placed : Math.max(1, Number(state.reserve_bars ?? 4));
      const bw = Math.min(72, 310 / count - 8);
      const gap = 10;
      const startX = 200 - (count * bw + (count - 1) * gap) / 2;
      g += `<text x="200" y="106" text-anchor="middle" font-family="${FONT}" font-size="10.5" font-weight="700" fill="#475569">${placed > 0 ? "1 bâtonnet par mot de la phrase" : "Réserve de petites barres · pose 1 barre par mot"}</text>`;
      for (let i = 0; i < count; i++) {
        const bx = startX + i * (bw + gap);
        g += `<rect x="${bx.toFixed(1)}" y="122" width="${bw.toFixed(1)}" height="32" rx="6" fill="${placed > 0 ? "#0D9488" : "#F1F5F9"}" stroke="${placed > 0 ? "#115E59" : "#0D9488"}" stroke-width="1.8" ${placed > 0 ? "" : 'stroke-dasharray="5 3"'}/>`;
        g += `<text x="${(bx + bw / 2).toFixed(1)}" y="142" text-anchor="middle" font-family="${FONT}" font-size="11" font-weight="800" fill="${placed > 0 ? "#FFFFFF" : "#0F766E"}">${placed > 0 ? `Mot ${i + 1}` : "+"}</text>`;
      }
    } else if (mode === "initial_sound") {
      const target = state.target_card || { label: "savon", icon: "gobelet" };
      const cards = state.cards || [
        { label: "salade", icon: "mangue", highlight: true },
        { label: "vélo", icon: "bille" },
        { label: "banane", icon: "banane" },
      ];
      g += `<rect x="134" y="34" width="132" height="54" rx="12" fill="#FEF3C7" stroke="#D97706" stroke-width="2"/>`;
      g += miniIcon(target.icon || "etoile", 162, 61, { scale: 1.05 });
      g += `<text x="218" y="65" text-anchor="middle" font-family="${FONT}" font-size="13" font-weight="800" fill="#92400E">🔊 ${esc(target.label)}</text>`;
      const n = cards.length;
      const cw = Math.min(106, 340 / n - 10);
      const gap = 12;
      const startX = 200 - (n * cw + (n - 1) * gap) / 2;
      cards.forEach((c, idx) => {
        const cx = startX + idx * (cw + gap);
        const hl = Boolean(c.highlight);
        g += `<rect x="${cx.toFixed(1)}" y="112" width="${cw.toFixed(1)}" height="82" rx="12" fill="${hl ? "#DCFCE7" : "#FFFFFF"}" stroke="${hl ? "#16A34A" : "#94A3B8"}" stroke-width="${hl ? 2.6 : 1.6}"/>`;
        g += miniIcon(c.icon || "jeton", cx + cw / 2, 144, { scale: 1.15 });
        g += `<text x="${(cx + cw / 2).toFixed(1)}" y="180" text-anchor="middle" font-family="${FONT}" font-size="11" font-weight="800" fill="#1E293B">🔊 ${esc(c.label)}</text>`;
      });
    } else {
      // "syllables" — jetons RONDS
      const sc = Number(state.image_scale ?? 1.25);
      g += `<rect x="128" y="36" width="144" height="68" rx="12" fill="#FFFBEB" stroke="#F59E0B" stroke-width="1.8"/>`;
      g += miniIcon(state.icon || "banane", 168, 70, { scale: sc });
      g += `<text x="228" y="74" text-anchor="middle" font-family="${FONT}" font-size="13" font-weight="800" fill="#92400E">🔊 ${esc(state.word || "ba-na-ne")}</text>`;
      const count = Math.max(1, Number(state.tokens_placed ?? state.tokens_expected ?? 3));
      const labels = state.syllable_labels || [];
      const gap = 58;
      const startX = 200 - ((count - 1) * gap) / 2;
      g += `<line x1="56" y1="154" x2="344" y2="154" stroke="#E2E8F0" stroke-width="2"/>`;
      for (let i = 0; i < count; i++) {
        const cx = startX + i * gap;
        g += `<circle cx="${cx.toFixed(1)}" cy="154" r="19" fill="#F97316" stroke="#9A3412" stroke-width="2.2"/>`;
        g += `<text x="${cx.toFixed(1)}" y="159" text-anchor="middle" font-family="${FONT}" font-size="12" font-weight="800" fill="#FFFFFF">${esc(labels[i] || (i + 1))}</text>`;
        if (state.show_arcs) {
          g += `<path d="M${(cx - 22).toFixed(1)},180 Q${cx.toFixed(1)},196 ${(cx + 22).toFixed(1)},180" fill="none" stroke="#EA580C" stroke-width="2.2"/>`;
        }
      }
      g += `<text x="200" y="206" text-anchor="middle" font-family="${FONT}" font-size="10" font-weight="700" fill="#64748B">1 jeton rond par syllabe entendue</text>`;
    }
    return svgWrap(g, { label: state.title || "Bande syllabes et mots" });
  }

  function renderCartesLettresSons(state = {}) {
    const mode = state.mode || "cards";
    let g = "";
    if (state.title) g += badgeText(200, 18, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42", size: 11 });

    if (mode === "keyboard") {
      if (state.audio_prompt) g += badgeText(200, 44, `🔊 Dictée : ${state.audio_prompt}`, { bg: "#EFF6FF", border: "#93C5FD", color: "#1E40AF", size: 11.5 });
      const typed = String(state.typed ?? "");
      g += `<rect x="78" y="62" width="244" height="38" rx="10" fill="#FFFFFF" stroke="#2563EB" stroke-width="2"/>`;
      g += `<text x="200" y="87" text-anchor="middle" font-family="${FONT}" font-size="20" font-weight="800" letter-spacing="4" fill="#0F172A">${esc(typed || "___")}</text>`;
      const keys = state.keys || ["a", "l", "t", "o", "p", "i", "b", "é"];
      const perRow = Math.min(8, Math.max(4, Math.ceil(keys.length / 2)));
      const kw = Math.min(40, 336 / perRow - 6);
      keys.forEach((k, idx) => {
        const row = Math.floor(idx / perRow);
        const col = idx % perRow;
        const rowLen = Math.min(perRow, keys.length - row * perRow);
        const rowStartX = 200 - (rowLen * kw + (rowLen - 1) * 6) / 2;
        const kx = rowStartX + col * (kw + 6);
        const ky = 114 + row * 40;
        const isAcc = /[éèê]/.test(k);
        g += `<rect x="${kx.toFixed(1)}" y="${ky}" width="${kw.toFixed(1)}" height="32" rx="7" fill="${isAcc ? "#FEF3C7" : "#F1F5F9"}" stroke="${isAcc ? "#D97706" : "#64748B"}" stroke-width="1.6"/>`;
        g += `<text x="${(kx + kw / 2).toFixed(1)}" y="${ky + 21}" text-anchor="middle" font-family="${FONT}" font-size="15" font-weight="800" fill="#0F172A">${esc(k)}</text>`;
      });
    } else if (mode === "silent_letter") {
      const word = String(state.word || "lit");
      const silent = new Set(state.silent_indices || [word.length - 1]);
      const letters = Array.from(word);
      const bw = Math.min(46, 320 / Math.max(1, letters.length) - 8);
      const gap = 8;
      const startX = 200 - (letters.length * bw + (letters.length - 1) * gap) / 2;
      g += `<text x="200" y="54" text-anchor="middle" font-family="${FONT}" font-size="11.5" font-weight="700" fill="#475569">🔍 Loupe lettre muette · touche chaque lettre séparément</text>`;
      letters.forEach((ch, idx) => {
        const bx = startX + idx * (bw + gap);
        const isSilent = silent.has(idx);
        const isHl = state.highlight_index === idx;
        g += `<rect x="${bx.toFixed(1)}" y="74" width="${bw.toFixed(1)}" height="56" rx="10" fill="${isSilent ? "#E2E8F0" : "#FFFFFF"}" stroke="${isHl ? "#D97706" : isSilent ? "#64748B" : "#2563EB"}" stroke-width="${isHl ? 3 : 2}" ${isSilent ? 'stroke-dasharray="5 3"' : ""}/>`;
        g += `<text x="${(bx + bw / 2).toFixed(1)}" y="111" text-anchor="middle" font-family="${FONT}" font-size="24" font-weight="800" fill="${isSilent ? "#64748B" : "#0F172A"}">${esc(ch)}</text>`;
      });
      if (state.show_all_heard_pill !== false) {
        g += badgeText(200, 168, "Toutes les lettres s’entendent", { bg: "#ECFDF5", border: "#10B981", color: "#065F46", size: 11.5 });
      }
    } else if (mode === "case_match") {
      const upper = state.upper || ["A", "L", "T", "O"];
      const lower = state.lower || ["l", "o", "a", "t"];
      const n = Math.min(upper.length, lower.length);
      const gap = 74;
      const startX = 200 - ((n - 1) * gap) / 2;
      for (let i = 0; i < n; i++) {
        const x = startX + i * gap;
        g += `<rect x="${(x - 24).toFixed(1)}" y="46" width="48" height="46" rx="10" fill="#EEF2FF" stroke="#4F46E5" stroke-width="2"/>`;
        g += `<text x="${x.toFixed(1)}" y="77" text-anchor="middle" font-family="${FONT}" font-size="22" font-weight="800" fill="#312E81">${esc(upper[i])}</text>`;
        g += `<rect x="${(x - 24).toFixed(1)}" y="132" width="48" height="46" rx="10" fill="#FFFBEB" stroke="#D97706" stroke-width="2"/>`;
        g += `<text x="${x.toFixed(1)}" y="163" text-anchor="middle" font-family="${FONT}" font-size="22" font-weight="800" fill="#92400E">${esc(lower[i])}</text>`;
      }
      if (state.show_pair_line) {
        g += `<line x1="${startX.toFixed(1)}" y1="92" x2="${(startX + 2 * gap).toFixed(1)}" y2="132" stroke="#16A34A" stroke-width="2.4" stroke-dasharray="5 3"/>`;
      }
    } else {
      // "cards" — 3 ou 4 cartes lettres / syllabes
      if (state.audio_prompt) g += badgeText(200, 46, `🔊 ${state.audio_prompt}`, { bg: "#EFF6FF", border: "#93C5FD", color: "#1E40AF", size: 11.5 });
      const cards = state.cards || [{ text: "la", highlight: true }, { text: "al" }, { text: "ta" }, { text: "lo" }];
      const n = cards.length;
      const cw = Math.min(82, 344 / n - 10);
      const gap = 12;
      const startX = 200 - (n * cw + (n - 1) * gap) / 2;
      cards.forEach((c, idx) => {
        const x = startX + idx * (cw + gap);
        const hl = Boolean(c.highlight);
        g += `<rect x="${x.toFixed(1)}" y="82" width="${cw.toFixed(1)}" height="88" rx="12" fill="${hl ? "#DCFCE7" : "#FFFFFF"}" stroke="${hl ? "#16A34A" : "#64748B"}" stroke-width="${hl ? 2.8 : 1.8}"/>`;
        g += `<text x="${(x + cw / 2).toFixed(1)}" y="134" text-anchor="middle" font-family="${FONT}" font-size="${String(c.text).length > 4 ? 17 : 24}" font-weight="800" fill="#0F172A">${esc(c.text)}</text>`;
        if (c.sub) g += `<text x="${(x + cw / 2).toFixed(1)}" y="158" text-anchor="middle" font-family="${FONT}" font-size="10" font-weight="700" fill="#64748B">${esc(c.sub)}</text>`;
      });
    }
    return svgWrap(g, { label: state.title || "Cartes lettres et sons" });
  }

  function renderRailFusion(state = {}) {
    const mode = state.mode || "merge";
    let g = "";
    if (state.title) g += badgeText(200, 18, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42", size: 11 });

    if (mode === "digraph") {
      const word = String(state.word || "mouton");
      const dg = String(state.digraph || "ou");
      const pos = Number(state.digraph_start ?? word.indexOf(dg));
      const letters = Array.from(word);
      const bw = Math.min(44, 320 / Math.max(1, letters.length) - 6);
      const gap = 6;
      const startX = 200 - (letters.length * bw + (letters.length - 1) * gap) / 2;
      g += `<line x1="36" y1="142" x2="364" y2="142" stroke="#94A3B8" stroke-width="3" stroke-linecap="round"/>`;
      letters.forEach((ch, idx) => {
        const x = startX + idx * (bw + gap);
        const inDg = pos >= 0 && (idx === pos || idx === pos + dg.length - 1);
        g += `<rect x="${x.toFixed(1)}" y="74" width="${bw.toFixed(1)}" height="54" rx="9" fill="${inDg ? "#FEF3C7" : "#FFFFFF"}" stroke="${inDg ? "#D97706" : "#64748B"}" stroke-width="${inDg ? 2.4 : 1.6}"/>`;
        g += `<text x="${(x + bw / 2).toFixed(1)}" y="110" text-anchor="middle" font-family="${FONT}" font-size="22" font-weight="800" fill="#0F172A">${esc(ch)}</text>`;
      });
      if (pos >= 0) {
        const fx = startX + pos * (bw + gap) - 4;
        const fw = dg.length * bw + (dg.length - 1) * gap + 8;
        g += `<rect x="${fx.toFixed(1)}" y="68" width="${fw.toFixed(1)}" height="66" rx="12" fill="none" stroke="#EA580C" stroke-width="3"/>`;
        g += badgeText(fx + fw / 2, 52, `Cadre « ${dg} »`, { bg: "#FFEDD5", border: "#EA580C", color: "#9A3412", size: 10.5 });
      }
      if (state.syllables && state.syllables.length) {
        g += badgeText(200, 174, state.syllables.join("  ·  "), { bg: "#EEF2FF", border: "#818CF8", color: "#312E81", size: 13 });
      }
    } else if (mode === "invert") {
      const pair = state.pair || ["la", "al"];
      const n = pair.length;
      const cw = 104;
      const gap = 22;
      const startX = 200 - (n * cw + (n - 1) * gap) / 2;
      pair.forEach((syl, idx) => {
        const x = startX + idx * (cw + gap);
        const hl = idx === 0 && state.highlight_first;
        g += `<rect x="${x.toFixed(1)}" y="64" width="${cw}" height="82" rx="12" fill="${hl ? "#DCFCE7" : "#FFFFFF"}" stroke="${hl ? "#16A34A" : "#2563EB"}" stroke-width="2.2"/>`;
        g += `<text x="${(x + cw / 2).toFixed(1)}" y="110" text-anchor="middle" font-family="${FONT}" font-size="28" font-weight="800" fill="#0F172A">${esc(syl)}</text>`;
        g += `<line x1="${(x + 16).toFixed(1)}" y1="128" x2="${(x + cw - 16).toFixed(1)}" y2="128" stroke="#16A34A" stroke-width="2.2"/>
              <polygon points="${(x + cw - 12).toFixed(1)},128 ${(x + cw - 22).toFixed(1)},123 ${(x + cw - 22).toFixed(1)},133" fill="#16A34A"/>`;
      });
      g += `<text x="200" y="180" text-anchor="middle" font-family="${FONT}" font-size="11" font-weight="700" fill="#475569">L’ordre gauche → droite change la syllabe</text>`;
    } else {
      // "merge" — wagons sur rail (CV, VC, CVC)
      const wagons = state.wagons || ["l", "a"];
      const result = state.result || wagons.join("");
      const sep = state.separated ? 22 : 8;
      const ww = 46;
      const totalW = wagons.length * ww + (wagons.length - 1) * sep;
      const startX = 48;
      g += `<line x1="28" y1="138" x2="372" y2="138" stroke="#64748B" stroke-width="3.2" stroke-linecap="round"/>`;
      wagons.forEach((w, idx) => {
        const x = startX + idx * (ww + sep);
        const isFirst = idx === 0;
        g += `<rect x="${x}" y="78" width="${ww}" height="48" rx="9" fill="${isFirst ? "#DBEAFE" : "#FEF3C7"}" stroke="${isFirst ? "#2563EB" : "#D97706"}" stroke-width="2.2"/>`;
        g += `<circle cx="${x + 12}" cy="132" r="5" fill="#334155"/><circle cx="${x + ww - 12}" cy="132" r="5" fill="#334155"/>`;
        g += `<text x="${x + ww / 2}" y="110" text-anchor="middle" font-family="${FONT}" font-size="24" font-weight="800" fill="#0F172A">${esc(w)}</text>`;
      });
      const arrowX = startX + totalW + 14;
      g += `<line x1="${arrowX}" y1="102" x2="${arrowX + 38}" y2="102" stroke="#16A34A" stroke-width="3"/>
            <polygon points="${arrowX + 46},102 ${arrowX + 34},95 ${arrowX + 34},109" fill="#16A34A"/>`;
      const resX = arrowX + 58;
      g += `<rect x="${resX}" y="70" width="${Math.max(82, 368 - resX)}" height="60" rx="12" fill="#DCFCE7" stroke="#16A34A" stroke-width="2.5"/>`;
      g += `<text x="${resX + Math.max(82, 368 - resX) / 2}" y="109" text-anchor="middle" font-family="${FONT}" font-size="26" font-weight="800" fill="#14532D">${esc(result)}</text>`;
      if (state.show_arrow !== false) {
        g += `<line x1="48" y1="162" x2="352" y2="162" stroke="#16A34A" stroke-width="2.2"/>
              <polygon points="360,162 348,156 348,168" fill="#16A34A"/>
              <text x="200" y="184" text-anchor="middle" font-family="${FONT}" font-size="11" font-weight="700" fill="#166534">Lire de gauche à droite</text>`;
      }
    }
    return svgWrap(g, { label: state.title || "Rail de fusion syllabique" });
  }

  function renderPhraseATrous(state = {}) {
    const mode = state.mode || "fill_tool_word";
    let g = "";
    if (state.title) g += badgeText(200, 18, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42", size: 11 });

    if (mode === "pronoun_bridge") {
      const sents = state.sentences || ["Fati a un vélo.", "Elle lave le vélo."];
      const portraits = state.portraits || [{ name: "Fati", color: "#DB2777", active: true }, { name: "Ali", color: "#2563EB" }];
      g += `<rect x="26" y="38" width="348" height="58" rx="12" fill="#FFFFFF" stroke="#4F46E5" stroke-width="2"/>`;
      sents.slice(0, 2).forEach((s, i) => {
        g += `<text x="200" y="${62 + i * 22}" text-anchor="middle" font-family="${FONT}" font-size="14.5" font-weight="800" fill="#0F172A">${esc(s)}</text>`;
      });
      portraits.slice(0, 3).forEach((p, idx) => {
        const px = portraits.length === 2 ? (120 + idx * 160) : (90 + idx * 110);
        g += childAvatar(px, 152, p.name, { color: p.color || "#2563EB", active: Boolean(p.active), scale: 1.05 });
      });
      if (state.show_bridge !== false) {
        g += `<path d="M168,94 C150,112 132,118 122,130" fill="none" stroke="#DB2777" stroke-width="2.6" stroke-dasharray="5 3"/>
              <polygon points="120,133 130,127 121,121" fill="#DB2777"/>`;
      }
    } else if (mode === "scene_match") {
      const sents = state.sentences || ["Lili a la moto. Toto a le vélo."];
      g += `<rect x="24" y="36" width="352" height="42" rx="10" fill="#FFFBEB" stroke="#F59E0B" stroke-width="1.8"/>`;
      g += `<text x="200" y="62" text-anchor="middle" font-family="${FONT}" font-size="13.5" font-weight="800" fill="#0F172A">${esc(sents.join(" "))}</text>`;
      const scenes = state.scenes || [
        { label: "Scène A", actor: "Lili", obj: "moto", icon: "etoile", highlight: true },
        { label: "Scène B", actor: "Toto", obj: "moto", icon: "bille" },
        { label: "Scène C", actor: "Lili", obj: "vélo", icon: "mangue" },
      ];
      const cw = 108;
      const gap = 14;
      const startX = 200 - (scenes.length * cw + (scenes.length - 1) * gap) / 2;
      scenes.slice(0, 3).forEach((sc, idx) => {
        const x = startX + idx * (cw + gap);
        g += `<rect x="${x.toFixed(1)}" y="96" width="${cw}" height="86" rx="11" fill="${sc.highlight ? "#DCFCE7" : "#FFFFFF"}" stroke="${sc.highlight ? "#16A34A" : "#94A3B8"}" stroke-width="${sc.highlight ? 2.5 : 1.6}"/>`;
        g += `<text x="${(x + cw / 2).toFixed(1)}" y="114" text-anchor="middle" font-family="${FONT}" font-size="10.5" font-weight="800" fill="#475569">${esc(sc.label)}</text>`;
        g += miniIcon(sc.icon || "jeton", x + cw / 2, 142, { scale: 1.05 });
        g += `<text x="${(x + cw / 2).toFixed(1)}" y="172" text-anchor="middle" font-family="${FONT}" font-size="10.5" font-weight="700" fill="#0F172A">${esc(`${sc.actor || ""} · ${sc.obj || ""}`)}</text>`;
      });
      if (state.proof_word) g += badgeText(200, 200, `Mot-preuve : « ${state.proof_word} »`, { bg: "#DCFCE7", border: "#16A34A", color: "#166534", size: 10.5 });
    } else if (mode === "builder") {
      const tiles = state.tiles || ["Mila", "coupe", "le", "melon."];
      const placed = state.placed || [];
      g += `<rect x="28" y="44" width="344" height="46" rx="11" fill="#F8FAFC" stroke="#2563EB" stroke-width="2" stroke-dasharray="6 4"/>`;
      g += `<text x="200" y="72" text-anchor="middle" font-family="${FONT}" font-size="15" font-weight="800" fill="${placed.length ? "#0F172A" : "#94A3B8"}">${esc(placed.length ? placed.join("  ") : "Pose les étiquettes dans l’ordre")}</text>`;
      const n = tiles.length;
      const tw = Math.min(82, 344 / n - 8);
      const gap = 10;
      const startX = 200 - (n * tw + (n - 1) * gap) / 2;
      tiles.forEach((t, idx) => {
        const x = startX + idx * (tw + gap);
        g += `<rect x="${x.toFixed(1)}" y="118" width="${tw.toFixed(1)}" height="42" rx="10" fill="#FFFBEB" stroke="#D97706" stroke-width="2"/>`;
        g += `<text x="${(x + tw / 2).toFixed(1)}" y="144" text-anchor="middle" font-family="${FONT}" font-size="13.5" font-weight="800" fill="#92400E">${esc(t)}</text>`;
      });
    } else {
      // "fill_tool_word"
      const phrase = `${state.sentence_before || ""} [ ${state.blank || "___"} ] ${state.sentence_after || "moto"}`.trim();
      g += `<rect x="28" y="42" width="344" height="52" rx="12" fill="#FFFFFF" stroke="#2563EB" stroke-width="2"/>`;
      g += `<text x="200" y="74" text-anchor="middle" font-family="${FONT}" font-size="17" font-weight="800" fill="#0F172A">${esc(phrase)}</text>`;
      const opts = state.options || ["le", "la", "l’"];
      const ow = Math.min(82, 330 / opts.length - 10);
      const gap = 14;
      const startX = 200 - (opts.length * ow + (opts.length - 1) * gap) / 2;
      opts.forEach((opt, idx) => {
        const x = startX + idx * (ow + gap);
        const hl = opt === state.highlight_word;
        g += `<rect x="${x.toFixed(1)}" y="122" width="${ow.toFixed(1)}" height="46" rx="11" fill="${hl ? "#DCFCE7" : "#EEF2FF"}" stroke="${hl ? "#16A34A" : "#4F46E5"}" stroke-width="${hl ? 2.6 : 1.8}"/>`;
        g += `<text x="${(x + ow / 2).toFixed(1)}" y="151" text-anchor="middle" font-family="${FONT}" font-size="17" font-weight="800" fill="#1E293B">${esc(opt)}</text>`;
      });
    }
    return svgWrap(g, { label: state.title || "Phrase, mots-outils et compréhension" });
  }

  // ---------------------------------------------------------------------------
  // 18–25. Outils visuels Pensée critique CI (PC01–PC12)
  // ---------------------------------------------------------------------------
  function renderPcDuoPreuve(state = {}) {
    const mode = state.mode || "duo";
    let g = "";
    if (state.title) g += badgeText(200, 18, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42", size: 11 });

    if (mode === "align" || mode === "incomplete") {
      const aligned = state.aligned !== false && mode !== "incomplete";
      const lengths = state.lengths || [170, 215];
      const labels = state.labels || ["Calebasse A", "Calebasse B"];
      const colors = state.colors || ["#2563EB", "#EA580C"];
      g += `<rect x="26" y="38" width="348" height="128" rx="12" fill="#F8FAFC" stroke="#CBD5E1" stroke-width="1.5"/>`;
      if (aligned) {
        g += `<line x1="76" y1="48" x2="76" y2="156" stroke="#16A34A" stroke-width="3"/>`;
        g += badgeText(76, 42, "Départ", { bg: "#DCFCE7", border: "#16A34A", color: "#166534", size: 9.5 });
      }
      const xA = aligned ? 76 : 62;
      const xB = aligned ? 76 : 122;
      g += `<rect x="${xA}" y="68" width="${Math.min(250, lengths[0])}" height="28" rx="8" fill="${colors[0]}" opacity="0.88"/>`;
      g += `<text x="${xA + 10}" y="86" font-family="${FONT}" font-size="11" font-weight="800" fill="#FFFFFF">${esc(labels[0])}</text>`;
      g += `<rect x="${xB}" y="112" width="${Math.min(250, lengths[1])}" height="28" rx="8" fill="${colors[1]}" opacity="0.88"/>`;
      g += `<text x="${xB + 10}" y="130" font-family="${FONT}" font-size="11" font-weight="800" fill="#FFFFFF">${esc(labels[1])}</text>`;
      if (state.occluded || mode === "incomplete") {
        g += `<rect x="248" y="54" width="114" height="102" rx="10" fill="#E2E8F0" stroke="#64748B" stroke-width="2" stroke-dasharray="6 4"/>`;
        g += `<text x="305" y="109" text-anchor="middle" font-family="${FONT}" font-size="12" font-weight="800" fill="#475569">Zone cachée ?</text>`;
      }
      g += renderEpistemicBar(194, state.verdict_highlight, state.verdicts || ["Pareil", "Différent", "On ne voit pas assez"]);
    } else {
      // "duo" — deux vues côte à côte + loupe preuve
      const left = state.left_view || { label: "Vue A", icon: "mangue", detail: "Sans feuille" };
      const right = state.right_view || { label: "Vue B", icon: "mangue", detail: "Feuille qui dépasse", hotspot: true };
      [left, right].forEach((v, idx) => {
        const x = idx === 0 ? 28 : 210;
        g += `<rect x="${x}" y="42" width="162" height="148" rx="13" fill="#FFFFFF" stroke="${v.hotspot ? "#D97706" : "#94A3B8"}" stroke-width="${v.hotspot ? 2.4 : 1.6}"/>`;
        g += badgeText(x + 81, 58, v.label || `Vue ${idx + 1}`, { bg: "#F1F5F9", border: "#CBD5E1", color: "#334155", size: 10.5 });
        g += miniIcon(v.icon || "mangue", x + 81, 114, { scale: 2.1 });
        if (v.hotspot) {
          g += `<circle cx="${x + 110}" cy="96" r="18" fill="rgba(217,119,6,0.16)" stroke="#D97706" stroke-width="2.4" stroke-dasharray="5 3"/>`;
          g += `<text x="${x + 110}" y="100" text-anchor="middle" font-family="${FONT}" font-size="12">🔍</text>`;
        }
        g += `<text x="${x + 81}" y="174" text-anchor="middle" font-family="${FONT}" font-size="10.5" font-weight="700" fill="#1E293B">${esc(v.detail || "")}</text>`;
      });
    }
    return svgWrap(g, { label: state.title || "Deux vues et détail-preuve" });
  }

  function renderPcTriMachine(state = {}) {
    const mode = state.mode || "machine";
    let g = "";
    if (state.title) g += badgeText(200, 18, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42", size: 11 });

    if (mode === "baskets") {
      const baskets = state.baskets || [
        { label: "Ronds", icon: "bille", color: "#2563EB" },
        { label: "Carrés", icon: "carre", color: "#D97706" },
      ];
      baskets.slice(0, 2).forEach((b, idx) => {
        const bx = idx === 0 ? 28 : 212;
        g += `<rect x="${bx}" y="78" width="160" height="114" rx="14" fill="#FFFBEB" stroke="${b.color || "#94A3B8"}" stroke-width="2.2"/>`;
        g += badgeText(bx + 80, 94, b.label, { bg: "#FFFFFF", border: b.color || "#94A3B8", color: "#1E293B", size: 11 });
        g += miniIcon(b.icon || "jeton", bx + 54, 144, { scale: 1.3, color: b.color });
        g += miniIcon(b.icon || "jeton", bx + 104, 144, { scale: 1.0, color: b.color });
      });
      const ni = state.new_item || { icon: "bille", color: "#16A34A", label: "Nouvel objet" };
      g += `<rect x="148" y="34" width="104" height="36" rx="10" fill="#ECFDF5" stroke="#16A34A" stroke-width="2" stroke-dasharray="4 3"/>`;
      g += miniIcon(ni.icon || "bille", 174, 52, { scale: 0.95, color: ni.color });
      g += `<text x="218" y="56" text-anchor="middle" font-family="${FONT}" font-size="10.5" font-weight="800" fill="#166534">${esc(ni.label || "Où va-t-il ?")}</text>`;
    } else {
      // "machine" — fente UNIQUE de carte secrète + 3 objets-tests
      g += `<rect x="26" y="38" width="176" height="94" rx="12" fill="#EEF2FF" stroke="#4F46E5" stroke-width="2"/>`;
      g += `<text x="114" y="56" text-anchor="middle" font-family="${FONT}" font-size="10.5" font-weight="800" fill="#312E81">Machine · 1 seule règle secrète</text>`;
      // Fente unique + carte ?
      g += `<rect x="64" y="66" width="100" height="12" rx="4" fill="#1E1B4B"/>`;
      g += `<rect x="86" y="72" width="56" height="44" rx="7" fill="#FEF3C7" stroke="#D97706" stroke-width="2"/>`;
      g += `<text x="114" y="100" text-anchor="middle" font-family="${FONT}" font-size="20" font-weight="800" fill="#92400E">?</text>`;

      // Panier accepté à droite
      g += `<rect x="216" y="38" width="158" height="94" rx="12" fill="#DCFCE7" stroke="#16A34A" stroke-width="1.8"/>`;
      g += `<text x="295" y="56" text-anchor="middle" font-family="${FONT}" font-size="10.5" font-weight="800" fill="#166534">Déjà acceptés ✓</text>`;
      const exs = state.accepted_examples || [
        { icon: "jeton", color: "#DC2626" },
        { icon: "jeton", color: "#DC2626" },
      ];
      exs.slice(0, 3).forEach((e, i) => {
        g += miniIcon(e.icon || "jeton", 256 + i * 40, 94, { scale: 1.15, color: e.color || "#DC2626" });
      });

      // 3 objets-tests en bas (anti-biais de nouveauté !)
      const tests = state.test_objects || [
        { label: "Rond rouge", icon: "jeton", color: "#DC2626" },
        { label: "Rond jaune", icon: "jeton", color: "#EAB308", highlight: true },
        { label: "Carré bleu", icon: "carre", color: "#2563EB" },
      ];
      const tw = 108;
      const gap = 14;
      const startX = 200 - (tests.length * tw + (tests.length - 1) * gap) / 2;
      tests.slice(0, 3).forEach((t, idx) => {
        const x = startX + idx * (tw + gap);
        g += `<rect x="${x.toFixed(1)}" y="144" width="${tw}" height="58" rx="10" fill="${t.highlight ? "#FEF3C7" : "#FFFFFF"}" stroke="${t.highlight ? "#D97706" : "#94A3B8"}" stroke-width="${t.highlight ? 2.4 : 1.5}"/>`;
        g += miniIcon(t.icon || "jeton", x + 24, 173, { scale: 1.05, color: t.color });
        g += `<text x="${(x + 70).toFixed(1)}" y="177" text-anchor="middle" font-family="${FONT}" font-size="10.5" font-weight="800" fill="#1E293B">${esc(t.label)}</text>`;
      });
    }
    return svgWrap(g, { label: state.title || "Tri et machine à règle secrète" });
  }

  function renderPcFaitBulles(state = {}) {
    const mode = state.mode || "photo_bubbles";
    let g = "";
    if (state.title) g += badgeText(200, 18, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42", size: 11 });

    if (mode === "film") {
      const frames = state.frames || [
        { step: 1, caption: "Sol sec", icon: "etoile" },
        { step: 2, caption: "Bassine renversée", icon: "gobelet", decisive: true },
        { step: 3, caption: "Flaque d’eau", icon: "bille" },
      ];
      g += `<rect x="20" y="48" width="360" height="142" rx="12" fill="#1E293B"/>`;
      for (let hx = 34; hx <= 366; hx += 22) {
        g += `<rect x="${hx}" y="54" width="10" height="6" rx="2" fill="#FFFDF7"/>`;
        g += `<rect x="${hx}" y="178" width="10" height="6" rx="2" fill="#FFFDF7"/>`;
      }
      frames.slice(0, 3).forEach((f, idx) => {
        const x = 32 + idx * 116;
        const dec = Boolean(f.decisive) && state.highlight_decisive !== false;
        g += `<rect x="${x}" y="68" width="104" height="102" rx="8" fill="${dec ? "#FEF3C7" : "#FFFDF7"}" stroke="${dec ? "#F59E0B" : "#94A3B8"}" stroke-width="${dec ? 2.8 : 1.4}"/>`;
        g += `<text x="${x + 14}" y="84" font-family="${FONT}" font-size="11" font-weight="800" fill="#2563EB">${idx + 1}</text>`;
        g += miniIcon(f.icon || "etoile", x + 52, 114, { scale: 1.25 });
        g += `<text x="${x + 52}" y="156" text-anchor="middle" font-family="${FONT}" font-size="10" font-weight="800" fill="#0F172A">${esc(f.caption)}</text>`;
      });
    } else {
      // "photo_bubbles"
      const photo = state.photo || { label: "Photo du réel", fact: "Sol mouillé", icon: "bille" };
      const bubbles = state.bubbles || [
        { label: "Il a plu", plausible: true },
        { label: "Bassine renversée", plausible: true },
      ];
      g += `<rect x="24" y="40" width="154" height="126" rx="12" fill="#ECFDF5" stroke="#059669" stroke-width="2.6"/>`;
      g += badgeText(101, 56, photo.label || "Photo du réel", { bg: "#059669", border: "#047857", color: "#FFFFFF", size: 10 });
      g += miniIcon(photo.icon || "bille", 101, 104, { scale: 1.8 });
      g += `<text x="101" y="150" text-anchor="middle" font-family="${FONT}" font-size="11.5" font-weight="800" fill="#065F46">${esc(photo.fact)}</text>`;

      bubbles.slice(0, 3).forEach((b, idx) => {
        const by = 44 + idx * 42;
        g += `<rect x="196" y="${by}" width="180" height="34" rx="17" fill="#F5F3FF" stroke="#7C3AED" stroke-width="1.8" stroke-dasharray="5 3"/>`;
        g += `<text x="286" y="${by + 21}" text-anchor="middle" font-family="${FONT}" font-size="11.5" font-weight="800" fill="#5B21B6">💭 ${esc(b.label)}</text>`;
      });
      if (state.show_epistemic !== false) g += renderEpistemicBar(194, state.verdict_highlight);
    }
    return svgWrap(g, { label: state.title || "Photo du réel et histoires possibles" });
  }

  function renderPcCachettesVolets(state = {}) {
    const mode = state.mode || "two_spots";
    let g = "";
    if (state.title) g += badgeText(200, 18, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42", size: 11 });

    if (mode === "curtain") {
      const cov = Math.max(0, Math.min(100, Number(state.curtain_coverage ?? 50)));
      g += `<rect x="34" y="44" width="332" height="92" rx="12" fill="#FFFBEB" stroke="#92400E" stroke-width="2"/>`;
      g += `<line x1="44" y1="118" x2="356" y2="118" stroke="#B45309" stroke-width="4"/>`;
      if (state.object_visible) {
        g += miniIcon(state.object_icon || "gobelet", 104, 96, { scale: 1.5 });
      } else {
        g += `<text x="108" y="96" text-anchor="middle" font-family="${FONT}" font-size="11.5" font-weight="700" fill="#94A3B8">Partie visible vide</text>`;
      }
      if (cov > 0) {
        const cw = (324 * cov) / 100;
        const cx = 362 - cw;
        g += `<rect x="${cx.toFixed(1)}" y="46" width="${cw.toFixed(1)}" height="88" rx="8" fill="#6366F1" opacity="0.92" stroke="${state.highlight_hidden ? "#F59E0B" : "#3730A3"}" stroke-width="${state.highlight_hidden ? 3 : 2}"/>`;
        g += `<text x="${(cx + cw / 2).toFixed(1)}" y="96" text-anchor="middle" font-family="${FONT}" font-size="12" font-weight="800" fill="#FFFFFF">Linge / Volet ?</text>`;
      }
      if (state.actions && state.actions.length) {
        state.actions.slice(0, 2).forEach((act, idx) => {
          g += badgeText(118 + idx * 164, 156, act, { bg: "#EFF6FF", border: "#2563EB", color: "#1E40AF", size: 10.5 });
        });
      }
      g += renderEpistemicBar(194, state.verdict_highlight);
    } else {
      // "two_spots"
      if (state.single_object_badge !== false) {
        g += badgeText(200, 44, `1 seul objet (${state.object_name || "graine"}) · ne bouge pas`, { bg: "#FEF3C7", border: "#F59E0B", color: "#92400E", size: 10.5 });
      }
      const spots = state.spots || [
        { label: "Calebasse A", state: "open_empty" },
        { label: "Calebasse B", state: "closed" },
      ];
      spots.slice(0, 2).forEach((sp, idx) => {
        const cx = idx === 0 ? 116 : 284;
        if (sp.state === "closed") {
          g += `<path d="M${cx - 56},144 Q${cx},66 ${cx + 56},144 Z" fill="#D97706" stroke="#78350F" stroke-width="2.4"/>`;
          g += `<text x="${cx}" y="126" text-anchor="middle" font-family="${FONT}" font-size="18" font-weight="800" fill="#FFFBEB">?</text>`;
        } else {
          g += `<path d="M${cx - 56},88 Q${cx},66 ${cx + 56},88 Z" fill="#FDE68A" stroke="#92400E" stroke-width="1.8"/>`;
          g += `<rect x="${cx - 54}" y="96" width="108" height="48" rx="10" fill="#FFFFFF" stroke="#94A3B8" stroke-width="1.6" stroke-dasharray="4 3"/>`;
          if (sp.state === "open_found") {
            g += miniIcon(state.object_icon || "graine", cx, 120, { scale: 1.5 });
          } else {
            g += `<text x="${cx}" y="124" text-anchor="middle" font-family="${FONT}" font-size="11.5" font-weight="800" fill="#64748B">Vide ✓</text>`;
          }
        }
        g += `<text x="${cx}" y="162" text-anchor="middle" font-family="${FONT}" font-size="11" font-weight="800" fill="#1E293B">${esc(sp.label)}</text>`;
      });
      g += renderEpistemicBar(194, state.verdict_highlight);
    }
    return svgWrap(g, { label: state.title || "Cachettes et volets interactifs" });
  }

  function renderPcTemoinAcces(state = {}) {
    const mode = state.mode || "timeline";
    let g = "";
    if (state.title) g += badgeText(200, 18, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42", size: 11 });

    if (mode === "obstacle" || mode === "sides") {
      const ws = state.witnesses || [
        { name: "Sali", side: "left", can_see: true, color: "#2563EB" },
        { name: "Kofi", side: "right", can_see: false, color: "#059669" },
      ];
      g += `<rect x="24" y="42" width="352" height="148" rx="14" fill="#F8FAFC" stroke="#CBD5E1" stroke-width="1.5"/>`;
      // Objet au centre-gauche
      g += `<rect x="148" y="88" width="54" height="54" rx="10" fill="#FEF3C7" stroke="#D97706" stroke-width="2"/>`;
      g += miniIcon(state.target_icon || "mangue", 175, 115, { scale: 1.35 });
      // Mur opaque entre objet et témoin droit
      g += `<rect x="228" y="56" width="16" height="118" rx="4" fill="#475569" stroke="#0F172A" stroke-width="2"/>`;
      g += `<text x="236" y="185" text-anchor="middle" font-family="${FONT}" font-size="9.5" font-weight="800" fill="#334155">${esc(state.obstacle_label || "Mur opaque")}</text>`;
      g += childAvatar(76, 112, ws[0]?.name || "Sali", { color: ws[0]?.color || "#2563EB", active: Boolean(ws[0]?.can_see), scale: 1.1 });
      g += childAvatar(320, 112, ws[1]?.name || "Kofi", { color: ws[1]?.color || "#059669", active: Boolean(ws[1]?.can_see), scale: 1.1 });
      if (state.show_sight_lines !== false) {
        g += `<line x1="98" y1="108" x2="146" y2="112" stroke="#16A34A" stroke-width="2.4" stroke-dasharray="5 3"/>`;
        g += `<line x1="298" y1="108" x2="246" y2="108" stroke="#DC2626" stroke-width="2.4" stroke-dasharray="4 3"/>`;
        g += `<text x="256" y="102" font-family="${FONT}" font-size="13" font-weight="800" fill="#DC2626">✗</text>`;
      }
    } else {
      // "timeline" — 2 vignettes (Boîte ouverte / Boîte fermée)
      const panels = state.panels || [
        { step: 1, caption: "Boîte ouverte", witness: "Sali", box_open: true },
        { step: 2, caption: "Boîte fermée", witness: "Kofi", box_open: false },
      ];
      panels.slice(0, 2).forEach((p, idx) => {
        const x = idx === 0 ? 26 : 210;
        g += `<rect x="${x}" y="44" width="164" height="148" rx="12" fill="#FFFFFF" stroke="${p.box_open ? "#16A34A" : "#94A3B8"}" stroke-width="${p.box_open ? 2.4 : 1.6}"/>`;
        g += badgeText(x + 82, 60, `${p.step || idx + 1} · ${p.caption}`, { bg: p.box_open ? "#DCFCE7" : "#F1F5F9", border: p.box_open ? "#16A34A" : "#94A3B8", color: "#1E293B", size: 10 });
        g += childAvatar(x + 48, 122, p.witness, { color: idx === 0 ? "#2563EB" : "#059669", active: Boolean(p.box_open) });
        // Boîte ouverte ou fermée
        g += `<rect x="${x + 96}" y="114" width="48" height="36" rx="6" fill="#D97706" stroke="#78350F" stroke-width="1.8"/>`;
        if (p.box_open) {
          g += `<line x1="${x + 96}" y1="114" x2="${x + 84}" y2="92" stroke="#78350F" stroke-width="3"/>`;
          g += `<text x="${x + 120}" y="108" text-anchor="middle" font-family="${FONT}" font-size="12" font-weight="800" fill="#16A34A">👁</text>`;
        } else {
          g += `<rect x="${x + 93}" y="106" width="54" height="10" rx="3" fill="#92400E"/>`;
        }
      });
    }
    return svgWrap(g, { label: state.title || "Qui a pu voir ?" });
  }

  function renderPcEssaiComparateur(state = {}) {
    const mode = state.mode || "pairs";
    let g = "";
    if (state.title) g += badgeText(200, 18, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42", size: 11 });

    if (mode === "predict") {
      // Planche inclinée + fanion Mon idée verrouillé + constat réel
      g += `<line x1="36" y1="68" x2="146" y2="148" stroke="#B45309" stroke-width="5" stroke-linecap="round"/>`;
      g += `<line x1="146" y1="148" x2="366" y2="148" stroke="#64748B" stroke-width="4" stroke-linecap="round"/>`;
      g += `<circle cx="54" cy="68" r="10" fill="#2563EB" stroke="#1E3A8A" stroke-width="2"/>`;
      if (state.barrier) {
        g += `<rect x="228" y="116" width="10" height="34" rx="2" fill="#DC2626"/>`;
      }
      const pX = 160 + (Math.max(0, Math.min(100, Number(state.prediction_pos ?? 80))) * 1.9);
      const aX = 160 + (Math.max(0, Math.min(100, Number(state.actual_pos ?? 35))) * 1.9);
      // Fanion prévision verrouillé
      g += `<line x1="${pX.toFixed(1)}" y1="148" x2="${pX.toFixed(1)}" y2="96" stroke="#7C3AED" stroke-width="2.2"/>`;
      g += `<polygon points="${pX.toFixed(1)},96 ${(pX + 26).toFixed(1)},104 ${pX.toFixed(1)},112" fill="#7C3AED"/>`;
      g += badgeText(pX, 82, state.predictor || "Mon idée", { bg: "#F5F3FF", border: "#7C3AED", color: "#5B21B6", size: 10 });
      if (state.show_result !== false) {
        g += `<circle cx="${aX.toFixed(1)}" cy="138" r="10" fill="#16A34A" stroke="#14532D" stroke-width="2"/>`;
        g += badgeText(aX, 176, "Constat réel", { bg: "#DCFCE7", border: "#16A34A", color: "#166534", size: 10 });
      }
    } else if (mode === "scope") {
      g += `<rect x="24" y="44" width="164" height="138" rx="12" fill="#ECFDF5" stroke="#16A34A" stroke-width="2"/>`;
      g += badgeText(106, 62, "Résultat de la maquette", { bg: "#DCFCE7", border: "#16A34A", color: "#166534", size: 10 });
      g += miniIcon(state.tested_icon || "gobelet", 106, 114, { scale: 1.7 });
      g += `<text x="106" y="162" text-anchor="middle" font-family="${FONT}" font-size="11" font-weight="800" fill="#166534">${esc(state.tested_item || "Planche testée ici")}</text>`;

      const opts = state.scope_options || ["Ceci seulement", "Tous les endroits"];
      opts.slice(0, 2).forEach((o, idx) => {
        const y = 64 + idx * 62;
        const hl = o === state.highlight_scope;
        g += `<rect x="208" y="${y}" width="168" height="48" rx="12" fill="${hl ? "#FEF3C7" : "#FFFFFF"}" stroke="${hl ? "#D97706" : "#64748B"}" stroke-width="${hl ? 2.6 : 1.6}"/>`;
        g += `<text x="292" y="${y + 29}" text-anchor="middle" font-family="${FONT}" font-size="12.5" font-weight="800" fill="#1E293B">${esc(o)}</text>`;
      });
    } else {
      // "pairs" — 2 paires d'essais avec badges = / ≠
      const pairs = state.pairs || [
        { label: "Paire A (1 seul changement)", fair: true, badges: [{ name: "Pente", same: true }, { name: "Eau", same: true }, { name: "Planche", same: false }] },
        { label: "Paire B (2 changements)", fair: false, badges: [{ name: "Pente", same: true }, { name: "Eau", same: false }, { name: "Planche", same: false }] },
      ];
      pairs.slice(0, 2).forEach((pair, idx) => {
        const x = idx === 0 ? 22 : 206;
        const hl = Boolean(pair.fair) && state.show_badges !== false;
        g += `<rect x="${x}" y="42" width="172" height="156" rx="12" fill="${hl ? "#F0FDF4" : "#FFFFFF"}" stroke="${hl ? "#16A34A" : "#94A3B8"}" stroke-width="${hl ? 2.4 : 1.6}"/>`;
        g += `<text x="${x + 86}" y="62" text-anchor="middle" font-family="${FONT}" font-size="10.5" font-weight="800" fill="#1E293B">${esc(pair.label)}</text>`;
        (pair.badges || []).slice(0, 3).forEach((b, bi) => {
          const by = 82 + bi * 34;
          const bg = b.same ? "#EFF6FF" : "#FEF3C7";
          const bd = b.same ? "#3B82F6" : "#D97706";
          const fg = b.same ? "#1E40AF" : "#92400E";
          g += `<rect x="${x + 14}" y="${by}" width="144" height="26" rx="8" fill="${bg}" stroke="${bd}" stroke-width="1.4"/>`;
          g += `<text x="${x + 26}" y="${by + 17}" font-family="${FONT}" font-size="11" font-weight="800" fill="${fg}">${esc(b.name)}</text>`;
          g += `<text x="${x + 144}" y="${by + 17}" text-anchor="end" font-family="${FONT}" font-size="12" font-weight="800" fill="${fg}">${b.same ? "= pareil" : "≠ changé"}</text>`;
        });
      });
    }
    return svgWrap(g, { label: state.title || "Prévision et comparateur d’essais" });
  }

  function renderPcGoutVsEssai(state = {}) {
    let g = "";
    if (state.title) g += badgeText(200, 18, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42", size: 11 });

    // Zone gauche : Ce que chacun aime (visages neutres)
    const hlTaste = state.highlight_zone === "taste";
    g += `<rect x="22" y="38" width="170" height="162" rx="13" fill="#F5F3FF" stroke="${hlTaste ? "#7C3AED" : "#C4B5FD"}" stroke-width="${hlTaste ? 2.8 : 1.8}"/>`;
    g += badgeText(107, 54, "Ce que chacun aime", { bg: "#7C3AED", border: "#5B21B6", color: "#FFFFFF", size: 10 });
    const kids = state.children || [
      { name: "Awa", prefers: "Motif pois", color: "#DB2777" },
      { name: "Sami", prefers: "Motif rayures", color: "#2563EB" },
    ];
    kids.slice(0, 2).forEach((k, idx) => {
      const ky = 98 + idx * 54;
      g += childAvatar(54, ky, k.name, { color: k.color || "#2563EB", scale: 0.8 });
      g += `<rect x="82" y="${ky - 16}" width="98" height="28" rx="12" fill="#FFFFFF" stroke="#8B5CF6" stroke-width="1.4"/>`;
      g += `<text x="131" y="${ky + 2}" text-anchor="middle" font-family="${FONT}" font-size="10" font-weight="700" fill="#5B21B6">♥ ${esc(k.prefers)}</text>`;
    });

    // Zone droite : Ce que l'essai montre
    const hlTest = state.highlight_zone === "test";
    g += `<rect x="208" y="38" width="170" height="162" rx="13" fill="#FFFBEB" stroke="${hlTest ? "#D97706" : "#FCD34D"}" stroke-width="${hlTest ? 2.8 : 1.8}"/>`;
    g += badgeText(293, 54, state.test_label || "Ce que l’essai montre", { bg: "#D97706", border: "#92400E", color: "#FFFFFF", size: 10 });
    const objs = state.objects || [
      { label: "Couvercle pois", works: true, tested: true },
      { label: "Couvercle rayé", works: false, tested: true },
    ];
    objs.slice(0, 2).forEach((o, idx) => {
      const oy = 82 + idx * 54;
      const bg = !o.tested ? "#F8FAFC" : o.works ? "#DCFCE7" : "#FEE2E2";
      const bd = !o.tested ? "#94A3B8" : o.works ? "#16A34A" : "#DC2626";
      const mark = !o.tested ? "?" : o.works ? "✓ Tient" : "✗ Ne tient pas";
      g += `<rect x="220" y="${oy}" width="146" height="40" rx="10" fill="${bg}" stroke="${bd}" stroke-width="1.8"/>`;
      g += `<text x="232" y="${oy + 17}" font-family="${FONT}" font-size="10.5" font-weight="800" fill="#1E293B">${esc(o.label)}</text>`;
      g += `<text x="232" y="${oy + 33}" font-family="${FONT}" font-size="10.5" font-weight="800" fill="${bd}">${mark}</text>`;
    });
    return svgWrap(g, { label: state.title || "Goût personnel vs essai matériel" });
  }

  function renderPcSolutionsContraintes(state = {}) {
    const mode = state.mode || "dual_board";
    let g = "";
    if (state.title) g += badgeText(200, 18, state.title, { bg: "#EEF5F0", border: "#B7D8C4", color: "#1F5B42", size: 11 });

    if (mode === "multi_grid") {
      if (state.goal) g += badgeText(200, 44, `But : ${state.goal}`, { bg: "#EFF6FF", border: "#93C5FD", color: "#1E40AF", size: 10.5 });
      const sols = state.solutions || [
        { label: "Boîte fermée", detail: "Couvercle", valid: true, checked: true },
        { label: "Pochette fermée", detail: "Rabat", valid: true, checked: true },
        { label: "Boîte ouverte", detail: "Sans couvercle", valid: false, checked: false },
      ];
      const cw = 112;
      const gap = 12;
      const startX = 200 - (sols.length * cw + (sols.length - 1) * gap) / 2;
      sols.slice(0, 3).forEach((s, idx) => {
        const x = startX + idx * (cw + gap);
        g += `<rect x="${x.toFixed(1)}" y="68" width="${cw}" height="122" rx="12" fill="${s.checked ? "#DCFCE7" : "#FFFFFF"}" stroke="${s.checked ? "#16A34A" : "#94A3B8"}" stroke-width="${s.checked ? 2.4 : 1.6}"/>`;
        g += `<rect x="${(x + 12).toFixed(1)}" y="80" width="20" height="20" rx="5" fill="${s.checked ? "#16A34A" : "#FFFFFF"}" stroke="#475569" stroke-width="1.6"/>`;
        if (s.checked) g += `<text x="${(x + 22).toFixed(1)}" y="95" text-anchor="middle" font-family="${FONT}" font-size="13" font-weight="800" fill="#FFFFFF">✓</text>`;
        g += `<text x="${(x + cw / 2).toFixed(1)}" y="128" text-anchor="middle" font-family="${FONT}" font-size="11" font-weight="800" fill="#0F172A">${esc(s.label)}</text>`;
        g += badgeText(x + cw / 2, 162, s.detail || "", { bg: "#FEF3C7", border: "#F59E0B", color: "#92400E", size: 9.5 });
      });
    } else {
      // "dual_board" — 2 besoins indépendants ou enquête finale tambour / abris
      const needs = state.needs || [
        { label: "Besoin 1 : Au sec", ok: true },
        { label: "Besoin 2 : Passage libre", ok: true },
      ];
      needs.slice(0, 2).forEach((n, idx) => {
        const nx = idx === 0 ? 112 : 288;
        const bg = n.ok === true ? "#DCFCE7" : n.ok === false ? "#FEE2E2" : "#FEF3C7";
        const bd = n.ok === true ? "#16A34A" : n.ok === false ? "#DC2626" : "#D97706";
        const mark = n.ok === true ? "✓" : n.ok === false ? "✗" : "?";
        g += badgeText(nx, 44, `${mark} ${n.label}`, { bg, border: bd, color: "#1E293B", size: 10 });
      });

      const spots = state.spots || [
        { label: "Abri Rond", dry: true, tested: true, selected: true },
        { label: "Abri Triangle", dry: false, tested: true, selected: false },
      ];
      spots.slice(0, 2).forEach((sp, idx) => {
        const sx = idx === 0 ? 28 : 210;
        const fill = !sp.tested ? "#F8FAFC" : sp.dry ? "#ECFDF5" : "#FEF2F2";
        const stroke = sp.selected ? "#2563EB" : !sp.tested ? "#94A3B8" : sp.dry ? "#16A34A" : "#DC2626";
        g += `<rect x="${sx}" y="66" width="162" height="92" rx="12" fill="${fill}" stroke="${stroke}" stroke-width="${sp.selected ? 2.8 : 1.8}"/>`;
        g += `<text x="${sx + 81}" y="88" text-anchor="middle" font-family="${FONT}" font-size="11.5" font-weight="800" fill="#0F172A">${esc(sp.label)}</text>`;
        const status = !sp.tested ? "À vérifier ?" : sp.dry ? "Sol sec ✓" : "Gouttes 💧 ✗";
        g += `<text x="${sx + 81}" y="128" text-anchor="middle" font-family="${FONT}" font-size="13" font-weight="800" fill="${!sp.tested ? "#64748B" : sp.dry ? "#166534" : "#991B1B"}">${status}</text>`;
      });

      const btns = state.test_buttons || [
        { label: "🔊 Écouter la pluie", useful: false },
        { label: "👁 Voir les sols", useful: true, active: true },
      ];
      btns.slice(0, 2).forEach((b, idx) => {
        g += badgeText(112 + idx * 176, 186, b.label, {
          bg: b.active ? "#DBEAFE" : "#F1F5F9",
          border: b.active ? "#2563EB" : "#94A3B8",
          color: b.active ? "#1E40AF" : "#334155",
          size: 10.5,
        });
      });
    }
    return svgWrap(g, { label: state.title || "Solutions multiples et double contrainte" });
  }

  // Read only explicit times. A duration (e.g. "pendant 2 h") must never
  // become a second clock or reveal a time the child is asked to calculate.
  function clockReadings(scene) {
    const times = [];
    const time = /^(\d{1,2})\s*h(?:\s*(\d{1,2}))?(?=[\s.,]|$)/u;
    let prefix = scene.match(/^(?:(Début|Fin|Départ|Arrivée)(?: le lendemain)? à |(?:Atelier )?[Dd]e )/u);
    while (prefix && times.length < 2) {
      const stamp = scene.slice(prefix[0].length).match(time);
      if (!stamp || +stamp[1] > 23 || +stamp[2] > 59) return null;
      const label = prefix[1] || (times.length ? "Fin" : "Début");
      times.push({hour: +stamp[1], minutes: Number(stamp[2] || 0), caption: label + " à " + stamp[0]});
      scene = scene.slice(prefix[0].length + stamp[0].length);
      prefix = scene.match(/^[.,]?\s+(?:(Fin|Arrivée)(?: le lendemain)? )?à /u);
    }
    return times.length ? times : null;
  }

  // Only the visible material and prompt enter this renderer. In particular a
  // blank, hidden cell or missing factor must survive the preview unchanged.
  function renderPrimary(state) {
    const theme = {
      MATH: ["Mathématiques", "#155f67", "#e4f4f1"],
      READ: ["Lecture", "#50409c", "#efebfd"],
      CT: ["Pensée critique", "#92460f", "#ffefda"]
    };
    const [label, ink, wash] = theme[state.discipline] || ["Activité", "#16465f", "#eef5fb"];
    const scene = String(state.texte ?? ""), question = String(state.question ?? "");
    const type = (x,y,s,size=16,color="#192d42",bold=500,anchor="start") =>
      `<text x="${x}" y="${y}" text-anchor="${anchor}" font-family="${FONT}" font-size="${size}" font-weight="${bold}" fill="${color}">${esc(s)}</text>`;
    const rect = (x,y,w,h,fill,r=6,stroke="none") =>
      `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${r}" stroke="${stroke}" fill="${fill}"/>`;
    const dot = (x,y,r,fill) => `<circle cx="${x}" cy="${y}" r="${r}" fill="${fill}"/>`;
    const ctx = typeof document === "undefined" ? null : document.createElement("canvas").getContext("2d");
    const wrap = (s, size, weight) => {
      if (ctx) ctx.font = weight + " " + size + "px " + FONT;
      const measure = v => ctx ? ctx.measureText(v).width : Array.from(v).length * size * .65;
      const lines = [];
      for (const p of s.split(/\r?\n/)) {
        let row = "";
        for (const word of p.trim().split(/\s+/)) {
          const candidate = row ? row + " " + word : word;
          if (measure(candidate) <= 344) { row = candidate; continue; }
          if (row) lines.push(row);
          row = "";
          for (const c of word) {
            if (measure(row + c) > 344) { lines.push(row); row = ""; }
            row += c;
          }
        }
        lines.push(row);
      }
      return lines;
    };
    let y = 54;
    let body = rect(16,12,368,26,wash) + type(26,30,label,13,ink,800);
    let m, stimulus = scene, cards = [];
    if (state.discipline === "READ") {
      if ((m=scene.match(/^(.*◻.*)\n(.+   ·   .+)$/))) {
        stimulus=m[1]; cards=m[2].split("   ·   ");
      } else if (!scene.includes("\n") && scene.includes("   ·   ")) {
        stimulus=""; cards=scene.split("   ·   ").map(v=>v.replace(/^« (.*) »$/, "$1"));
      } else if ((m=scene.match(/^([\s\S]+)\n\nCartes · (.+)$/))) {
        stimulus=m[1]; cards=m[2].split(" · ");
      } else if ((m=scene.match(/^([\s\S]+)\n\nDeux bandes à comparer · « (.+?) » et « (.+) »\.$/))) {
        stimulus=m[1]; cards=m.slice(2);
      } else if ((m=scene.match(/^Fenêtre (.+?) · cartes (.+)\.$/))) {
        stimulus=m[1]; cards=m[2].split(" / ");
      } else if ((m=scene.match(/^Deux lignes silencieuses\. 1\. (.+?)\s+2\. (.+)\.$/))) {
        stimulus=m[1]+"\n"+m[2];
      } else if ((m=scene.match(/^Étiquettes silencieuses (.+)\.$/))) {
        stimulus=""; cards=m[1].split(" · ");
      } else if (scene.startsWith("Tuiles mobiles · ")) {
        stimulus=""; cards=[...scene.matchAll(/« (.*?) »/g)].map(t=>t[1]);
        if (!cards.length) stimulus=scene;
      } else if ((m=scene.match(/^(?:Bande muette|Phrase sans modèle sonore|Phrase lue seul) « (.+) »$/))) {
        stimulus=m[1];
      }
    }
    const large = stimulus.length <= 32;
    const size = large ? 23 : 16;
    for (const line of stimulus ? wrap(stimulus,size,large ? 700 : 500) : []) {
      y += size+7;
      body += type(large ? 200 : 24, y, line, size, "#182d41",large ? 700 : 500, large ? "middle" : "start");
    }
    y += 16;
    if(cards.length) {
      if (cards.length<=3 && cards.every(c=>c.length<=6)) {
        const width=352/cards.length;
        cards.forEach((v,i)=>{
          const x=24+i*width;
          body += rect(x+3,y,width-6,45,wash,8,ink)+type(x+width/2,y+29,v,18,ink,700,"middle");
        });
        y+=53;
      } else {
        for (const card of cards) {
          const lines=wrap(card,16,700);
          body+=rect(22,y,356,lines.length*22+16,wash,8,ink);
          lines.forEach((v,i)=>{body+=type(200,y+24+22*i,v,16,ink,700,"middle");});
          y+=lines.length*22+23;
        }
      }
    }
    // The lesson already has selectable text and accessible instructions.
    // Return only the existing illustration, when the public scene has one.
    if (state.diagramOnly) { body = ""; y = 14; }
    if (state.discipline === "MATH") {
      if ((m = scene.match(/^(Bande|Scores|Cartes) · ([\d□? •]+)$/))) {
        const nums = m[2].split(" • ");
        const dx = 352 / nums.length;
        if (nums.length <= 8 && nums.every(v => v.length * 9 < dx - 6)) {
          nums.forEach((v,i) => {
            body += rect(26+i*dx,y,dx-5,33,wash,5,ink) + type(24+(i+.5)*dx,y+22,v,15,ink,800,"middle");
          });
          y += 43;
        }
      } else if ((m=scene.match(/^Lots de (\d+) et (\d+) cartes/))) {
        const max=Math.max(+m[1],+m[2]);
        for(const value of m.slice(1)) {
          body += type(28,y+17,value,14,ink,700)+rect(100,y,268*value/max,22,ink,2);
          y+=30;
        }
        y+=7;
      } else if ((m=scene.match(/^Tableau des livres lus · groupe A (\d+), groupe B (\d+)/))) {
        ["A","B"].forEach((item,i)=>{
          const x=28+i*174;
          body += rect(x,y,169,64,wash)+type(x+84,y+22,"Groupe "+item,14,ink,600,"middle")+type(x+84,y+49,m[i+1],21,ink,800,"middle");
        });
        y+=76;
      } else if ((m=scene.match(/^Ruban posé de (\d+) cm à (\d+) cm/))) {
        const end=Math.ceil((+m[2]+1)/5)*5, dx=340/end;
        body += rect(30+m[1]*dx,y,(m[2]-m[1])*dx,13,ink,1) + rect(30,y+17,340,34,wash);
        for(let k=0;k<=end;k++) {
          body += rect(30+k*dx,y+17,1,k%5?7:13,ink,0);
          if(k%5===0) body+=type(30+k*dx,y+45,k,11,ink,600,"middle");
        }
        y+=62;
      } else if ((m=scene.match(/^(\d+) noix entre (\d+) amis à égalité/)) && +m[1]<=60 && +m[2]<=10) {
        for(let j=0;j<+m[1];j++) body+=dot(40+(j%15)*22,y+9+Math.floor(j/15)*17,5,ink);
        y+=Math.ceil(m[1]/15)*17+10;
        for(let j=0;j<+m[2];j++) body+=rect(26+j*(350/m[2]),y,350/m[2]-5,38,wash,10,ink);
        y+=50;
      } else if ((m=scene.match(/^Deux paniers contiennent (\d+) et (\d+) /)) && Math.max(+m[1],+m[2])<=18) {
        for (const n of m.slice(1)) {
          body+=type(48,y+17,n,15,ink,700,"end");
          for(let j=0;j<+n;j++)body+=rect(60+j*17,y,16,22,wash,2,ink);
          y+=31;
        }
      } else if ((m = scene.match(/^Deux bols contiennent (\d+) et (\d+) /) ||
                  scene.match(/^Deux paniers contiennent des .+?\. Il y en a (\d+) dans le premier et (\d+) dans le second\./)) && +m[1] <= 20 && +m[2] <= 20) {
        [Number(m[1]),Number(m[2])].forEach((n,k) => {
          const left = 25+k*180;
          body += rect(left,y,168,62,wash,15,ink);
          for(let j=0;j<Math.min(n,20);j++) body += dot(left+16+15*(j%10),y+19+23*Math.floor(j/10),5.5,ink);
        });
        y += 72;
      } else if ((m = scene.match(/^(\d+) rangées de (\d+) graines/)) && +m[1]<=10 && +m[2]<=10) {
        for (let i=0;i<+m[1];i++) {
          for (let j=0;j<+m[2];j++) body += dot(200+(j-(+m[2]-1)/2)*20,y+8,5,ink);
          y += 16;
        }
        y += 8;
      } else if ((m = scene.match(/Une bande en (\d+) cases égales dont (\d+) coloriée/)) && +m[1] > 0 && +m[1] <= 100) {
        const n = Math.min(Number(m[1]),100), w=344/n;
        for(let j=0;j<n;j++) body += rect(28+w*j,y,w,34,j<+m[2]?ink:"#fff",0,"#819d9a");
        y += 46;
      } else if ((m=scene.match(/^Diagramme des paniers .*lundi (\d+), mardi (\d+), mercredi (\d+)\./))) {
        const values=m.slice(1).map(Number), max=Math.max(...values), step=Math.min(17,155/max);
        const bottom=y+step*max;
        for(let j=0;j<=max;j++) {
          body+=rect(53,bottom-j*step,315,1,j?"#bbd1d2":ink,0);
          if(j%2===0) body+=type(46,bottom-j*step+4,j,11,ink,600,"end");
        }
        ["Lundi","Mardi","Mercredi"].forEach((day,i)=>{
          const h=step*values[i], center=103+i*105;
          body+=rect(center-20,bottom-h,40,h,ink,0)+type(center,bottom+19,day,14,ink,700,"middle");
        });
        y=bottom+34;
      } else if ((m=scene.match(/^À gauche, deux sacs de (\d+) et (\d+) kg\. Un seul sac à droite\. La balance est en équilibre\./) ||
                  scene.match(/^Un sac de (\d+) kg équilibre deux sacs dont un de (\d+) kg\./))) {
        // L'horizontalité n'est donnée que si elle est annoncée dans l'énoncé.
        const kg=n=>n+" kg";
        const pans=scene.startsWith("À gauche")?[[kg(m[1]),kg(m[2])],["?"]]:[[kg(m[1])],[kg(m[2]),"?"]];
        pans.forEach((blocks,i)=>{
          const mid=105+190*i;
          blocks.forEach((label,j)=>{
            const x=mid+71*(j-(blocks.length-1)/2);
            body+=rect(x-33,y,66,35,wash,9,ink)+type(x,y+23,label,14,ink,700,"middle");
          });
          body+=rect(mid-75,y+35,150,5,ink,2)+rect(mid-2,y+40,4,10,ink);
        });
        body+=rect(86,y+49,228,5,ink,2)+rect(196,y+54,8,20,ink,1)+rect(172,y+73,56,6,ink);
        y+=90;
      } else if ((m=scene.match(/^On (?:verse|remplit exactement une jarre vide de \d+ L avec) (\d+) seaux /)) && +m[1]<=12) {
        const cap=scene.match(/seaux pleins de (\d+) L/);
        for(let i=0;i<+m[1];i++) {
          const x=26+(i%6)*58, top=y+Math.floor(i/6)*58;
          body+='<path d="M'+x+' '+top+'h50l-5 42h-40z" fill="'+wash+'" stroke="'+ink+'"/>';
          body+=type(x+25,top+26,cap?cap[1]+" L":"?",14,ink,700,"middle");
        }
        y+=58*Math.ceil(+m[1]/6);
      } else if ((m=clockReadings(scene))) {
        const cy=y+71;
        m.forEach(({hour, minutes, caption}, index) => {
          const cx=m.length===1 ? 200 : 105+index*190;
          const xy=(t,r)=>[cx+r*Math.sin(t*2*Math.PI),cy-r*Math.cos(t*2*Math.PI)];
          body+=dot(cx,cy,69,ink)+dot(cx,cy,67,wash);
          for(let i=1;i<=60;i++) {
            const [a,b]=xy(i/60,63);
            body+=dot(a,b,i%5?0.7:1.8,ink);
            if(i%5===0) {
              const [x,z]=xy(i/60,51);
              body+=type(x,z+4,i/5,12,ink,600,"middle");
            }
          }
          for(const [v,len,stroke] of [[(hour+minutes/60)/12,32,5],[minutes/60,44,2]]) {
            const [a,b]=xy(v,len);
            body+='<line x1="'+cx+'" y1="'+cy+'" x2="'+a+'" y2="'+b+'" stroke="'+ink+'" stroke-width="'+stroke+'" stroke-linecap="round"/>';
          }
          body+=dot(cx,cy,3,ink);
          body+=type(cx,cy+86,caption,14,ink,700,"middle");
        });
        y+=172;
      } else if ((m = scene.match(/Une graduation vaut (\d+) livres.*A monte de (\d+) graduations et B de (\d+)/))) {
        const max = Math.max(+m[2],+m[3]), step = Math.min(14,116/max);
        const h = step*max;
        for (let j=0;j<=max;j++) body += rect(80,y+h-j*step,240,1,"#bccfce",0);
        ["A","B"].forEach((v,i)=>{
          body += rect(122+i*110,y+h-m[i+2]*step,48,m[i+2]*step,ink,0) + type(146+i*110,y+h+19,v,14,ink,800,"middle");
        });
        body += type(64,y+h+4,"0",12,ink);
        y += h+30;
      } else if (/^(Sur un quadrillage|Plan · colonne|Deux traits de \d+ et \d+ carreaux)/.test(scene)) {
        // Les contours peuvent partir dans chacun des quatre sens.
        // Laisser assez de cases sans révéler les dimensions par le cadre.
        const plan = scene.startsWith("Plan");
        const side = plan ? 25 : 18, pitch = 10, len = pitch*side, x = 200-len/2;
        for (let j=0;j<=side;j++) {
          const shade = j%5===0 ? "#82aeaf" : "#cde1df";
          body += rect(x+j*pitch,y,1,len+1,shade,0)+rect(x,y+j*pitch,len+1,1,shade,0);
        }
        if ((m=scene.match(/^Plan · colonne (\d+), ligne (\d+)/))) {
          body += dot(x+(+m[1]-.5)*pitch,y+len-(+m[2]-.5)*pitch,4,ink);
          for (const k of [1,5,10,15,20,25]) {
            body += type(x-6,y+len-(k-.5)*pitch+4,k,11,ink,600,"end");
            body += type(x+(k-.5)*pitch,y+len+14,k,11,ink,600,"middle");
          }
          if ((m=scene.match(/Arrivée en colonne (\d+), ligne (\d+)/))) {
            body += rect(x+(+m[1]-1)*pitch+1,y+len-(+m[2])*pitch+1,8,8,"#a54815",0);
          }
        } else if (scene.startsWith("Sur un quadrillage")) {
          body += dot(x+(scene.includes("cases à gauche")?len-pitch:pitch),y+(scene.includes("vers le bas")?pitch:len-pitch),4,ink);
        }
        y += len + 28;
      }
    } else if (state.discipline === "CT" && (scene.startsWith("Cartes du jeu") ||
               scene.includes("Étiquette de chaque objet") || scene.includes("Chaque objet a un seul point de couleur"))) {
      const suit={"soleil":"☀","cœur":"♥","fleur":"✿","losange":"◆","disque":"●","triangle":"▲","anneau":"○","carré":"■","croix":"✚","point":"•","lune":"☾","étoile":"★"};
      const paint={gris:"#bfc6cc",bleu:"#6eb0ed",noir:"#131c26",jaune:"#f9da59",vert:"#77c98a",orange:"#ffa44e",violet:"#b699ec",blanc:"#fff",rouge:"#ed6b6b",rose:"#f4adda"};
      const dots=scene.includes("Chaque objet a un seul point de couleur");
      const deck=dots ? [...scene.matchAll(/ · (\d+) ([a-z]+)/g)].map(([,id,color])=>["",id,"point",color])
                      : [...scene.matchAll(/(\d+) ([a-zœé]+) sur fond ([a-z]+)/g)];
      if(deck.length===4 && deck.every(m=>suit[m[2]] && paint[m[3]])) {
        deck.forEach(([,id,shape,color],i)=>{
          const x=26+i*88, fg=!dots&&color==="noir"?"white":"#142433";
          if(dots){
            body+=rect(x,y,81,80,"white",7,ink)+type(x+7,y+16,id,12,fg,700)+dot(x+40,y+36,16,fg)+dot(x+40,y+36,15,paint[color])+type(x+40,y+72,color,12,fg,700,"middle");
            return;
          }
          body+=rect(x,y,81,80,paint[color],7,ink)+type(x+7,y+16,id,12,fg,700)+type(x+40,y+49,suit[shape],31,fg,600,"middle")+type(x+40,y+72,color,12,fg,700,"middle");
        });
        y+=90;
        if(scene.includes("cinquième pièce est entièrement sous un tissu")) {
          body+=rect(26,y,345,32,"#334155")+type(198,y+22,"5 · sous le tissu",14,"white",700,"middle");
          y+=42;
        }
      }
    } else if (state.discipline === "CT" && (m=scene.match(/dans une des (\d+) enveloppes numérotées/)) && +m[1]<=15) {
      const n=+m[1], cols=Math.min(n,5);
      const opened=scene.match(/Enveloppes ouvertes et vides · ([^.]+)/);
      const shown=opened ? opened[1].match(/\d+/g) || [] : [];
      for(let i=0;i<n;i++){
        const x=25+(i%cols)*350/cols, w=350/cols-5, top=y+Math.floor(i/cols)*46;
        body+=rect(x,top,w,40,shown.includes(String(i+1))?"white":wash,4,ink);
        if(shown.includes(String(i+1)))body+=type(x+w/2,top+34,"vide",12,ink,500,"middle");
        else body+='<path d="M'+x+' '+(top+10)+'l'+(w/2)+' 25l'+(w/2)+' -25" stroke="'+ink+'" fill="none"/>';
        body+=type(x+w/2,top+18,i+1,16,ink,700,"middle");
      }
      y+=Math.ceil(n/cols)*46+5;
    } else if (state.discipline === "CT" && /^Exposition d[e’]/.test(scene)) {
      const stands = [...scene.matchAll(/n° (\d+) — (\d+) jetons pour (\d+) places/g)];
      if (stands.length > 1 && stands.every((v,i) => +v[1] === i+1)) {
        for (const [, id, cost, places] of stands) {
          body += rect(24,y,352,30,wash) + type(38,y+20,"N° "+id,14,ink,800);
          body += type(130,y+20,cost+" jetons",15) + type(264,y+20,places+" places",15);
          y += 35;
        }
        y += 4;
      } else {
        const options=[...scene.matchAll(/n° (\d+) — (abri|sans abri), (rampe|sans rampe), (près du banc|loin du banc)/g)];
        if(options.length===3) {
          for(const [,id,cover,ramp,bench] of options) {
            body+=rect(24,y,352,32,wash)+type(34,y+21,id,14,ink,800);
            body+=type(57,y+21,cover,14)+type(146,y+21,ramp,14)+type(249,y+21,bench,14);
            y+=38;
          }
        }
      }
    } else if (state.discipline === "CT" && /par case\. 1 /.test(scene)) {
      const cells = [...scene.matchAll(/(?:\. |· )(\d+) ([^·.]+)/g)];
      if (cells.length>1 && cells.every((v,i) => +v[1]===i+1 && v[2].length<19)) {
        const cols = cells.length<=4 ? 2 : 3;
        cells.forEach((v,i)=>{
          const x=24+(i%cols)*352/cols, top=y+Math.floor(i/cols)*50;
          const mark=v[2].trim(), hidden=/ferm|cach/.test(mark);
          body += rect(x,top,352/cols-4,46,hidden ? "#334155":wash);
          body += type(x+8,top+15,v[1],11,hidden?"white":ink,800);
          body += type(x+176/cols-2,top+33,hidden ? "?" : mark,14,hidden?"white":ink,700,"middle");
        });
        y += Math.ceil(cells.length/cols)*50+8;
      }
    }
    if (state.diagramOnly) return body ? svgWrap(body,{height:y+8,label:scene}) : "";
    const steps = wrap(question,16,700);
    body += rect(15,y,370,steps.length*23+20,wash,8);
    steps.forEach((line,j) => body += type(25,y+25+j*23,line,16,ink,700));
    y += steps.length*23+35;
    return svgWrap(body,{height:y,label:scene+" "+question});
  }

  // Routeur unifié : Maths (M01–M22) + Lecture (L01–L12) + Pensée critique (PC01–PC12)
  function renderTool(toolId, state = {}) {
    switch (toolId) {
      case "support_primaire": return renderPrimary(state);
      case "scene_spatiale": return renderSceneSpatiale(state);
      case "batonnets_cailloux": return renderBatonnetsCailloux(state);
      case "collections_bulles": return renderCollectionsBulles(state);
      case "feuille_a_points": return renderFeuilleAPoints(state);
      case "boite_de_5": return renderBoiteDe5(state);
      case "boite_de_10": return renderBoiteDe10(state);
      case "liaison_numerique": return renderLiaisonNumerique(state);
      case "droite_numerique":
      case "bande_numerique": return renderDroiteNumerique(state);
      case "grille_de_nombres": return renderGrilleDeNombres(state);
      case "fagots_dizaines":
      case "materiel_base_10": return renderFagotsDizaines(state);
      case "tableau_d_u": return renderTableauDU(state);
      case "diagramme_barres": return renderDiagrammeBarres(state);
      case "outils_specialises": return renderOutilSpecialise(state);
      case "partage_2_paniers":
      case "quadrillage":
      case "cartes_formes_solides":
      case "reglette_bandes":
      case "balance_comparaison":
      case "recipients":
      case "calendrier_semaine":
      case "monnaie_enfants":
        return renderOutilSpecialise(Object.assign({}, state, { subtool: toolId }));
      // Lecture CI (6 outils)
      case "livre_images": return renderLivreImages(state);
      case "frise_recit": return renderFriseRecit(state);
      case "bande_syllabes": return renderBandeSyllabes(state);
      case "cartes_lettres_sons": return renderCartesLettresSons(state);
      case "rail_fusion": return renderRailFusion(state);
      case "phrase_a_trous": return renderPhraseATrous(state);
      // Pensée critique CI (8 outils)
      case "pc_duo_preuve": return renderPcDuoPreuve(state);
      case "pc_tri_machine": return renderPcTriMachine(state);
      case "pc_fait_bulles": return renderPcFaitBulles(state);
      case "pc_cachettes_volets": return renderPcCachettesVolets(state);
      case "pc_temoin_acces": return renderPcTemoinAcces(state);
      case "pc_essai_comparateur": return renderPcEssaiComparateur(state);
      case "pc_gout_vs_essai": return renderPcGoutVsEssai(state);
      case "pc_solutions_contraintes": return renderPcSolutionsContraintes(state);
      default:
        return svgWrap(`<text x="200" y="114" text-anchor="middle" font-family="${FONT}" font-size="14" fill="#64748B">Outil inconnu : ${esc(toolId)}</text>`);
    }
  }

  // Presets de démonstration couvrant M01 + les 10 outils § 0.6 (M02–M22) pour la bibliothèque Meka Lab
  const PRESETS = {
    TOOL_M01_SPATIAL: {
      tool_id: "scene_spatiale",
      state: {
        layout: "surface",
        support_label: "Table",
        title: "M01 · Repérage spatial (sur / sous / à côté)",
        show_aplomb: true,
        items: [
          { x: 200, y: 88, label: "Banane 1", icon: "banane" },
          { x: 200, y: 162, label: "Banane 2", icon: "banane" },
          { x: 344, y: 166, label: "Banane 3", icon: "banane" },
        ],
      },
    },
    TOOL_M02_SORT: {
      tool_id: "collections_bulles",
      state: { mode: "sort", title: "M02 · Trier en deux familles" },
    },
    TOOL_M02_RHYTHM: {
      tool_id: "bande_numerique",
      state: { mode: "rhythm", title: "M02 · Continuer un rythme AB", cells: ["mangue", "banane", "mangue", "banane", "mangue", "?"] },
    },
    TOOL_M03_PAIRS: {
      tool_id: "collections_bulles",
      state: { mode: "pairs", title: "M03 · Correspondance 1-pour-1 (sans chiffres)", top: { object: "mangue", count: 5, stretched: false }, bottom: { object: "gobelet", count: 5, stretched: true }, links: 3 },
    },
    TOOL_M04_POINTS: {
      tool_id: "feuille_a_points",
      state: { title: "M04 · Subitisation (1 à 5)", cards: [{ count: 4 }, { count: 5 }] },
    },
    TOOL_M04_BOITE5: {
      tool_id: "boite_de_5",
      state: { title: "M04 · Boîte à 5", tokens_a: 3, highlight_empty: true },
    },
    TOOL_M05_BOITE10: {
      tool_id: "boite_de_10",
      state: { title: "M05 · Construire 8 avec le repère de 5", tokens_a: 8, highlight_5: true },
    },
    TOOL_M07_LIAISON: {
      tool_id: "liaison_numerique",
      state: { title: "M07 · Liaison numérique (tout en haut)", orientation: "top", whole: 8, part_a: 5, part_b: "?", show_pictos: true },
    },
    TOOL_M08_AMIS10: {
      tool_id: "boite_de_10",
      state: { title: "M08 ★ · Les amis du 10 (7 et ?)", tokens_a: 7, highlight_empty: true, caption: "Combien de cases vides ?" },
    },
    TOOL_M10_RETRAIT: {
      tool_id: "batonnets_cailloux",
      state: { title: "M10 · Soustraction par retrait (8 − 3)", object: "mangue", count: 8, crossed: 3 },
    },
    TOOL_M11_MANQUANT: {
      tool_id: "batonnets_cailloux",
      state: { title: "M11 · Partie cachée (3 + □ = 8)", object: "bille", total: 8, hidden: 5 },
    },
    TOOL_M12_PARTAGE: {
      tool_id: "partage_2_paniers",
      state: { title: "M12 · Partage équitable (7 = 3 + 3 + reste 1)", object: "mangue", left: 3, right: 3, remainder: 1 },
    },
    TOOL_M13_FAGOTS: {
      tool_id: "fagots_dizaines",
      state: { title: "M13 · Une dizaine et 4 unités (14)", tens: 1, ones: 4 },
    },
    TOOL_M15_PASSAGE10: {
      tool_id: "boite_de_10",
      state: { title: "M15 · Passage par 10 (8 + 5)", double: true, first_box: { tokens_a: 8 }, second_box: { tokens_b: 5 }, highlight_empty: true, caption: "Remplir la 1re boîte jusqu’à 10" },
    },
    TOOL_M16_DROITE: {
      tool_id: "droite_numerique",
      state: { title: "M16 · Soustraire en s’arrêtant sur 10 (13 − 5)", min: 5, max: 15, marker: 13, jumps: [{ from: 13, to: 10, label: "− 3" }, { from: 10, to: 8, label: "− 2" }] },
    },
    TOOL_M17_GRILLE: {
      tool_id: "grille_de_nombres",
      state: { title: "M17 · Grille 0–99 et case 100 (101 positions)", start_row: 6, end_row: 9, show_100: true, hidden: [70, 89, 100], highlight_col: 0 },
    },
    TOOL_M19_TABLEAU_DU: {
      tool_id: "tableau_d_u",
      state: { title: "M19 · Addition posée sans retenue (34 + 5)", a: 34, b: 5, operator: "+", result: "??", highlight_col: "u", with_fagots: true },
    },
    TOOL_M20_BARRES: {
      tool_id: "diagramme_barres",
      state: { title: "M20 · Diagramme en barres (comparaison)", structure: "compare", top: { label: "Awa", value: 11, color: "#2563EB" }, bottom: { label: "Sami", value: "?", color: "#059669" }, diff: 4 },
    },
    TOOL_M21_FORMES: {
      tool_id: "cartes_formes_solides",
      state: { title: "M21 · Formes pivotées et pavé droit", items: ["carre_pivote", "pave_droit", "triangle", "boule"] },
    },
    TOOL_M21_QUADRILLAGE: {
      tool_id: "quadrillage",
      state: { title: "M21 · Déplacements fléchés (zéro C2/B4)", cols: 4, rows: 4, start: [0, 3], target: [2, 1], arrows: ["→", "→", "↑", "↑"] },
    },
    TOOL_M22_MESURES: {
      tool_id: "balance_comparaison",
      state: { title: "M22 · Balance de comparaison", tilt: -1, left_object: "caillou", right_object: "banane" },
    },
    TOOL_M22_SEMAINE: {
      tool_id: "calendrier_semaine",
      state: { title: "M22 · Semaine audio non-lecteur", today: 2, target: 3 },
    },
    TOOL_M22_MONNAIE: {
      tool_id: "monnaie_enfants",
      state: { title: "M22 · Payer en petites monnaies (FCFA)", item: "mangue", price: 85, currency: "FCFA", coins: [50, 25, 10, 5] },
    },
    // Presets Lecture CI (L01–L12)
    TOOL_L01_LIVRE: {
      tool_id: "livre_images",
      state: { mode: "two_lines", title: "L01–L08 · Sens de lecture et retour à la ligne", lines: ["Lili a un fil.", "Toto a le bol."], show_return_arrow: true },
    },
    TOOL_L02_SYLLABES: {
      tool_id: "bande_syllabes",
      state: { mode: "syllables", title: "L02 · Jetons ronds par syllabe (ba-na-ne)", word: "banane", icon: "banane", tokens_placed: 3, syllable_labels: ["ba", "na", "ne"], show_arcs: true },
    },
    TOOL_L03_FRISE: {
      tool_id: "frise_recit",
      state: { title: "L03–L12 · Ordonner un récit et pointer la preuve", sentences: [{ text: "Mila coupe le melon.", proof: true }, { text: "Ali lave le bol." }], frames: [{ step: 1, label: "Mila coupe", icon: "mangue", highlight: true }, { step: 2, label: "Ali lave", icon: "gobelet" }] },
    },
    TOOL_L05_RAIL: {
      tool_id: "rail_fusion",
      state: { mode: "merge", title: "L05–L12 · Rail de fusion syllabique (l + a → la)", wagons: ["l", "a"], result: "la", show_arrow: true },
    },
    TOOL_L07_CLAVIER: {
      tool_id: "cartes_lettres_sons",
      state: { mode: "keyboard", title: "L06–L12 · Clavier restreint sans micro", audio_prompt: "bébé", typed: "bé", keys: ["a", "l", "t", "o", "p", "i", "b", "é"] },
    },
    TOOL_L10_PHRASE: {
      tool_id: "phrase_a_trous",
      state: { mode: "pronoun_bridge", title: "L10 · Suivre un pronom (Il / Elle)", sentences: ["Fati a un vélo.", "Elle lave le vélo."], portraits: [{ name: "Fati", color: "#DB2777", active: true }, { name: "Ali", color: "#2563EB" }], show_bridge: true },
    },
    // Presets Pensée critique CI (PC01–PC12)
    TOOL_PC01_DUO: {
      tool_id: "pc_duo_preuve",
      state: { mode: "align", title: "PC01–PC02 · Comparer sur butée commune", aligned: true, lengths: [160, 210], labels: ["Baguette A", "Baguette B"] },
    },
    TOOL_PC03_MACHINE: {
      tool_id: "pc_tri_machine",
      state: { mode: "machine", title: "PC03 · Machine à 1 seule règle secrète (3 objets-tests)" },
    },
    TOOL_PC04_BULLES: {
      tool_id: "pc_fait_bulles",
      state: { mode: "photo_bubbles", title: "PC04 · Photo du réel vs histoires possibles" },
    },
    TOOL_PC05_CACHETTES: {
      tool_id: "pc_cachettes_volets",
      state: { mode: "two_spots", title: "PC05–PC06 · Cachettes opaques et barre de doute", object_name: "graine", object_icon: "graine" },
    },
    TOOL_PC06_TEMOIN: {
      tool_id: "pc_temoin_acces",
      state: { mode: "obstacle", title: "PC06 · Qui a pu voir ? (obstacle opaque)" },
    },
    TOOL_PC08_ESSAIS: {
      tool_id: "pc_essai_comparateur",
      state: { mode: "pairs", title: "PC07–PC09 · Comparateur 1 changement vs 2 changements" },
    },
    TOOL_PC10_GOUT: {
      tool_id: "pc_gout_vs_essai",
      state: { title: "PC10 · Goût personnel vs essai matériel" },
    },
    TOOL_PC12_ENQUETE: {
      tool_id: "pc_solutions_contraintes",
      state: { mode: "dual_board", title: "PC11–PC12 · Double contrainte et enquête finale" },
    },
  };

  function renderPreset(key) {
    const preset = PRESETS[key];
    if (!preset) return null;
    return renderTool(preset.tool_id, preset.state);
  }

  global.MekalioToolsSvg = {
    miniIcon,
    renderTool,
    renderPreset,
    PRESETS,
  };
})(window);
