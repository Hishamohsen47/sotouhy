# Project handoff: سطوحي (Sotouhy). Paste this as the first message to any AI.

You are continuing development of **Sotouhy (سطوحي)**, an original browser game. The code lives at https://github.com/Hishamohsen47/sotouhy (playable at https://hishamohsen47.github.io/sotouhy/: the latest Godot web build, published on every merge to `main`; the frozen web 0.6 is archived at `/classic/`). If you can read the repo, read `AGENTS.md` and the files it lists. Otherwise I will attach the current source file (`game/index.html`, or `src/sotouhy.artifact.html` for claude.ai Artifacts). Read this whole brief before you change anything.

## What the game is
- A **cinematic 2D action roguelike platformer** set on the rooftops of **present-day Cairo**. The atmosphere is evening into night: satellite dishes, water tanks, laundry lines, minarets, the Nile and the Pyramids on the horizon.
- You play **Abu Saree** (أبو سريع, "the quick one"; the frozen web 0.6 still calls him Nour, and the code still uses `nour`/`P` for the player), a night courier who runs a delivery route across the roofs.
  - The roofs are haunted by **afareet** (spirits): the smoke afreet, the possessed fanous lantern, the tank ghoul, the shisha afreet (smoke rings), and the Great Afreet boss (Al-Mansi) in Giza.
- **Run structure:** Downtown → (choose) Islamic Cairo *or* Zamalek → Giza (a sandstorm chase, then the boss).
  - A kiosk between districts offers perks.
  - Dying ends the run. Noor (light orbs) banked at each delivery buys permanent upgrades in the Workshop.
  - "Another night" loops harder. "Daily city" uses a shared date seed.
- **Combat:**
  - 5 melee weapons with combos: tahtib stick, copper tray, ring of keys, broom (long reach), frying pan (sends fireballs back).
  - A down-slam: down + attack in the air.
  - 2 throwables: shibshib boomerang and firecracker.
  - A dodge roll with invincibility frames.
  - A charged heavy attack (hold attack for 0.42 s, then let go): `P.chg`, `CHARGE`, `heavyOf()`, `startHeavy()`.
  - A wall slide and wall jump, two per jump: `P.wallT`, `P.wallDir`, `P.wallJ`, `P.wallLock`.
  - Counters (×1.6 damage when you hit an enemy during its telegraph), armor, hit-stop, screen shake and rumble.
