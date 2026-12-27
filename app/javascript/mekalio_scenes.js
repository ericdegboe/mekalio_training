// Rendu SVG fidèle des scènes pédagogiques M01 + moteurs paramétriques § 0.6 (M02–M22) — Mekalio (100 % hors-ligne)
(function (global) {
  const W = 400;
  const H = 220;

  function svgWrap(inner, height = H) {
    return `<svg viewBox="0 0 ${W} ${height}" width="100%" preserveAspectRatio="xMidYMid meet" class="scene-svg" role="img" aria-label="Illustration de l'exercice">
      <path d="M0 12 Q0 0 12 0 H${W - 12} Q${W} 0 ${W} 12 V${height} H0 Z" fill="#FFFDF7" stroke="#E6DEC8" stroke-width="1.5"/>
      ${inner}
    </svg>`;
  }

  // Petites icônes vectorielles reconnaissables à 6 ans + étiquette discrète sous l'objet
  function icon(type, x, y, opts = {}) {
    const s = opts.scale || 1;
    const label = opts.label !== undefined ? opts.label : "";
    const ly = opts.labelOffset !== undefined ? opts.labelOffset : 25 * s;
    let body = "";

    switch (type) {
      case "banane":
        body = `<path d="M-14,4 Q-4,14 14,-4 Q8,6 -6,6 Q-12,6 -14,4 Z" fill="#F4C430" stroke="#9C7500" stroke-width="1.6"/>
                <path d="M-15,3 L-12,1" stroke="#5C4400" stroke-width="2" stroke-linecap="round"/>`;
        break;
      case "mangue":
        body = `<ellipse cx="0" cy="0" rx="11" ry="8" transform="rotate(-18)" fill="#F39C12" stroke="#9A5B00" stroke-width="1.5"/>
                <ellipse cx="-3" cy="-2" rx="4" ry="2.5" transform="rotate(-18)" fill="#F8C471" opacity="0.7"/>
                <path d="M7,-7 Q12,-12 14,-7 Q10,-5 7,-7 Z" fill="#2E7D32"/>`;
        break;
      case "orange":
        body = `<circle cx="0" cy="0" r="10" fill="#FB8C00" stroke="#B25900" stroke-width="1.5"/>
                <circle cx="-3" cy="-3" r="2.2" fill="#FFE0B2" opacity="0.65"/>
                <path d="M0,-10 Q4,-15 8,-11 Q4,-8 0,-10 Z" fill="#2E7D32"/>`;
        break;
      case "ananas":
        body = `<ellipse cx="0" cy="3" rx="8.5" ry="10.5" fill="#E6A100" stroke="#8C5D00" stroke-width="1.4"/>
                <path d="M-5,-2 L5,8 M-5,8 L5,-2" stroke="#B37400" stroke-width="1"/>
                <path d="M0,-7 L-6,-15 L-1,-9 L0,-17 L2,-9 L6,-15 L0,-7 Z" fill="#2E7D32"/>`;
        break;
      case "bol":
        body = `<path d="M-14,-2 A14,12 0 0,0 14,-2 Z" fill="#C96A3B" stroke="#7E3B1B" stroke-width="1.6"/>
                <ellipse cx="0" cy="-2" rx="14" ry="3.5" fill="#E39368" stroke="#7E3B1B" stroke-width="1.4"/>`;
        break;
      case "calebasse":
        body = `<path d="M-15,-1 A15,13 0 0,0 15,-1 Z" fill="#D49B4B" stroke="#7D541C" stroke-width="1.6"/>
                <ellipse cx="0" cy="-1" rx="15" ry="4" fill="#F0C782" stroke="#7D541C" stroke-width="1.4"/>`;
        break;
      case "cahier":
        body = `<rect x="-11" y="-13" width="22" height="26" rx="2" fill="#3B82A6" stroke="#1F4F69" stroke-width="1.5"/>
                <line x1="-6" y1="-13" x2="-6" y2="13" stroke="#1F4F69" stroke-width="1.5"/>
                <rect x="-2" y="-6" width="9" height="5" rx="1" fill="#FFFDF7"/>`;
        break;
      case "livre":
        body = `<rect x="-12" y="-12" width="24" height="24" rx="2" fill="#6D4C41" stroke="#3E2723" stroke-width="1.5"/>
                <rect x="-8" y="-12" width="18" height="22" fill="#8D6E63"/>
                <line x1="-8" y1="-12" x2="-8" y2="12" stroke="#3E2723" stroke-width="1.6"/>`;
        break;
      case "craie":
        body = `<rect x="-13" y="-3.5" width="26" height="7" rx="2.5" fill="#FFFFFF" stroke="#8C99A6" stroke-width="1.5"/>
                <line x1="6" y1="-3.5" x2="6" y2="3.5" stroke="#D1D9E0" stroke-width="1"/>`;
        break;
      case "caillou":
        body = `<path d="M-11,2 Q-12,-7 -2,-9 Q9,-9 12,0 Q11,8 0,9 Q-9,9 -11,2 Z" fill="#8D99AE" stroke="#4A5568" stroke-width="1.5"/>
                <ellipse cx="-3" cy="-3" rx="3.5" ry="2" fill="#CBD5E1" opacity="0.6"/>`;
        break;
      case "capsule":
        body = `<circle cx="0" cy="0" r="9.5" fill="${opts.color || '#D94F3D'}" stroke="#6E1E14" stroke-width="1.6" stroke-dasharray="3,1.8"/>
                <circle cx="0" cy="0" r="6" fill="none" stroke="#FFF" stroke-width="1" opacity="0.7"/>`;
        break;
      case "batonnet":
        body = `<rect x="-15" y="-3" width="30" height="6" rx="3" transform="rotate(-12)" fill="#C68B59" stroke="#6E4726" stroke-width="1.4"/>`;
        break;
      case "gobelet":
      case "tasse":
        body = `<polygon points="-9,-10 9,-10 7,10 -7,10" fill="#4FA3A5" stroke="#255D5E" stroke-width="1.5"/>
                ${type === "tasse" ? `<path d="M8,-5 Q15,-5 14,1 Q13,6 7,5" fill="none" stroke="#255D5E" stroke-width="2"/>` : ""}`;
        break;
      case "gourde":
        body = `<rect x="-7" y="-8" width="14" height="19" rx="5" fill="#2E86AB" stroke="#17495E" stroke-width="1.5"/>
                <rect x="-3.5" y="-13" width="7" height="5" rx="1" fill="#E07A5F" stroke="#17495E" stroke-width="1.2"/>`;
        break;
      case "assiette":
        body = `<ellipse cx="0" cy="2" rx="15" ry="6" fill="#FFFFFF" stroke="#7A869A" stroke-width="1.6"/>
                <ellipse cx="0" cy="2" rx="9" ry="3.2" fill="none" stroke="#B0BAC9" stroke-width="1.2"/>`;
        break;
      case "panier":
        body = `<path d="M-13,-2 L13,-2 L10,11 L-10,11 Z" fill="#C98A4B" stroke="#7A4F23" stroke-width="1.5"/>
                <path d="M-9,-2 Q0,-14 9,-2" fill="none" stroke="#7A4F23" stroke-width="2"/>
                <line x1="-11" y1="4" x2="11" y2="4" stroke="#7A4F23" stroke-width="1"/>`;
        break;
      case "seau":
        body = `<polygon points="-11,-8 11,-8 8,11 -8,11" fill="#4A90E2" stroke="#1E4B80" stroke-width="1.5"/>
                <path d="M-10,-8 Q0,-17 10,-8" fill="none" stroke="#1E4B80" stroke-width="1.8"/>`;
        break;
      case "bassine":
        body = `<polygon points="-16,-5 16,-5 12,8 -12,8" fill="#E07A5F" stroke="#8C3B26" stroke-width="1.5"/>`;
        break;
      case "natte":
        body = `<rect x="-17" y="-6" width="34" height="12" rx="2" fill="#E9C46A" stroke="#9C7A26" stroke-width="1.5"/>
                <line x1="-17" y1="0" x2="17" y2="0" stroke="#C89F3C" stroke-width="1.2"/>
                <line x1="-6" y1="-6" x2="-6" y2="6" stroke="#C89F3C" stroke-width="1"/>
                <line x1="6" y1="-6" x2="6" y2="6" stroke="#C89F3C" stroke-width="1"/>`;
        break;
      case "sandale":
        body = `<ellipse cx="0" cy="2" rx="13" ry="5.5" fill="#7F5539" stroke="#432818" stroke-width="1.5"/>
                <path d="M-6,1 Q0,-7 7,1" fill="none" stroke="#DDB892" stroke-width="2.2"/>`;
        break;
      case "chapeau":
        body = `<ellipse cx="0" cy="5" rx="16" ry="4.5" fill="#D4A373" stroke="#7F5539" stroke-width="1.5"/>
                <path d="M-9,4 Q-8,-9 0,-9 Q8,-9 9,4 Z" fill="#E9C46A" stroke="#7F5539" stroke-width="1.5"/>`;
        break;
      case "ballon":
        body = `<circle cx="0" cy="0" r="10.5" fill="#E63946" stroke="#781B22" stroke-width="1.5"/>
                <path d="M-9,-4 Q0,2 9,-4 M-9,4 Q0,-2 9,4" fill="none" stroke="#FFF" stroke-width="1.2"/>`;
        break;
      case "cuillere":
        body = `<ellipse cx="-8" cy="0" rx="5.5" ry="3.8" fill="#CBD5E1" stroke="#475569" stroke-width="1.4"/>
                <line x1="-2.5" y1="0" x2="13" y2="0" stroke="#475569" stroke-width="2.4" stroke-linecap="round"/>`;
        break;
      case "graine":
        body = `<ellipse cx="0" cy="0" rx="6.5" ry="4.5" transform="rotate(-20)" fill="#5C4033" stroke="#2D1E17" stroke-width="1.4"/>
                <ellipse cx="-1.5" cy="-1" rx="2" ry="1" fill="#A68A7B"/>`;
        break;
      case "plume":
        body = `<path d="M-12,8 Q-4,-10 12,-9 Q6,4 -12,8 Z" fill="#F4A261" stroke="#9C4A1A" stroke-width="1.4"/>
                <line x1="-14" y1="10" x2="9" y2="-6" stroke="#6E3513" stroke-width="1.3"/>`;
        break;
      case "cle":
        body = `<circle cx="-7" cy="0" r="5" fill="none" stroke="#B07D18" stroke-width="2.4"/>
                <line x1="-2" y1="0" x2="13" y2="0" stroke="#B07D18" stroke-width="2.4" stroke-linecap="round"/>
                <line x1="8" y1="0" x2="8" y2="5" stroke="#B07D18" stroke-width="2.2"/>
                <line x1="12" y1="0" x2="12" y2="4" stroke="#B07D18" stroke-width="2.2"/>`;
        break;
      case "drapeau":
        body = `<line x1="-11" y1="-12" x2="-11" y2="12" stroke="#5C4033" stroke-width="2.2" stroke-linecap="round"/>
                <rect x="-10" y="-11" width="22" height="14" rx="1" fill="#2A9D8F" stroke="#1B5E55" stroke-width="1.2"/>
                <rect x="-2" y="-11" width="14" height="7" fill="#E9C46A"/>
                <rect x="-2" y="-4" width="14" height="7" fill="#E76F51"/>`;
        break;
      case "lampe":
        body = `<line x1="0" y1="-26" x2="0" y2="-9" stroke="#555" stroke-width="1.8"/>
                <path d="M-12,3 L-6,-9 L6,-9 L12,3 Z" fill="#F4C430" stroke="#8C6B00" stroke-width="1.5"/>
                <circle cx="0" cy="5" r="3.5" fill="#FFF3B0" stroke="#C9A200" stroke-width="1"/>`;
        break;
      case "oiseau":
        body = `<ellipse cx="0" cy="0" rx="10" ry="6.5" fill="#457B9D" stroke="#1D3557" stroke-width="1.4"/>
                <circle cx="8" cy="-4" r="4.5" fill="#457B9D" stroke="#1D3557" stroke-width="1.4"/>
                <polygon points="12,-4 17,-2.5 12,-1" fill="#F4A261"/>
                <path d="M-6,-2 Q0,-12 6,-2" fill="#A8DADC" stroke="#1D3557" stroke-width="1.2"/>`;
        break;
      case "arbre":
        body = `<rect x="-5" y="0" width="10" height="22" fill="#7F5539" stroke="#432818" stroke-width="1.4"/>
                <circle cx="0" cy="-10" r="17" fill="#40916C" stroke="#1B4332" stroke-width="1.5"/>
                <circle cx="-11" cy="-4" r="10" fill="#52B788" stroke="#1B4332" stroke-width="1.2"/>
                <circle cx="11" cy="-4" r="10" fill="#52B788" stroke="#1B4332" stroke-width="1.2"/>`;
        break;
      case "puits":
        body = `<rect x="-14" y="-2" width="28" height="16" rx="2" fill="#9E9E9E" stroke="#4A4A4A" stroke-width="1.5"/>
                <line x1="-11" y1="-2" x2="-11" y2="-18" stroke="#6D4C41" stroke-width="2.2"/>
                <line x1="11" y1="-2" x2="11" y2="-18" stroke="#6D4C41" stroke-width="2.2"/>
                <polygon points="-16,-16 0,-26 16,-16" fill="#C96A3B" stroke="#6E3317" stroke-width="1.5"/>`;
        break;
      case "maison":
        body = `<rect x="-15" y="-4" width="30" height="20" fill="#F4E3C1" stroke="#7F5539" stroke-width="1.5"/>
                <polygon points="-19,-4 0,-19 19,-4" fill="#C96A3B" stroke="#6E3317" stroke-width="1.5"/>
                <rect x="-4" y="4" width="8" height="12" fill="#7F5539"/>`;
        break;
      case "enfant": {
        const dir = opts.dir === "left" ? -1 : 1;
        const shirt = opts.color || "#2A9D8F";
        body = `<g transform="scale(${dir},1)">
          <circle cx="0" cy="-14" r="7.5" fill="#6F4329" stroke="#3D2214" stroke-width="1.3"/>
          <circle cx="3" cy="-15" r="1.2" fill="#FFF"/>
          <path d="M5,-12 L8,-12" stroke="#3D2214" stroke-width="1.2"/>
          <rect x="-6" y="-6" width="12" height="15" rx="3" fill="${shirt}" stroke="#1E3A34" stroke-width="1.3"/>
          <line x1="-3" y1="9" x2="-6" y2="20" stroke="#3D2214" stroke-width="2.4" stroke-linecap="round"/>
          <line x1="3" y1="9" x2="7" y2="20" stroke="#3D2214" stroke-width="2.4" stroke-linecap="round"/>
          <line x1="2" y1="-2" x2="10" y2="3" stroke="#6F4329" stroke-width="2.2" stroke-linecap="round"/>
        </g>`;
        break;
      }
      default:
        body = `<circle cx="0" cy="0" r="9" fill="#888"/>`;
    }

    const lbl = label
      ? `<text x="0" y="${ly}" text-anchor="middle" font-weight="600" fill="#3D362B" stroke="#FFFDF7" stroke-width="2" paint-order="stroke">${label}</text>`
      : "";
    return `<g transform="translate(${x},${y})"><g transform="scale(${s})">${body}</g>${lbl}</g>`;
  }

  function tableShape(x, y, w, h) {
    return `<g>
      <rect x="${x - w / 2}" y="${y}" width="${w}" height="10" rx="2" fill="#B07D4F" stroke="#5C3D21" stroke-width="1.6"/>
      <rect x="${x - w / 2 + 8}" y="${y + 10}" width="8" height="${h}" fill="#8C5E35" stroke="#5C3D21" stroke-width="1.5"/>
      <rect x="${x + w / 2 - 16}" y="${y + 10}" width="8" height="${h}" fill="#8C5E35" stroke="#5C3D21" stroke-width="1.5"/>
    </g>`;
  }

  function chairShape(x, y) {
    return `<g>
      <rect x="${x - 30}" y="${y - 44}" width="8" height="44" rx="2" fill="#8C5E35" stroke="#5C3D21" stroke-width="1.5"/>
      <rect x="${x - 30}" y="${y}" width="62" height="9" rx="2" fill="#B07D4F" stroke="#5C3D21" stroke-width="1.5"/>
      <rect x="${x - 26}" y="${y + 9}" width="7" height="40" fill="#8C5E35" stroke="#5C3D21" stroke-width="1.4"/>
      <rect x="${x + 21}" y="${y + 9}" width="7" height="40" fill="#8C5E35" stroke="#5C3D21" stroke-width="1.4"/>
    </g>`;
  }

  function groundLine(y = 175) {
    return `<line x1="16" y1="${y}" x2="${W - 16}" y2="${y}" stroke="#D6CCB5" stroke-width="1.5"/>`;
  }

  function centerMarker() {
    return `<line x1="${W / 2}" y1="14" x2="${W / 2}" y2="${H - 14}" stroke="#B55233" stroke-width="1" stroke-dasharray="4,4" opacity="0.82"/>
            <text x="${W / 2}" y="24" text-anchor="middle" fill="#B55233" font-weight="600" stroke="#FFFDF7" stroke-width="2" paint-order="stroke">centre de l’image</text>`;
  }

  function arrowStrip(sceneId, items) {
    const markerId = `arrow-${sceneId}`;
    const startX = 46;
    const step = 100;
    let out = `
      <defs><marker id="${markerId}" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="6" markerHeight="6" orient="auto-start-reverse">
        <path d="M 0 1 L 10 5 L 0 9 z" fill="#1F6F54"/>
      </marker></defs>
      <text x="26" y="42" font-weight="700" fill="#1F6F54">Départ</text>
      <line x1="76" y1="38" x2="365" y2="38" stroke="#1F6F54" stroke-width="2.5" marker-end="url(#${markerId})"/>
      <rect x="20" y="66" width="360" height="114" rx="10" fill="#F8F3E6" stroke="#D8CEB8" stroke-width="1.5"/>
    `;
    items.forEach((it, idx) => {
      const cx = startX + idx * step + 18;
      if (idx > 0) {
        out += `<line x1="${cx - 50}" y1="66" x2="${cx - 50}" y2="180" stroke="#958671" stroke-width="1.3"/>`;
      }
      out += icon(it.type, cx, 116, { label: it.label, scale: 1.15, labelOffset: 36 });
    });
    return svgWrap(out);
  }

  function renderScene(sceneId, { imageOnly = false } = {}) {
    switch (sceneId) {
      case "ENT_01a":
        return svgWrap(
          groundLine(176) +
          tableShape(185, 114, 130, 62) +
          icon("banane", 185, 102, { label: "Banane 1", labelOffset: -16 }) +
          icon("banane", 185, 162, { label: "Banane 2", labelOffset: 24 }) +
          icon("banane", 322, 162, { label: "Banane 3", labelOffset: 24 })
        );

      case "ENT_07a":
        return svgWrap(
          groundLine(180) +
          `<line x1="16" y1="16" x2="384" y2="16" stroke="#C5BAA3" stroke-width="2"/>` +
          tableShape(215, 118, 132, 62) +
          icon("lampe", 215, 58) +
          `<text x="236" y="62" font-weight="600" fill="#3D362B">Lampe</text>` +
          icon("assiette", 215, 110, { label: "Assiette", labelOffset: -14 }) +
          icon("panier", 215, 162, { label: "Panier", labelOffset: 24 }) +
          `<line x1="56" y1="180" x2="68" y2="96" stroke="#8C5E35" stroke-width="3"/>
           <rect x="46" y="168" width="20" height="12" rx="2" fill="#D4A373" stroke="#7F5539" stroke-width="1.4"/>
           <text x="58" y="196" text-anchor="middle" font-weight="600" fill="#3D362B">Balai</text>`
        );

      case "ENT_04a_trait":
        return svgWrap(
          `<circle cx="205" cy="108" r="66" fill="#F2F7F4" stroke="#1F6F54" stroke-width="3.2"/>
           <text x="205" y="213" text-anchor="middle" fill="#5E5648">Zone dedans · Trait (bord) · Zone dehors</text>` +
          icon("caillou", 76, 160, { label: "Départ", scale: 1.15 }) +
          `<path d="M90,152 Q115,140 135,126" fill="none" stroke="#C96A3B" stroke-width="2" stroke-dasharray="4,3"/>` +
          icon("caillou", 140, 120, { label: "Sur le trait !", scale: 1.0, labelOffset: -16 })
        );

      case "ENT_04c":
        return svgWrap(
          centerMarker() +
          `<circle cx="305" cy="72" r="52" fill="#F2F7F4" stroke="#1F6F54" stroke-width="3"/>` +
          icon("batonnet", 76, 164, { label: "Bâtonnet", scale: 1.25 })
        );

      case "ENT_05b":
        return svgWrap(
          groundLine(176) +
          `<defs><marker id="arrL" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="6" markerHeight="6" orient="auto">
            <path d="M 0 1 L 10 5 L 0 9 z" fill="#C96A3B"/>
          </marker></defs>` +
          `<line x1="340" y1="34" x2="115" y2="34" stroke="#C96A3B" stroke-width="2.4" marker-end="url(#arrL)"/>
           <text x="228" y="24" text-anchor="middle" font-weight="700" fill="#994A27">Sens de marche → vers la maison</text>` +
          icon("maison", 56, 152, { label: "Maison", scale: 1.25, labelOffset: 34 }) +
          icon("enfant", 155, 148, { dir: "left", color: "#2A9D8F", label: "Moussa", labelOffset: 34 }) +
          icon("enfant", 242, 148, { dir: "left", color: "#E76F51", label: "Koffi", labelOffset: 34 }) +
          icon("enfant", 328, 148, { dir: "left", color: "#457B9D", label: "Awa", labelOffset: 34 })
        );

      case "ENT_08bc":
        return svgWrap(
          groundLine(176) +
          icon("puits", 46, 152, { label: "Puits", scale: 1.15, labelOffset: 34 }) +
          icon("seau", 112, 156, { label: "Seau", labelOffset: 26 }) +
          icon("natte", 200, 160, { label: "Natte", labelOffset: 22 }) +
          icon("bassine", 282, 158, { label: "Bassine", labelOffset: 24 }) +
          icon("arbre", 352, 144, { label: "Baobab", scale: 1.15, labelOffset: 42 })
        );

      case "ENT_09b":
        return svgWrap(
          groundLine(158) +
          centerMarker() +
          icon("bol", 40, 134, { label: "Bol", labelOffset: 28 }) +
          icon("craie", 88, 136, { label: "Craie", labelOffset: 26 }) +
          icon("cahier", 136, 132, { label: "Cahier", labelOffset: 30 }) +
          icon("mangue", 200, 134, { label: "Mangue", scale: 1.15, labelOffset: 28 }) +
          icon("gobelet", 328, 132, { label: "Gobelet", labelOffset: 30 })
        );

      case "ENT_11c":
        return arrowStrip(sceneId, [
          { type: "caillou", label: "Caillou" },
          { type: "capsule", label: "Capsule" },
          { type: "batonnet", label: "Bâtonnet" },
          { type: "mangue", label: "Mangue" },
        ]);

      case "ENT_15b":
        return svgWrap(
          groundLine(162) +
          icon("chapeau", 44, 136, { label: "Chapeau", scale: 0.95, labelOffset: 28 }) +
          icon("mangue", 210, 138, { label: "Mangue", labelOffset: 26 }) +
          `<text x="286" y="106" text-anchor="middle" font-weight="700" fill="#1F6F54">repère</text>` +
          icon("bol", 286, 136, { label: "Bol", labelOffset: 28 }) +
          icon("banane", 358, 138, { label: "Banane", labelOffset: 26 })
        );

      case "ENT_16a": {
        const gx = 105, gy = 26, cw = 64, ch = 56;
        let g = `<rect x="${gx}" y="${gy}" width="${cw * 3}" height="${ch * 3}" fill="#FBF8F0" stroke="#5C4A33" stroke-width="2"/>`;
        for (let i = 1; i < 3; i++) {
          g += `<line x1="${gx + i * cw}" y1="${gy}" x2="${gx + i * cw}" y2="${gy + ch * 3}" stroke="#958671" stroke-width="1.5"/>`;
          g += `<line x1="${gx}" y1="${gy + i * ch}" x2="${gx + cw * 3}" y2="${gy + i * ch}" stroke="#958671" stroke-width="1.5"/>`;
        }
        g += icon("mangue", gx + cw * 0.5, gy + ch * 0.45, { label: "Mangue", scale: 0.9, labelOffset: 20 });
        g += icon("bol", gx + cw * 2.5, gy + ch * 0.45, { label: "Bol", scale: 0.9, labelOffset: 20 });
        g += icon("caillou", gx + cw * 0.5, gy + ch * 2.45, { label: "Caillou", scale: 0.9, labelOffset: 20 });
        g += icon("craie", gx + cw * 2.5, gy + ch * 2.45, { label: "Craie", scale: 0.9, labelOffset: 20 });
        return svgWrap(g);
      }

      case "ENT_17b":
        return svgWrap(
          `<rect x="34" y="96" width="332" height="9" rx="2" fill="#B07D4F" stroke="#5C3D21" stroke-width="1.5"/>
           <rect x="34" y="182" width="332" height="9" rx="2" fill="#B07D4F" stroke="#5C3D21" stroke-width="1.5"/>
           <text x="20" y="64" font-weight="700" fill="#1F6F54">HAUT</text>
           <text x="20" y="150" font-weight="700" fill="#7F5539">BAS</text>` +
          icon("orange", 90, 74, { label: "Orange", scale: 0.95, labelOffset: 20 }) +
          icon("bol", 168, 76, { label: "Bol", scale: 0.95, labelOffset: 18 }) +
          icon("mangue", 246, 74, { label: "Mangue", scale: 0.95, labelOffset: 20 }) +
          icon("cahier", 322, 72, { label: "Cahier", scale: 0.85, labelOffset: 22 }) +
          icon("bol", 90, 162, { label: "Bol", scale: 0.95, labelOffset: 18 }) +
          icon("banane", 168, 162, { label: "Banane", scale: 0.95, labelOffset: 18 }) +
          icon("cahier", 246, 158, { label: "Cahier", scale: 0.85, labelOffset: 22 }) +
          icon("ananas", 322, 160, { label: "Ananas", scale: 0.9, labelOffset: 20 })
        );

      case "ENT_17a_awa_sami":
        return svgWrap(
          `<circle cx="116" cy="96" r="54" fill="#F2F7F4" stroke="#1F6F54" stroke-width="2.8"/>
           <text x="116" y="28" text-anchor="middle" font-weight="700" fill="#5E5648">Cercle de gauche</text>
           <circle cx="284" cy="96" r="54" fill="#F2F7F4" stroke="#1F6F54" stroke-width="2.8"/>
           <text x="284" y="28" text-anchor="middle" font-weight="700" fill="#5E5648">Cercle de droite</text>` +
          icon("caillou", 116, 102, { label: "Awa", scale: 0.95, labelOffset: -16 }) +
          icon("caillou", 230, 102, { label: "Sami", scale: 0.95, labelOffset: -16 }),
          160
        ) + (imageOnly ? "" : `<p class="scene-caption"><strong>Awa : dedans (cercle de gauche) · Sami : sur le trait (cercle de droite)</strong><br>Position de départ du caillou : en bas au milieu</p>`);

      // ===== BILAN A (11 items) =====
      case "BIL_A_01":
        return svgWrap(
          groundLine(178) +
          chairShape(180, 128) +
          icon("livre", 180, 112, { label: "Livre", scale: 0.9, labelOffset: -18 }) +
          icon("ballon", 180, 164, { label: "Ballon", scale: 0.95, labelOffset: 22 }) +
          icon("gourde", 304, 160, { label: "Gourde", labelOffset: 26 })
        );

      case "BIL_A_02":
        return svgWrap(
          centerMarker() +
          `<circle cx="306" cy="144" r="54" fill="#F2F7F4" stroke="#1F6F54" stroke-width="3"/>` +
          icon("caillou", 76, 56, { label: "Caillou", scale: 1.2 })
        );

      case "BIL_A_03":
        return svgWrap(
          groundLine(164) +
          centerMarker() +
          icon("sandale", 36, 138, { label: "Sandale", scale: 0.85, labelOffset: 24 }) +
          icon("bol", 82, 136, { label: "Bol", scale: 0.85, labelOffset: -18 }) +
          icon("banane", 122, 138, { label: "Banane", scale: 0.85, labelOffset: 24 }) +
          icon("cahier", 162, 134, { label: "Cahier", scale: 0.8, labelOffset: -20 }) +
          icon("gourde", 208, 134, { label: "Gourde", scale: 0.85, labelOffset: 28 }) +
          icon("chapeau", 344, 136, { label: "Chapeau", scale: 0.85, labelOffset: 26 })
        );

      case "BIL_A_04":
        return svgWrap(
          groundLine(176) +
          icon("arbre", 48, 144, { label: "Arbre", scale: 1.15, labelOffset: 42 }) +
          icon("seau", 118, 156, { label: "Seau", labelOffset: 26 }) +
          icon("natte", 224, 160, { label: "Natte", labelOffset: 22 }) +
          icon("calebasse", 346, 156, { label: "Calebasse", labelOffset: 26 })
        );

      case "BIL_A_05":
        return svgWrap(
          groundLine(176) +
          `<defs><marker id="arrL2" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="6" markerHeight="6" orient="auto">
            <path d="M 0 1 L 10 5 L 0 9 z" fill="#C96A3B"/>
          </marker></defs>` +
          `<line x1="340" y1="34" x2="115" y2="34" stroke="#C96A3B" stroke-width="2.4" marker-end="url(#arrL2)"/>
           <text x="228" y="24" text-anchor="middle" font-weight="700" fill="#994A27">Sens de marche → vers la maison</text>` +
          icon("maison", 54, 152, { label: "Maison", scale: 1.2, labelOffset: 34 }) +
          icon("enfant", 152, 148, { dir: "left", color: "#2A9D8F", label: "Awa", labelOffset: 34 }) +
          icon("enfant", 238, 148, { dir: "left", color: "#E76F51", label: "Moussa", labelOffset: 34 }) +
          icon("enfant", 326, 148, { dir: "left", color: "#457B9D", label: "Fatou", labelOffset: 34 })
        );

      case "BIL_A_06":
        return svgWrap(
          groundLine(184) +
          `<rect x="142" y="118" width="116" height="44" rx="4" fill="#9C6644" stroke="#582F0E" stroke-width="1.8"/>
           <line x1="142" y1="132" x2="258" y2="132" stroke="#582F0E" stroke-width="1.4"/>
           <rect x="193" y="128" width="14" height="10" rx="1" fill="#E9C46A" stroke="#582F0E" stroke-width="1.2"/>
           <rect x="150" y="162" width="10" height="22" fill="#7F4F24"/>
           <rect x="240" y="162" width="10" height="22" fill="#7F4F24"/>
           <text x="294" y="144" font-weight="600" fill="#582F0E">Malle</text>` +
          icon("drapeau", 200, 48, { label: "Drapeau", scale: 1.15, labelOffset: 24 }) +
          icon("chapeau", 200, 108, { label: "Chapeau", scale: 0.95, labelOffset: -14 }) +
          icon("sandale", 200, 174, { label: "Sandale", scale: 0.95, labelOffset: 18 })
        );

      case "BIL_A_07": {
        const gx = 105, gy = 26, cw = 64, ch = 56;
        let g = `<rect x="${gx}" y="${gy}" width="${cw * 3}" height="${ch * 3}" fill="#FBF8F0" stroke="#5C4A33" stroke-width="2"/>`;
        for (let i = 1; i < 3; i++) {
          g += `<line x1="${gx + i * cw}" y1="${gy}" x2="${gx + i * cw}" y2="${gy + ch * 3}" stroke="#958671" stroke-width="1.5"/>`;
          g += `<line x1="${gx}" y1="${gy + i * ch}" x2="${gx + cw * 3}" y2="${gy + i * ch}" stroke="#958671" stroke-width="1.5"/>`;
        }
        g += icon("tasse", gx + cw * 1.5, gy + ch * 0.45, { label: "Tasse", scale: 0.9, labelOffset: 20 });
        g += icon("craie", gx + cw * 1.5, gy + ch * 1.45, { label: "Craie", scale: 0.9, labelOffset: 20 });
        g += icon("mangue", gx + cw * 2.5, gy + ch * 2.45, { label: "Mangue", scale: 0.9, labelOffset: 20 });
        return svgWrap(g);
      }

      case "BIL_A_08":
        return arrowStrip(sceneId, [
          { type: "caillou", label: "Caillou" },
          { type: "bol", label: "Bol" },
          { type: "mangue", label: "Mangue" },
          { type: "cahier", label: "Cahier" },
        ]);

      case "BIL_A_09":
        return svgWrap(
          groundLine(162) +
          icon("craie", 74, 134, { label: "Craie", scale: 1.1, labelOffset: 28 }) +
          icon("cahier", 200, 130, { label: "Cahier (repère)", scale: 1.1, labelOffset: 32 }) +
          icon("gourde", 326, 132, { label: "Gourde", scale: 1.1, labelOffset: 30 })
        );

      case "BIL_A_10":
        return svgWrap(
          groundLine(162) +
          icon("orange", 74, 134, { label: "Orange", scale: 1.1, labelOffset: 28 }) +
          icon("bol", 200, 132, { label: "Bol (repère)", scale: 1.1, labelOffset: 30 }) +
          icon("cuillere", 326, 134, { label: "Cuillère", scale: 1.15, labelOffset: 28 })
        );

      case "BIL_A_11":
        return svgWrap(
          groundLine(162) +
          icon("chapeau", 42, 134, { label: "Chapeau", scale: 0.92, labelOffset: 28 }) +
          icon("capsule", 210, 134, { label: "Capsule", scale: 0.95, labelOffset: 28 }) +
          `<text x="286" y="106" text-anchor="middle" font-weight="700" fill="#1F6F54">repère</text>` +
          icon("mangue", 286, 134, { label: "Mangue", scale: 0.95, labelOffset: 28 }) +
          icon("caillou", 360, 136, { label: "Caillou", scale: 0.92, labelOffset: 26 })
        );

      // ===== 2 ITEMS SYMÉTRIQUES VERSION B =====
      case "BIL_B_06":
        return svgWrap(
          groundLine(196) +
          `<rect x="112" y="108" width="176" height="10" rx="2" fill="#B07D4F" stroke="#5C3D21" stroke-width="1.6"/>
           <text x="322" y="116" font-weight="600" fill="#5C3D21">Étagère</text>` +
          icon("oiseau", 200, 38, { label: "Oiseau en bois", scale: 1.0, labelOffset: 20 }) +
          icon("bol", 200, 98, { label: "Bol", scale: 0.92, labelOffset: -14 }) +
          icon("seau", 200, 158, { label: "Seau", scale: 1.0, labelOffset: 24 })
        );

      case "BIL_B_08":
        return arrowStrip(sceneId, [
          { type: "batonnet", label: "Bâtonnet" },
          { type: "sandale", label: "Sandale" },
          { type: "gobelet", label: "Gobelet" },
          { type: "orange", label: "Orange" },
        ]);

      default:
        if (global.MekalioToolsSvg) {
          const rendered = global.MekalioToolsSvg.renderPreset(sceneId);
          if (rendered) return rendered;
        }
        return svgWrap(`<text x="200" y="110" text-anchor="middle" fill="#666">Illustration indisponible</text>`);
    }
  }

  global.MekalioScenes = { renderScene, icon };
})(window);
