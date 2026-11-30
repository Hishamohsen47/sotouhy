// Records what the web game's genMaze builds for a set of seeds, so the Godot port can check it builds
// exactly the same mazes (godot/tests/run_tests.gd, "maze parity").
// Run: NODE_PATH=$(npm root -g) node tools/export_maze_reference.js   (needs Playwright + Chromium, like npm test)
const fs = require('fs'), path = require('path');
const load = require('../tests/_load');
(async () => {
  const { browser, page, errors } = await load();
  const cases = [];
  for (const seed of [1, 2, 3, 77, 20261130]) for (let di = 0; di < 4; di++) cases.push([di, 0, seed]);
  for (const seed of [5, 9]) for (let di = 0; di < 4; di++) cases.push([di, 1, seed]);
  const out = await page.evaluate(cases => cases.map(([di, loop, seed]) => {
    const G = window.__sotouhy; G.start(di, loop, seed); const L = G.L, m = L.maze;
    const r = v => Math.round(v * 1000) / 1000;
    return {
      di, loop, seed: G.run.seed, cols: m.cols, rows: m.rows,
      cells: m.cells.map(c => [c.tpl, c.flip ? 1 : 0, c.col]),
      exits: m.exits.map(e => [e.cell, e.to]), vault: m.vault, key: m.keyCell, kiosks: m.kioskCells,
      tiles: m.tiles.map(row => row.join('')),
      doors: L.exits.map(d => [r(d.x), r(d.y)]), kioskSpots: L.kiosks.map(k => [r(k.x), r(k.y), k.cell]),
      chests: L.chests.map(c => [r(c.x), r(c.y), c.big ? 1 : 0, c.cell]), keySpot: L.key ? [r(L.key.x), r(L.key.y)] : null,
      locks: L.locks.map(l => [r(l.x), r(l.y), r(l.w), r(l.h)]),
      enemies: L.enemies.map(e => [e.type, r(e.x), r(e.y), e.elite ? 1 : 0, e.trait || '', r(e.anim)]),
      dogs: L.dogs.map(d => [r(d.x), r(d.y), r(d.vx)]), crates: L.crates.map(c => [r(c.x), r(c.y)]),
      birds: L.birds.map(b => [r(b.x), r(b.y), r(b.vx)]), lamps: L.lamps.length, coins: L.coins.length,
      spawn: [r(L.spawn.x), r(L.spawn.y)], solids: L.solids.length,
    };
  }), cases);
  fs.writeFileSync(path.join(__dirname, '..', 'godot/data/maze_reference.json'), JSON.stringify(out) + '\n');
  console.log(out.length + ' mazes recorded', errors.join(';') || 'no errors');
  await browser.close();
})();