- **Story:** see `docs/STORY.md`. New lines go in the `STORY`/`PAGES` tables (English + Masri), and the tone must stay warm.
- **Music** is generated live with Web Audio in Egyptian styles, switchable like a radio (Teta's radio). The era stations are Radio Zahma, Mawwal FM, Nostalgia 90 and Sahrat Tarab, plus the original styles: **sha'bi** (accordion, oud, mizmar), **mahraganat** (808, auto-tune-style lead) and **takht** (oud, ney, qanun). Since 0.4.0, every style plays hand-written original themes, arranged in sections that change instruments and key, through a mixed bus graph (see docs/TECHNICAL.md §3.7). It uses maqamat (bayati, hijaz, saba, nahawand, with quarter tones).
- **Life and mana:** a life bar (100 base) with a damage trail, and a mana bar that powers 3 Noor skills (burst, homing sparks, blue-eye ward).
- **Languages:** English and full **Egyptian Arabic (Masri, not MSA)** with a right-to-left layout, toggled in-game.
- **Look:** detailed **pixel art**. The world renders at 480×270 and is scaled ×2. Characters, enemies, icons and props are PNG sprite sheets in `game/sprites/`. Also 2.5D: Rooftops are extruded boxes in perspective, sprites get rim light and volume shading, and there are fog layers, light rays, a blurred foreground, glow and contact shadows.
- **Input:** keyboard, touch, and Xbox/XInput and PlayStation (DualShock/DualSense) controllers through the Gamepad API, with the correct button glyphs, menu navigation and rumble.

## Design pillars (keep these)
1. **Cairo, today.** Real places, Arabic signage, everyday objects turned into weapons and perks (koshary, ful, the blue-eye charm, the tuk-tuk). Never a generic fantasy setting, and never a pharaoh cliché unless it's the Giza skyline.
2. **Cinematic.** Letterbox intro cards in English + Arabic, camera zoom, dynamic lighting, grain and slow motion on big moments.
3. **Readable, fair combat.** Every enemy attack has a visible telegraph (`state:'wind'`), and every gap can be crossed.
4. **Short runs, permanent progress.** A run takes 6–10 minutes.
5. **Original everything.**
   - Inspiration from genres is fine (Dead Cells–style roguelite structure, combos, a dodge with i-frames).
   - **Never copy** names, characters, art, levels or music from existing games.
   - **Never** transcribe or reproduce real songs. Music must stay procedurally composed in a style, not a copy of any track.

## Hard technical rules
- **One HTML file plus the PNG sprite sheets in `sprites/`.** No libraries, no frameworks, no build step. The only other external files are two Google Fonts, with fallbacks. The game must still run when someone double-clicks the file offline.
- All graphics are Canvas 2D at a logical **960×540**, scaled by DPR (max 2). All audio is Web Audio synthesis.
- **Seeded randomness:** everything inside level generation (`genMaze`, `genLevel`, `genLayers`) must use `rng()` / `R()` / `RI()` / `pick()`, never `Math.random()`. The seed is `run.seed + di*7919 + loop*104729`. Cosmetic particles may use `Math.random`.
- **Physics constants:** gravity 1900, jump −680, max fall 950, substeps of about 1/120 s. Room templates and gap widths depend on these (jump height is about 121 px: a 3-tile step up needs a run-up from the next column, so never put a pit right beside a 3-high wall). If you change jump or gravity, re-run the level test.
- **Maze rules (0.1.0):** levels come from `genMaze`. Every room template must keep its doorway rows (12–15, or 0–15 on roofs) and its centre floor (cols 12–19, rows 16–17) free for the stitching code, and must pass the checker in `tests/maze.js`. Run `npm run test:maze` and `npm run test:levels` after editing `ROOMS`.
- **Level safety rules (the old linear `genLevel`, still used by the title screen):**
  - Nothing is placed in the last 135 px before a roof edge (that's the take-off zone).
  - The respawn safe point is only recorded more than 130 px from an edge.
  - Special gaps of 190–232 px always have a launch dish.
  - The door has a `doorZone` and an end wall, so it can't be skipped.
- **Data-driven tables:** `DISTRICTS`, `WEAPONS`, `SECONDS`, `PERKS`, `META_DEF`, `MAQAM`, `STATIONS`, `PADLBL`. Add content by adding entries.
- `localStorage` only through the `store.get/set` try/catch wrapper. The keys are `sotouhy.meta`, `sotouhy.station`, `sotouhy.best`, `sotouhy.daily.<date>`, `sotouhy.muted`, `sotouhy.lang`, `sotouhy.gfx` and `sotouhy.settings`.
- **Player settings** live in `SET` (`music`, `sfx`, `shake`, `flash`, `rumble`). Respect them:
  - Scale shake through `render()`.
  - Route rumble through `rumble()`.
  - When `SET.flash` is on, avoid strobing and full white flashes.
  - New options go in `setItems()`.
- **Keep the test hook** `window.__sotouhy = {state, P, L, run, perks(), K, spawnBoss(), start(district, loop, seed), step(seconds)}` working. The Playwright tests depend on it.
- Keep the section markers `/* ============ name ============ */` and the existing terse code style (`P` player, `L` level, `D` district, `R/RI` random).
- The claude.ai Artifact version has **no** `<!doctype>/<html>/<head>`. `game/index.html` is the same code with a standard wrapper (8 lines on top, 3 at the bottom).
- **Every player-facing string must exist in both languages.**
  - Inline, use `tr('English','مصري')`.
  - In data tables, use the fields `an` (Arabic name), `dA` (Arabic description) and `tA` (Arabic tag), read through `nm(o)` and `dsc(o)`.
  - Districts use `subA` and `warnA`. Death causes go in `CAUSE_AR`.
  - Static HTML uses a `data-ar="..."` attribute, which `applyLang()` swaps in.
  - Arabic must be **Egyptian colloquial** (e.g. «يلا نبدأ الوردية», «الأوردر اتلغى»), never formal MSA.
  - Canvas text uses `FM()` for the font, so Arabic gets Cairo.
- **Pixel-art rules:**
  - World drawing happens on the low-res buffer (`lowx`), switched inside `render()`.
  - Snap positions with `SN()`.
  - Draw sprites with `drawSprite(sheet, frame, cx, bottomY, flip, white)`. Sheet sizes live in `SPR_DEF` and must match the PNGs (one row of frames; characters face right; feet at the bottom centre).
  - New characters should get a PNG sheet, and keep a vector fallback if it's simple.
  - Any text in the world goes through `wtext()`, and floaters through `flushText()`, so it stays sharp. Never `fillText` inside the world pass.
  - Fonts come from `FM()` (text) and `FD()` (titles): Comic Neue and Bangers in English, Baloo Bhaijaan 2 and Lalezar in Arabic (since 0.3.0). Use weight 400 with `FD()`, because Bangers and Lalezar have one weight.
  - Respect `GFX==='light'`: skip expensive effects in that mode.
- **2.5D rules:**
  - Characters and enemies are drawn through `lit(fn, ...)`, which adds rim light and shading. Use it for new enemy drawings.
  - Draw new roof objects with `box3d()`.
  - Each district has `rim` and `fog` colours (RGB strings).
- **Damage:** `hurt(fromX, cause, damage)`. Give each new attack its own damage number (12 to 30 is the normal range).
- Skills live in the `SKILLS` table (`cost`, `cd`, `dmg`), and their effects live in `onSkill()`.
- Gamepad: use the standard mapping, where buttons 0/1/2/3 are the bottom/right/left/top face buttons. `isSony()` excludes Xbox ids before it matches Sony ones.

## How I want you to work
- **Change only what's asked.** Send your changes as **search-and-replace blocks** (old text → new text), each with a few lines of unique context. Do not rewrite or reformat the whole file. Do not remove existing features.
- If you must send the full file, send it complete. Never use "… rest unchanged …" placeholders.
- After each change, tell me exactly how to test it in the game (what to do, what I should see).
- I'm a beginner coder (I'm a materials engineer and data analyst), so explain new concepts simply.
- Be honest: if an idea of mine hurts the game, say so and suggest something better.

## Current state: Godot 0.7.0 (2026-11-30)
**The Godot version (`godot/`) is now the main game.** 0.7.0 is its first release, packaged for itch.io (Windows, Linux and a web build; see `docs/itch/UPLOAD_STEPS.md`). It has everything the web 0.6.0 has. Since 0.7.0 the Godot version also has map waypoints, the radio stations, remappable keys, muffled sound indoors, hit sparks, rim light, a stats page with charts and an afareet guide, 26 achievements, a football throwable, a second full boss (En-Nadaha, Giza on night 2, 4...), continuing a saved run, a damage assist setting, a photo mode, new stall items, three new afareet (spark afreet, laundry wraith, satellite dish afreet) and a mid-boss, El-Ghaffir, with his own story cards and a bonus notebook page, district events (power cut, wedding, football match), the brass kettle, three more perks, a colour-blind friendly setting, first-time tips, a daily twist and pad rebinding (`scripts/extras.gd` places them after the maze is built, so maze parity with the web holds) (see CHANGELOG, not released yet). The web game in `game/` is frozen at 0.6.0. Rules for work in `godot/`, the phase checklist and the port log are in `docs/GODOT_PORT.md`. The list below describes the web game's features, which the Godot version ports one to one.

The Godot development build also has district trials. The Nile relay in Zamalek combines two enemy waves with a signal-tuning objective and unlocks a bonus page in Teta's notebook.

## Web game state: 0.6.0 (2026-11-30)
- Done:
  - 4 districts, each a seeded maze of hand-made rooms (0.1.0), with route choice by exit door.
  - 5 enemies (smoke, lantern, shisha, tank ghoul, wild kite) and a 2-phase boss.
  - 6 weapons, 2 throwables and 3 mana skills, 18 kiosk perks, 13 workshop upgrades, 9 radio stations.
  - A life bar and a mana bar.
  - Full Egyptian Arabic version.
  - The 2.5D lighting pass.
  - The pixel-art renderer with editable PNG sprites, pixel fonts and a Light graphics mode.
  - Daily seed and loops.
  - 3 music styles with a radio, Xbox and PS controllers, touch controls.
  - Cinematic intro and deliver cards, lighting.
  - v7: a charged heavy attack, a wall slide and wall jump, and a settings menu (volumes, shake, reduced flashing, rumble, graphics).
  - v7: open source on GitHub (MIT), with AGENTS.md and CLAUDE.md.
  - v8: the story (`docs/STORY.md`) with a prologue, kiosk lines, an ending, a true ending and 12 notebook pages (`STORY`, `PAGES`, `playStory`, `unlockPage`).
  - v8: Teta's radio, with 4 era stations (`cassette`, `mawwal`, `pop90`, `tarab`) and Masri DJ lines (`DJ`).
  - v8: the wall jump rework (`WALL`), new palettes, facade detail, Jersey 10 and Rakkas display fonts, and more Masri.
  - v9: the shisha afreet (projectile kind `ring`), the broom and the frying pan (`reflect`, which turns a fireball into `rfire`), the down-slam (`P.slam`, `downHeld()`), the perks `pogo` and `cat`, the workshop upgrade `thermos`, district radio calls (`STORY.calls`), pigeon towers and zeena flags, the run log (`meta.log`) with `exportCSV()`, and the `SET.speed` assist.
  - 0.1.0: the maze (`ROOMS`, `genMaze`, `updMaze`, `buildCell`, `drawMaze`): rooftop, interior and underground room templates, branches and loops, chests and a key-locked vault (`L.key`, `L.locks`, `L.hasKey`), cracked walls (`hitCrack`), two Downtown exits (`L.exits`), kiosk teleports (`L.kiosks`, `tryTravel`, `mapGo`), the minimap and map screen (`MAP`, `drawMinimap`, `drawMapScreen`), room lighting, and Giza wind gusts in place of the khamaseen chase.
  - 0.2.0: 25 room templates, with district-only rooms (`dist`) and background art (`art`, `roomArt`); elite afareet (`e.elite`, guarding the vault and some dead ends); footprint-checked placement (`fits`, `spot`, `markOr` in `genMaze`); exploration stats on the receipt and in the CSV (`run.rooms`, `run.chests`, `run.secrets`, `run.elites`).
  - 0.6.0: Am Sayed's stall at the kiosk (`SHOP`, `SAY`, `stall`, `renderStall`, `buyStall`, `renderPerks`), Egyptian money names (`money(n)`: جنيه, فضة, بريزة كبيرة = 100), `run.spent` counted in the score; combos (`comboHit`, `P.combo`, `P.comboT`, `run.bestCombo`, `COMBO_SHOUTS`), elite traits (`e.trait` quick/armor/fiery, `e.armor` in `damageEnemy`), boss phase 3 with the photograph storm (projectile kind `photo`), hit sparks, perched pigeons (`L.perch`, `updPerch`, `drawPerch`) and more Masri lines.
  - 0.5.0: 8 new rooms (33 templates) with new `roomArt` pieces, the wild kite (`type:'kite'`), the umbrella (`WEAPONS.umbrella`, `float`), perks `second`/`lock`/`shatta`, workshop `umbrella`/`network`, the title and kiosk themes (`setSong(d,boss,key)`, preset `minI`) and the `sufi` station.
  - 0.4.0: the music engine rewrite (`THEMES`, `PRESETS`, `RHY`, `section`, `scoreStep`, `makeGraph` buses, reverb and limiter, `Music.combat`, `Music.room`), new sfx, sketched cutscene art (`SCENES`, `sketch`, `skDraw` on `#stArt`), district intro cutscenes (`STORY.dist`) and a boss intro (`STORY.boss`).
  - 0.3.0: ledge mantle (in `step`, after the horizontal collision), fast-fall (hold down), perfect dodge (`P.dodged` in `hurt`), map waypoints (`MAP.cur`, `MAP.wp`, `setWaypoint`, `wpPath`, `wpAim`, `drawWpPath`, `drawWpArrow`), known rooms (`mKnown`), room names (`ROOM_NAMES`, `roomName`), comic fonts (Bangers, Comic Neue, Lalezar, Baloo Bhaijaan 2 via `FD()`/`FM()` and the CSS variables).
- Verified by automated tests:
  - Every room template passes the reachability checker, mazes are repeatable per seed, and a 96-maze sweep finds nothing inside walls, on hazards or stacked (`maze.js`).
  - Mantle, fast-fall, perfect dodge, waypoints and room names work (`mech.js`).
  - 30/30 seeded maze runs can be finished by the bot, including Downtown's second exit (`bot_levels.js`).
  - The boss can be beaten.
  - Both controller types work.
  - All 3 skills spend mana and deal damage.
  - The Arabic version switches to right-to-left and translates the menus.
  - The heavy attack, the wall jump and the settings menu work (`feel.js`).
  - The prologue, kiosk lines, boss intro, ending and notebook work (`story.js`).
  - Combos, elite traits, the boss's third phase and the pigeons work (`combat6.js`).
  - The kite dives and hits, the umbrella floats, and the new perks, upgrades and themes work (`content.js`).
  - Every music style renders without NaN or clipping, at a balanced loudness with a controlled low end, and every story card has both languages and a sketch (`music.js`).
  - Every radio station plays without errors (`radio.js`).
  - Random input across every district and both languages throws no errors (`fuzz.js`).
  - The shisha rings, pan reflect, broom reach, down-slam bounce, CSV export and game-speed setting work (`v9.js`).
  - No JS errors.
- Not verified:
  - How the music sounds to a human ear (the tests can't listen).
  - Rumble on real hardware.
  - A native Egyptian speaker's review of every line.
  - Performance on low-end phones.

## Roadmap (suggested next steps, in order)
Done since the old roadmap: the ledge mantle (0.3), the down-slam (v9), volume sliders and reduced flashing (v7), the music rewrite (0.4), cutscenes (0.4), new rooms and the kite (0.5), combos, elite traits, the third boss phase and the kiosk stall (0.6).
1. **A fifth district** (for example Old Cairo or the Alexandria Corniche) as another route choice. This needs a `DISTRICTS` entry, a `THEMES` tune, rooms with `dist`, route changes in `deliver`/`showRoutes`, and updated tests (`maze.js` expects Downtown exits `1,2`).
2. ~~A mid-boss~~: done in Godot (El-Ghaffir, second district). ~~A second full boss~~: done in Godot (En-Nadaha, Giza on even nights).
3. ~~Remappable controls and a colour-blind option~~: done in Godot.
4. ~~An in-game stats page~~: done in Godot.
5. ~~More stall items and a stall discount~~: done in Godot.
6. **A native Masri review** of all lines.
7. ~~Packaging for itch.io~~: done with the Godot 0.7.0 release (`docs/itch/`).
8. **Godot 4 port:** done through Phase 9 (0.7.0), plus upgrade rounds 2–30 (see CHANGELOG "next version"). Next in Godot: package 0.8.0 for itch.io once Hisham has played the upgrades, an Android build tested on a phone, more districts, and Steam (GodotSteam, achievements already have stable ids). Do new features in `godot/`, never in `game/`.

## Files in the package
`README.md`, `CHANGELOG.md`, `docs/SPRITES.md` (sprite sheet layouts), `game/sprites/*.png`, `tools/make_sprites.py`, `docs/TECHNICAL.md` (architecture and recipes for adding a weapon, enemy, perk or district), `docs/DESIGN.md`, `docs/GUIDE.md`, `docs/STORY.md`, `docs/HANDOFF.md` (how to pick up this project and release a version), `docs/GODOT_PORT.md` (Godot 4 port plan and resume checklist), `game/index.html`, `src/sotouhy.artifact.html`, and `tests/*.js` (run with `npm test`).

Acknowledge that you understood the rules in 3 lines, then wait for my first request.
