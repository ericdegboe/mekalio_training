// Every leaf shares a spine. Its angle determines the curl, highlights and marks.
(() => {
  const canvas = document.querySelector(".book");
  const ctx = canvas?.getContext("2d");
  if (!ctx) return;

  const reduced = matchMedia("(prefers-reduced-motion: reduce)");
  const duration = 3900;
  let frame = 0;
  let start;
  let progress = reduced.matches ? 1 : 0;

  function point(angle, u, v, lift = 0) {
    return [
      500 + (v - .5) * 99 + Math.cos(angle) * 332 * u,
      152 + 105 * v - Math.abs(Math.cos(angle)) * 48 * u -
        Math.sin(angle) * 136 * u - 24 * Math.sin(Math.PI * u) - lift
    ];
  }

  function polygon(points, fill, stroke) {
    ctx.beginPath();
    points.forEach(([x, y], index) => index ? ctx.lineTo(x, y) : ctx.moveTo(x, y));
    ctx.closePath();
    ctx.fillStyle = fill;
    ctx.fill();
    if (stroke) {
      ctx.strokeStyle = stroke;
      ctx.lineWidth = 1;
      ctx.stroke();
    }
  }

  function leaf(angle, lift, fill, edge, marks) {
    const outline = [];
    for (let i = 0; i <= 20; i++) outline.push(point(angle, i / 20, 0, lift));
    for (let i = 20; i >= 0; i--) outline.push(point(angle, i / 20, 1, lift));
    polygon(outline, fill, edge);
    if (marks) {
      for (let row = 0; row < 6; row++) {
        for (let col = 0; col < 12; col++) {
          const u = .17 + .055 * col;
          const v = .18 + .105 * row;
          const color = (col + row * 3) % 8 === 0 ? "#ffce37" : "#426af750";
          polygon([[u,v],[u+.027,v],[u+.027,v+.045],[u,v+.045]].map(([x,y]) => point(angle,x,y,lift)),color);
        }
      }
    }
  }

  function draw() {
    ctx.setTransform(canvas.width / 1000, 0, 0, canvas.height / 320, 0, 0);
    ctx.clearRect(0, 0, 1000, 320);
    ctx.save();
    ctx.translate(506, 233);
    ctx.scale(1, .14);
    const shadow = ctx.createRadialGradient(0, 0, 9, 0, 0, 378);
    shadow.addColorStop(0, "#213f8842");
    shadow.addColorStop(1, "#20396d00");
    ctx.fillStyle = shadow;
    ctx.fillRect(-378, -378, 756, 756);
    ctx.restore();

    const opening = .67 + .33 * (1 - Math.pow(1-progress, 3));
    for (const side of [-1, 1]) {
      for (let page = 0; page < 13; page++) {
        const lean = (.035 + .78 * Math.pow(page / 12, 2.2)) * opening;
        const angle = side < 0 ? Math.PI - lean : lean;
        const tint = ctx.createLinearGradient(side < 0 ? 150 : 870, 90, 505, 230);
        tint.addColorStop(0, page === 0 ? "#2b4bd9" : side < 0 ? "#8ea9ff" : "#f4f7ff");
        tint.addColorStop(.68, page === 0 ? "#2042ce" : side < 0 ? "#dce6ff" : "#bacfff");
        tint.addColorStop(1, "#799aee");
        leaf(angle, page * .48, tint, page === 0 ? "#2e49a2" : "#6889d9", page === 12);
      }
    }
    const turning = 2.40 - 1.32 * (1 - Math.pow(1-progress, 2));
    const light = ctx.createLinearGradient(445, 70, 666, 198);
    light.addColorStop(0,"#fff8cb");
    light.addColorStop(.55,"#ffda50");
    light.addColorStop(1,"#f1b720");
    leaf(turning, 7, light, "#c9a431", true);
  }

  function resize() {
    const width = Math.max(1, Math.round(canvas.clientWidth * Math.min(devicePixelRatio || 1, 2)));
    canvas.width = width;
    canvas.height = Math.round(width * .32);
    draw();
  }

  function animate(now) {
    start ??= now;
    progress = Math.min(1, (now - start) / duration);
    draw();
    if (progress < 1) frame = requestAnimationFrame(animate);
  }

  reduced.addEventListener("change", () => {
    if (reduced.matches) {
      cancelAnimationFrame(frame);
      progress = 1;
      draw();
    }
  });
  new ResizeObserver(resize).observe(canvas);
  resize();
  if (!reduced.matches) frame = requestAnimationFrame(animate);
})();
