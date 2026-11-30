// Copies the shared pixel-art sheets from game/sprites/ into godot/sprites/ (Godot can only read files inside its own folder).
// Run: node tools/sync_godot_assets.js   (after editing any PNG in game/sprites/)
const fs = require('fs'), path = require('path');
const root = path.join(__dirname, '..'), from = path.join(root, 'game/sprites'), to = path.join(root, 'godot/sprites');
fs.mkdirSync(to, { recursive: true });
for (const f of fs.readdirSync(from)) if (/\.(png|json)$/.test(f)) { fs.copyFileSync(path.join(from, f), path.join(to, f)); console.log('copied', f) }
