# سطوحي · Sotouhy

A cinematic 2D action roguelike platformer set on the rooftops of present-day Cairo.
You play **Abu Saree** (أبو سريع; called Nour in the frozen web version 0.6), a night courier who runs across the city's roofs to deliver a package
before the night is over. On the way you fight the *afareet* (spirits) that have taken over the roofs.
The whole thing is one HTML file. It uses no libraries, and its music is generated live in Egyptian styles
(sha'bi, mahraganat and takht). It has a detailed **pixel-art** look with editable PNG sprites, 2.5D lighting, a life bar and mana skills, and it comes in **English and Egyptian Arabic (مصري)**.

> Version 0.6.0 · 2026-11-30 · **Combos, elite traits and a third boss phase:** chain hits for up to +40% damage, elites that are quick, armoured or fiery, Al-Mansi's photograph storm, hit sparks, pigeons and more Masri. Since 0.5.0, **new rooms and tunes:** 8 new hand-made rooms (a kite roof, a wedding roof, a houseboat, a bakery, an old library and more), the wild kite afreet that dives from the sky, the umbrella, 3 new perks, 2 workshop upgrades, a title theme, a kiosk tune and the Hadra Nights radio station. Since 0.4.0, **new music and sketched cutscenes:** original tunes for every district that change key and instruments as they play, a real mix with reverb and controlled bass, new sound effects, and hand-sketched cutscenes with new story scenes in English and Masri. Since 0.3.0, **moves and map:** ledge mantle, fast-fall, perfect dodge, map waypoints with a guide arrow, room names, and new comic-book fonts. Since 0.2.0, **deeper mazes:** 25 hand-made rooms (9 belong to one district, like the old cinema, the minaret roof and the hammam), elite afareet guarding treasure, and fairer placement. Since 0.1.0, **the maze update:** every district is now a seeded maze of hand-made rooms (roofs, flats and old cisterns) with secrets, keys, vaults, kiosk teleports and a map. · Everything in it is original: the code, the pixel art, the music and the characters.

**▶ Play in your browser:** https://hishamohsen47.github.io/sotouhy/ (the latest **Godot** version, rebuilt automatically every time something is merged into `main`). The old web version 0.6 is kept as an archive at https://hishamohsen47.github.io/sotouhy/classic/.

**🤖 Building with an AI?** Point any AI model or coding agent at this repo. It should read [`AGENTS.md`](AGENTS.md) first (Claude Code reads [`CLAUDE.md`](CLAUDE.md), which points to it). For a chat AI, paste [`AI_CONTEXT.md`](AI_CONTEXT.md) as the first message and attach `game/index.html`.

---

## Play it right now

**Option A (online):** open https://hishamohsen47.github.io/sotouhy/ for the latest Godot version. It is built from `godot/` and published by the Pages workflow on every merge to `main`. The first load downloads the Godot engine and game pack. Music tracks load as you reach them. A cold load on Android can take longer while the browser downloads and initializes the engine.

**Option B (Godot, offline):** open `godot/project.godot` in Godot 4.7.2 and press F5, or export a build (see `godot/README.md`).

**Option C (the archived web 0.6, offline):** double-click `game/index.html`. It opens in your browser and the game runs. You don't need an install. Keep the `sprites` folder next to it, because that's where the pixel art lives. Without internet, the pixel fonts fall back to system fonts.

**Option D (web 0.6 on a local server):**
```bash
npm install        # once, installs the test tools
npm start          # serves game/ at http://localhost:8080
```

Works in Chrome, Edge, Firefox and Safari. Use Chrome or Edge for the best controller support.

## Controls

| Action | Keyboard | Xbox | PlayStation |
|---|---|---|---|
| Move | A / D or ← → | Left stick / D-pad | Left stick / D-pad |
| Jump (hold = higher, double/glide with perks) | Space / W / ↑ / Z | A | ✕ |
| Attack (combo) | J / X / click | X | □ |
| Heavy attack (hold attack, then let go) | hold J | hold X | hold □ |
| Wall slide / wall jump (twice per jump) | push into a wall while falling, then jump | same | same |
| Down-slam (in the air) | ↓ / S + attack | Down + X | Down + □ |
| Throwable (secondary) | K / C | Y / LB | △ / L1 |
| Noor skill (costs mana) | Q / I / V | RB / LT | R1 / L2 |
| Dodge roll (invincible) | Shift / L | B / RT | ○ / R2 |
| Pause | P / Esc | Start (Menu) | Options |
| Change radio station (Teta's radio: 7 stations) | N | L3 (click left stick) | L3 |
| Map (and kiosk travel list) | Tab, or click the minimap | View | Create |
| Set a waypoint (on the map) | arrows + Space, or click a room · C clears | D-pad + A | D-pad + ✕ |
| Fast-fall | hold ↓ / S in the air | hold Down | hold Down |
| Climb a ledge | jump and push toward a ledge at head height | same | same |
| Travel from a kiosk you found | ↓ / S / E at the kiosk | Down | Down |
| Drop through a platform | hold ↓ / S | hold Down | hold Down |
| Mute music | M | (View when no map is open) | (Create) |
| Settings (volume, shake, flashing, rumble, graphics) | O, or the ⚙ button | Y while paused | △ while paused |

On phones and tablets there are touch buttons on screen.

**Exploring the maze (new in 0.1.0):**
- Each district is a grid of rooms: open rooftops on top, flats and stairwells inside the buildings, old cisterns and basements at the bottom. Doorways join rooms left and right, shaft ladders go up, and hatches drop you down.
- The **minimap** (top right) fills in as you explore. Press **Tab** for the full map.
- Every **kiosk** you find becomes a teleport. Stand at one and press **↓**, or pick it on the map, to travel between found kiosks.
- **Dead ends hide treasure:** chests, plus a **vault** locked by a shutter or a hatch. Teta's roof key is somewhere else in the same district.
- **Elite afareet** (معلّم) have a gold outline and guard the vault and some other treasure rooms. They have more life and attack faster, and they drop shai, coins and extra noor.
- **Map waypoints (0.3.0):** on the map, pick any room you've been in or next to and press Space (or click it). An arrow beside Abu Saree points to the next doorway, ladder or hatch, and the minimap draws the route. Rooms next to the ones you've explored show a "?".
- **Perfect dodge (0.3.0):** roll through an attack or a fireball at the right moment to refill some mana and slow time for a beat.
- **Cracked walls** (lighter bricks with cracks) break after two hits and hide coins or a chest.
- **Downtown has two exits**, one to Islamic Cairo and one to Zamalek. The door you take picks your route.
- In Giza the khamaseen no longer chases you: its wind gusts push you on the open roofs instead, and Al-Mansi waits on the last roof.

**Language:** press the **عربي · Arabic** button on the title screen, or **عربي** in the bar under the game. The whole game switches to Egyptian Arabic with a right-to-left layout, and the choice is saved.

## What's in this folder

```
sotouhy/
├── README.md            ← you are here
├── AGENTS.md            ← rules for AI coding agents (Codex, Cursor, Copilot, Gemini CLI, Aider…)
├── CLAUDE.md            ← the same for Claude Code (imports AGENTS.md)
├── LICENSE              ← MIT
├── index.html           ← redirects the GitHub Pages site to game/
├── AI_CONTEXT.md        ← paste this into any AI (Claude, ChatGPT, Gemini…) to continue the project
├── CHANGELOG.md         ← what changed in each version
├── package.json         ← npm scripts (start, test)
├── game/
│   ├── index.html       ← THE GAME: a standalone page that runs offline
│   └── sprites/         ← the pixel art as PNG sheets: edit these (see docs/SPRITES.md)
├── src/
│   └── sotouhy.artifact.html ← the same code without the <!doctype>/<head> wrapper (the form claude.ai Artifacts use)
├── docs/
│   ├── GUIDE.md         ← beginner guide: how to change things and how to keep building with an AI
│   ├── STORY.md         ← the story, characters, notebook pages and writing guide
│   ├── SPRITES.md       ← how to edit the pixel art in Aseprite, Piskel or Photoshop
│   ├── TECHNICAL.md     ← architecture, every system, the file map, how to add content
│   └── DESIGN.md        ← game design doc: story, pillars, districts, enemies, music, roadmap
├── tools/
│   ├── make_sprites.py  ← regenerates the default sprites (overwrites edits!)
│   └── sync_artifact.js ← copies game/index.html into src/ without the wrapper
└── tests/
    ├── _load.js         ← helper that opens the game in headless Chromium
    ├── bot_levels.js    ← a bot runs every district on loops 0 and 1 to prove each level can be finished
    ├── smoke_combat.js  ← fights enemies, cycles the radio, beats the boss
    ├── gamepad.js       ← simulates an Xbox and a DualSense controller
    ├── skills.js        ← checks the life bar, mana and the 3 skills
    ├── arabic.js        ← switches to Arabic and checks the RTL screens
    ├── feel.js          ← heavy attack, wall jump and the settings menu
    ├── story.js         ← prologue, kiosk lines, ending and notebook
    ├── radio.js         ← plays every radio station
    ├── fuzz.js          ← random input in every district, looking for errors
    ├── v9.js            ← shisha afreet, pan reflect, broom, down-slam, CSV export, game speed
    ├── mech.js          ← ledge mantle, fast-fall, perfect dodge, map waypoints and room names
    └── maze.js          ← room templates, seeded mazes, placement sweep, elites, keys/vaults, cracked walls, kiosk travel, map
```

`game/index.html` and `src/sotouhy.artifact.html` contain **the same game code**. Edit `game/index.html`, then run `npm run sync` to update the other copy (see GUIDE.md, section 4).

## Run the tests

```bash
npm install
npx playwright install chromium   # once
npm test                          # runs all the test scripts
```
Each script prints its results and exits with code 1 if it finds a JavaScript error or a level that can't be finished.

## Saved data

The game saves to the browser's `localStorage`:
- `sotouhy.meta`: noor you have banked, workshop upgrades, notebook pages (`story`) and story progress
- `sotouhy.station`: the radio station you picked
- `sotouhy.best` and `sotouhy.daily.<date>`: your best scores
- `sotouhy.muted`: whether sound is muted
- `sotouhy.lang`: `en` or `ar`
- `sotouhy.settings`: volumes, screen shake, reduced flashing and rumble (the ⚙ Settings menu)
- `sotouhy.gfx`: `full` or `light` (the Graphics button under the game; Light turns off fog, rays, glow and sprite lighting for slower devices)

**Your stats as data:** on the results screen, press **Export stats (CSV)**. It downloads `sotouhy-runs.csv` with one row per run (date, seed, night, route, deliveries, kills, noor, score, time, rooms, chests, secrets, elites, result, where you fell), ready for Excel, Power BI, Tableau or R.

To reset your progress, open the browser console (F12) and run `localStorage.clear()`.

## License / ownership

Code, art and music are released under the [MIT License](LICENSE). You may use, change and share them, including commercially, as long as you keep the copyright notice.

Pull requests and forks are welcome, from people and from AI agents. Read `AGENTS.md` first and keep `npm test` passing.
