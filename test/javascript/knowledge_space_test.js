const { test } = require("node:test");
const assert = require("node:assert/strict");
const { layoutBands, layoutVolume, frameVolume, projectVolume } = require("../../app/javascript/knowledge_space.js");

// Only the geometry needs fixtures. The Rails integration test compares the actual
// graph with the three active trees in PostgreSQL, including every edge.
const grades = ["CI", "CP2", "CE1", "CE2", "CM1", "CM2"];
const counts = { MATH: [34,36,38,48,55,61], READ: [42,36,29,28,30,31], CT: [10,11,14,14,15,17] };
const subjects = Object.keys(counts);
const units = grades.flatMap((grade, i) => subjects.flatMap(subject =>
  Array.from({length: counts[subject][i]}, (_, j) => ({
    grade, subject, code: [subject, grade, j].join("-"), imported: i === 0 || (subject === "CT" && i <= 3)
  }))
));

test("3D is deterministic, keeps grades in depth order and rotates the same visible nodes", () => {
  const links = units.slice(1).map((n, i) => ({source: n.code, target: units[i].code, type: "prerequisite"}));
  const volume = layoutVolume(units, links, grades);
  assert.equal(volume.size, 549);
  assert.deepEqual(volume, layoutVolume(units, links, grades));
  const layers = grades.map(grade => units.filter(n => n.grade === grade).map(n => volume.get(n.code).z));
  for (let i = 1; i < layers.length; i++) assert.ok(Math.max(...layers[i]) < Math.min(...layers[i - 1]));
  for (const [width, height] of [[260,465], [444,542], [648,414], [950,414], [1440,860]]) {
    for (const visible of [units, units.filter(n => n.imported), units.filter(n => n.subject === "CT"),
      units.filter(n => n.grade === "CI"), [units[0]], []]) {
      const scene = frameVolume(volume, visible, width, height);
      const home = projectVolume(scene, 0, 0);
      const orbit = projectVolume(scene, Math.PI / 2, Math.PI / 6);
      assert.equal(home.size, visible.length);
      assert.deepEqual([...home.keys()], [...orbit.keys()]);
      for (const [code, p] of home) {
        assert.ok(p.x > p.radius && p.x + p.radius < width);
        assert.ok(p.y > p.radius && p.y + p.radius < height);
        assert.ok(Object.values(orbit.get(code)).every(Number.isFinite));
      }
      if (visible.length > 1) {
        const [a, b] = visible.map(n => n.code);
        assert.notEqual(home.get(a).depth, orbit.get(a).depth);
        assert.notEqual(home.get(a).x - home.get(b).x, orbit.get(a).x - orbit.get(b).x);
      }
      assert.deepEqual(home, projectVolume(scene, 0, 0));
    }
  }
});

test("class bands and node labels fit the SVG for every subject, grade and coverage filter", () => {
  const sizes = [[260,515], [313,592], [426,592], [544,450], [588,430],
    [624,464], [739,466], [953,464], [1172,550], [1430,720]];
  for (const [width, height] of sizes) {
    for (let mask = 0; mask < 8; mask++) {
      const active = subjects.filter((_, index) => mask & (1 << index));
      for (const grade of ["", ...grades]) {
        for (const imported of [true, false]) {
          const nodes = units.filter(n => active.includes(n.subject) &&
            (!grade || n.grade === grade) && (!imported || n.imported));
          const rows = grades.filter(g => nodes.some(n => n.grade === g));
          const columns = active.filter(s => nodes.some(n => n.subject === s));
          const {positions, bands, labels} = layoutBands(nodes, rows, columns, width, height);
          assert.equal(positions.size, nodes.length);
          assert.deepEqual(bands.map(b => b.grade), rows);
          assert.equal(labels.length, rows.length + columns.length);
          const points = [...positions.values()];
          for (const p of points) {
            const {x, y, radius, labelY, fontSize, fullCode} = p;
            const halfWidth = (fullCode ? 3.3 : 1.03) * fontSize;
            assert.ok(x >= halfWidth && x + halfWidth <= width);
            assert.ok(y >= radius && y + labelY + fontSize / 2 <= height);
            assert.ok(labelY > radius + fontSize / 2);
            for (const q of points) {
              if (p === q) continue;
              const dx = Math.abs(x - q.x);
              if (dx > 100) continue;
              assert.ok(Math.hypot(dx, y - q.y) > radius + q.radius);
              assert.ok(dx >= halfWidth + q.radius || Math.abs(y + labelY - q.y) >= q.radius + fontSize / 2);
              if (y === q.y) assert.ok(dx >= 2 * halfWidth);
            }
          }
        }
      }
    }
  }
});
