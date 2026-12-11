// Exports content tables from the web game (game/index.html) to JSON for the Godot port (godot/data/).
// Run: node tools/export_data.js
// It reads the table literals straight out of the source text and evaluates them in a sandbox, so the
// web game doesn't need to change. Add a table name to TABLES to export it.
const fs = require('fs'), path = require('path'), vm = require('vm');
const root = path.join(__dirname, '..');
const src = fs.readFileSync(path.join(root, 'game/index.html'), 'utf8');
const out = path.join(root, 'godot/data');
fs.mkdirSync(out, { recursive: true });

// find `const NAME=` and return the balanced [...] or {...} literal after it
function literal(name, prefix) {
  const m = new RegExp((prefix || 'const ' + name + '=') + '([\\[{])').exec(src);
  if (!m) throw new Error('table not found: ' + name);
  let i = m.index + m[0].length - 1, depth = 0, q = null;
  for (let j = i; j < src.length; j++) {
    const c = src[j];
    if (q) { if (c === '\\') { j++; continue } if (c === q) q = null; continue }
    if (c === "'" || c === '"' || c === '`') { q = c; continue }
    if (c === '[' || c === '{') depth++;
    else if (c === ']' || c === '}') { depth--; if (depth === 0) return src.slice(i, j + 1) }
  }
  throw new Error('unbalanced literal: ' + name);
}

// The Godot hero is Sotouhy (سطوحي); the frozen web 0.6 still calls him Nour. Only the name is swapped:
// the noor currency (نور, light) appears in the same text and must stay, so the Arabic swaps are exact phrases.
function hero(t) {
  t = t.replace(/\bNour\b/g, 'Sotouhy');
  for (const [a, b] of [['يا نور', 'يا سطوحي'], ['"نور، معايا', '"سطوحي، معايا'], ['"نور فتح', '"سطوحي فتح'], ['لما نور يبقى', 'لما سطوحي يبقى'],
    ['وكده نور بقى', 'وكده سطوحي بقى'], ['نور قرا', 'سطوحي قرا'], ['"نور"', '"سطوحي"']]) t = t.split(a).join(b);
  return t;
}
const TABLES = { ROOMS: 'rooms', ROOM_NAMES: 'room_names', DISTRICTS: 'districts', MAZE: 'maze_sizes', WEAPONS: 'weapons', SECONDS: 'seconds', SKILLS: 'skills', CAUSE_AR: 'causes_ar', SHOUTS: 'shouts', META_DEF: 'meta_def', PERKS: 'perks', SHOP: 'shop', SAY: 'shop_say', ROUTES: 'routes', STORY: 'story', WHO: 'story_who', PAGES: 'pages' };
for (const [name, file] of Object.entries(TABLES)) {
  const val = vm.runInNewContext('(' + literal(name) + ')', {});
  // tables that later code extends with Object.assign(NAME,{...})
  if (src.includes('Object.assign(' + name + ',')) Object.assign(val, vm.runInNewContext('(' + literal(name, 'Object\\.assign\\(' + name + ',') + ')', {}));
  // Godot retired the rooftop kites. Keep the room ID so seeded layouts still match the web.
  if (name === 'ROOMS') val.find(room => room.id === 'r_kites').art = '';
  if (name === 'ROOM_NAMES') val.r_kites = ['Open roof', 'سطح مفتوح'];
  let txt = JSON.stringify(val, null, 1);
  if (name === 'STORY' || name === 'WHO') txt = hero(txt);
  fs.writeFileSync(path.join(out, file + '.json'), txt + '\n');
  console.log(file + '.json', Array.isArray(val) ? val.length + ' entries' : Object.keys(val).length + ' keys');
}

// Reference numbers for the RNG parity test: the web game's mulberry generator, copied verbatim.
const mulberry = a => () => { a |= 0; a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296 };
const ref = {};
// stored as whole numbers (value × 2^32) so no decimals get rounded when JSON is read back
for (const seed of [1, 42, 123456789, 2026113, -7]) { const r = mulberry(seed); ref[seed] = Array.from({ length: 1000 }, () => r() * 4294967296) }
fs.writeFileSync(path.join(out, 'rng_reference.json'), JSON.stringify(ref) + '\n');
console.log('rng_reference.json 5 seeds x 1000');
