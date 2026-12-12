# Porting Sotouhy (سطوحي) to Godot 4: the plan

**Status:** Phases 1 (movement), 2 (the seeded maze), 3 (combat), 4 (the run loop), 5 (story), 6 (audio), 7 (visual polish, except rim light) and most of 8 (exports and touch; Android still needs a real phone) done, and **0.7.0 is packaged for itch.io** (Phase 9), see the [port log](#12-port-log). Engine: **Godot 4.7.2**. Plan written 2026-11-30 against web 0.5.0; web 0.6.0 landed the same day.
**Audience:** Hisham (a beginner in game dev) and any AI agent (Claude, Codex, Cursor, Gemini, others) that picks up this work later.
**This file is self-contained.** You can paste it into a fresh AI chat together with `AI_CONTEXT.md` and continue from the [resume checklist](#11-resume-checklist-for-ai-agents-and-for-hisham).

---

## Contents
1. [The short version](#1-the-short-version)
2. [Why Godot 4, and the honest alternatives](#2-why-godot-4-and-the-honest-alternatives)
3. [Ground rules for the port](#3-ground-rules-for-the-port)
4. [Godot in 5 minutes (vocabulary for beginners)](#4-godot-in-5-minutes-vocabulary-for-beginners)
5. [Project layout and settings](#5-project-layout-and-settings)
6. [System map: every web system and its Godot home](#6-system-map-every-web-system-and-its-godot-home)
7. [Phased milestones](#7-phased-milestones)
8. [Risks and how to handle them](#8-risks-and-how-to-handle-them)
9. [Export targets: PC/Steam, Android, web](#9-export-targets-pcsteam-android-web)
10. [Beginner setup guide (Windows, step by step)](#10-beginner-setup-guide-windows-step-by-step)
11. [Resume checklist for AI agents and for Hisham](#11-resume-checklist-for-ai-agents-and-for-hisham)
12. [Port log](#12-port-log)

---

## 1. The short version
- **Keep the web game live and keep developing it.** It stays at https://hishamohsen47.github.io/sotouhy/ and stays the source of truth for content (rooms, weapons, perks, story, music themes) until the Godot version reaches parity.
- **Build the Godot version beside it,** in a `godot/` folder in this same repo, through pull requests. Nothing in `game/` changes because of the port.
- **Port in phases**, each one playable: first Nour running and jumping in one room with the exact same feel, then the maze, combat, the run loop, UI and Arabic, audio, polish, and finally exports.
- **Biggest decisions already made in this plan** (change them only on purpose, and record why in the [port log](#12-port-log)):
  - GDScript, not C#.
  - The **Compatibility** renderer (OpenGL / WebGL 2), so PC, Android and web look the same.
  - Nour's movement is a **direct port of `step()`**, not Godot's built-in physics, so the feel and the level fairness rules stay exactly the same.
  - The procedural music is **pre-rendered into layered stems** by the existing web engine, then mixed live in Godot. Synthesis in Godot is a later, optional upgrade.
  - Content tables are **exported from the web game to JSON** by a script, so there's one source of truth.
- **Rough size of the job:** for a beginner working part time with an AI doing most of the typing, expect **3 to 6 months** to reach parity. A first playable slice is realistic in **2 to 3 weeks**.

## 2. Why Godot 4, and the honest alternatives

### What Godot gives Sotouhy
| Need | What Godot does |
|---|---|
| Steam, Steam Deck, Windows, Linux | One-click native exports. Steam Deck runs the Linux build. Steamworks (achievements, cloud saves) via the free **GodotSteam** add-on. |
| Android | Built-in Android export with touch input and vibration. |
| Web | Still exports to the browser, so a web demo stays possible. |
| Arabic | Godot 4's text engine shapes Arabic and lays out right-to-left out of the box (HarfBuzz + ICU). Labels, buttons and rich text all handle it. |
| Controllers | Xbox, PlayStation and Switch pads are mapped automatically (SDL controller database), with rumble. Remappable controls (a roadmap item) come almost free with the Input Map. |
| Level editing | Rooms can be **painted** in a tile editor instead of typed as 32×18 ASCII strings. |
| Effects | Real shaders for rim light, fog, grain and lighting, instead of canvas tricks. |
| Cost | Free and open source (MIT). No royalties, no revenue share, no splash screen required. |
| Your hardware | A Ryzen 5 5600X with an RTX 3060 Ti is far more than Godot needs. The editor is a ~100 MB download that runs without installing. |
| Career | A shipped Godot game is a solid portfolio piece, and GDScript is close to Python, which also helps your data work. |

### Why not Unity or GameMaker?
- **Unity:** heavier, C# only, a history of licensing surprises, and slower to iterate on for a small 2D game. It has no advantage here that matters.
- **GameMaker:** great for 2D, but Arabic right-to-left text is weak, and exports need paid tiers.

### The honest challenge: you don't *need* Godot to reach Steam
You could wrap the current HTML game with **Tauri** or **Electron** and have a Steam-ready Windows build in days. That's roadmap item 8 in `AI_CONTEXT.md`. So port to Godot only for reasons the wrapper can't give you:
- better performance and battery life on phones and the Steam Deck;
- a real editor for rooms, animation and effects, which makes content faster to add as the game grows;
- a path to consoles later (through porting partners such as W4 Games);
- learning a real engine for your career.

**Recommendation:** do both. Publish the web build on **itch.io** now (zero work, real players, real feedback), and port to Godot in the background. If the port stalls, the Tauri wrapper is still a quick Steam fallback.

## 3. Ground rules for the port
These extend the rules in `AI_CONTEXT.md`. They're binding for any agent working in `godot/`.
1. **Don't touch `game/`, `src/` or the web tests for port work.** The web game ships on its own schedule. The only allowed web-side change is the read-only data export hook described in Phase 2 (`__sotouhy.data()`), done as its own small PR.
2. **Same game, same feel.** Physics constants (gravity 1900, jump −680, max fall 950, 120 Hz substeps), damage numbers, timings, room templates and fairness rules carry over unchanged. If a Godot version feels different from the web, the Godot version is wrong.
3. **Same seeds, same mazes.** Port `mulberry` bit for bit, so seed N builds the same maze on web and Godot. The daily seed must match across platforms.
4. **Both languages, always.** Every player-facing string exists in English and Egyptian Arabic (Masri, not MSA). Masri lines are copied from the web tables, never re-translated.
5. **Original everything.** The pillars in `AI_CONTEXT.md` (no copied names, art, levels or music) apply in full.
6. **Small, playable steps.** Every PR leaves the Godot project opening without errors and the current phase playable.
7. **Update this file** at the end of every work session: tick the checklist, add a port log line, and note any decision that changed.

## 4. Godot in 5 minutes (vocabulary for beginners)
- **Node:** one building block with one job, such as a sprite, a sound player, a camera, a timer or a text label.
- **Scene:** a saved tree of nodes (a `.tscn` file). Nour is a scene. An enemy is a scene. A room is a scene. The title screen is a scene. Scenes can contain other scenes.
- **Script:** a `.gd` file of GDScript attached to a node to give it behaviour. GDScript looks like Python:
  ```gdscript
  extends Node2D
  var hp := 100
  func _physics_process(delta):   # runs 120 times a second in this project
      if Input.is_action_just_pressed("jump"):
          jump()
  ```
- **Autoload (singleton):** a script that is always loaded and reachable from anywhere, like a global. The web game's globals (`run`, `meta`, `SET`) become autoloads.
- **Signal:** a message a node sends ("I died", "door reached") that other nodes can listen for. It replaces many direct function calls.
- **Resource:** a data file (`.tres`) such as a weapon's stats. Data tables can become resources or plain JSON.
- **`res://`** is the project folder (read only in exported games). **`user://`** is the player's save folder.
- **Input Map:** named actions ("jump", "attack") bound to keys and pad buttons in Project Settings.

## 5. Project layout and settings

### Folder layout (inside this repo)
```
godot/
  project.godot           # the project file; open this in Godot
  autoload/               # Game.gd (run/meta/state), Settings.gd, Save.gd, Music.gd, Sfx.gd, Lang.gd, Rng.gd
  data/                   # JSON exported from the web game (rooms, weapons, perks, story, pages, themes...)
  i18n/                   # strings.csv (key, en, ar) for UI text
  fonts/                  # Bangers, Comic Neue, Lalezar, Baloo Bhaijaan 2, Jersey 10, Rakkas (all SIL OFL, bundled)
  sprites/                # copied from game/sprites by tools/sync_godot_assets.js
  audio/music/            # pre-rendered stems (.ogg)
  audio/sfx/              # pre-rendered effects (.wav)
  scenes/
    main.tscn             # root: world viewport + UI layer + state machine
    player/nour.tscn
    enemies/smoke.tscn, lantern.tscn, shisha.tscn, ghoul.tscn, kite.tscn, boss.tscn
    world/maze.tscn, room.tscn, props/...
    ui/title.tscn, hud.tscn, kiosk.tscn, shop.tscn, settings.tscn, story.tscn, notebook.tscn, map.tscn, over.tscn
  shaders/                # rim_light, fog, grain_vignette, darkness, white_flash
  tests/                  # GdUnit4 or GUT tests
tools/
  export_data.js          # dumps the web game's tables to godot/data/*.json (Playwright)
  render_audio.js         # renders music stems and sfx from the web engine (Playwright + OfflineAudioContext)
  sync_godot_assets.js    # copies sprites and fonts into godot/
```
Why one repo: the docs, sprites, data and story stay shared, and every AI finds everything in one place. Godot can't read files outside its own folder, which is why the sync scripts copy assets in.

### Project settings to set on day one
| Setting | Value | Why |
|---|---|---|
| Renderer | **Compatibility** | The only renderer that works on web, and the most reliable on Android. Plenty for 2D. |
| Display → Window → Viewport size | 960 × 540 | Matches the web game's logical size. |
| Stretch mode / aspect | `canvas_items` / `keep` | UI and Arabic text render sharp at any window size. |
| Scale mode | `integer` (try it; fall back to `fractional` if black bars annoy you) | Crisp pixels. |
| Physics → Common → Physics ticks per second | **120** | Matches the web game's 1/120 s substeps. |
| Rendering → Textures → Default texture filter | **Nearest** | Pixel art stays sharp. |
| Rendering → 2D → Snap 2D transforms / vertices to pixel | On | Same job as `SN()` in the web code. |
| Internationalization → Locale → fallback | `en` | |

**The two-layer trick (matches the web renderer):** the web game draws the world on a 480×270 buffer (`lowx`) scaled ×2, and draws text and the HUD at full 960×540. In Godot, put the world inside a `SubViewport` of 480×270 shown through a `SubViewportContainer` with `stretch_shrink = 2`, and put the HUD and menus on a `CanvasLayer` at full resolution. That keeps pixel art chunky and Arabic text readable.

## 6. System map: every web system and its Godot home
Section names refer to `docs/TECHNICAL.md`. Function names refer to `game/index.html`.

### Core loop and state
| Web | Godot |
|---|---|
| Global `state` string (`title`, `intro`, `play`, `cut`, `deliver`, `kiosk`, `dying`, `over`) | `Game.state` in an autoload, with a `state_changed` signal. `main.tscn` shows or hides scenes on change. |
| `frame()` on `requestAnimationFrame`, `dt` capped at 0.05, `slowmo` | `_physics_process` at 120 Hz for gameplay, `_process` for visuals. Slow motion through `Engine.time_scale`. |
| `hitstop` | A `Game.hitstop` timer that skips gameplay ticks (don't use `time_scale` for this; it would also slow the UI). |
| `run`, `meta`, `P`, `L`, `D` globals | `Game.run`, `Save.meta`, the `Nour` node, the `Maze` node, `Game.district`. |
| `window.__sotouhy` test hook | A `Debug` autoload with the same functions (`start(district, loop, seed)`, `step(seconds)`, `spawn_boss()`), used by the tests. |

### Player (`step`, §3.1, §3.11, §3.11b)
| Web | Godot |
|---|---|
| `P` with a 20×34 AABB, custom collision against `L.solids` and the tile grid, X then Y | `Nour` is a `Node2D` (not `CharacterBody2D`) whose script ports `step()` line by line, colliding against the maze tile grid. **Reason:** the jump arc, coyote time (0.1 s), jump buffer (0.13 s), wall jump (`WALL`), mantle, fast-fall and one-way platforms are all tuned to this code, and `tests/maze.js` assumes it. Godot's `move_and_slide` would change the feel subtly. |
| Dodge roll with i-frames (`dashT`), perfect dodge, down-slam, charged heavy (`P.chg`, `CHARGE`) | Same variables on `Nour`. An `AnimationPlayer` or `AnimatedSprite2D` plays frames 0–15 of `courier.png` per `docs/SPRITES.md`. |
| `hurt(fromX, cause, dmg)`, armor, `heal()` | Methods on `Nour`, emitting `hurt` and `died` signals that the HUD and camera listen to. |

### Level generation and the maze (§3.2, §3.12)
| Web | Godot |
|---|---|
| `mulberry`, `rng()`, `R()`, `RI()`, `pick()`; seed `run.seed + di*7919 + loop*104729` | `Rng.gd` autoload. **Port `mulberry` exactly**, emulating 32-bit math (`Math.imul`, `>>>`) with masks, because GDScript ints are 64-bit. A test compares the first 10 000 values against numbers dumped from the web. Don't use Godot's `RandomNumberGenerator` for level generation. |
| `ROOMS` (33 templates of 18 strings × 32 chars), `ROOM_NAMES` | Phase 2: loaded from `data/rooms.json` and turned into tiles in code, so web and Godot share templates. Later (optional): an editor tool that converts painted `TileMapLayer` rooms back to the string format. |
| `genMaze` (DFS spanning tree, loops, exits, leaves, vault, key, kiosks, stitching, `fits`/`spot`/`markOr`, elites) | `Maze.gd`, a straight port. Same order of `rng()` calls, or seeds won't match. |
| `TS=30` px tiles, 32×18-tile rooms | One `TileMapLayer` per room (or one for the whole maze), with a tileset built from the current wall, platform, rebar and pit looks. `TileMap` is deprecated since Godot 4.3: use `TileMapLayer`. |
| `buildCell` renders each room once to a canvas; `box3d()` extruded rooftops; `roomArt` background pieces | Rooms become scenes: a `TileMapLayer` for collision tiles, plus `_draw()` code (ported from `box3d` and `roomArt`) for the 2.5D facades, cached by Godot automatically. |
| `genLayers` parallax skylines, `layers.fore`, `layers.fog` | `Parallax2D` nodes (Godot 4.3+), with the skylines drawn once into textures at load. |
| `updMaze` (seen rooms, key, locks, chests, kiosks, Giza wind) | `Maze.gd` `_physics_process` plus `Area2D` triggers for chests, keys and kiosks. |
| Minimap, map screen, waypoints (`MAP`, `wpPath`, `wpAim`) | `ui/map.tscn` drawing with `_draw()`; BFS logic ported as is. |
| Old linear `genLevel` (title backdrop) | Port last, or replace the title backdrop with a fixed maze seed. |

### Combat and enemies (§3.4, §3.5)
| Web | Godot |
|---|---|
| `WEAPONS`, `SECONDS`, `SKILLS`, combos, counters (×1.6 on telegraph) | `data/weapons.json` etc. Attack hitboxes as `Area2D` + `CollisionShape2D` that turn on during swing frames. |
| Enemies (smoke, lantern, shisha, ghoul, kite) with `state:'wind'` telegraphs; elites | One scene per enemy sharing an `Enemy.gd` base script with the same state machine (`idle`, `wind`, `attack`...). Telegraph frames from the sprite sheets. |
| Boss Al-Mansi, 2 phases | `boss.tscn` with its own script. |
| Projectiles (`fire`, `ring`, `rfire`, `bolt`), `L.fx` rings | Small scenes moved in script (no physics engine needed). |
| Screen shake, hit flash (`drawSprite(..., white)`), rumble | `Camera2D.offset` shake scaled by `Settings.shake`; a white-flash shader; `Input.start_joy_vibration` scaled by `Settings.rumble`. |

### Run, progress and saves (§3.6)
| Web | Godot |
|---|---|
| `DISTRICTS`, route choice, loops, daily seed | `data/districts.json`; `Game.gd` handles the route. The daily seed formula stays identical. |
| `PERKS`, kiosk, `META_DEF` workshop, noor | JSON data + `ui/kiosk.tscn`, `ui/shop.tscn`. |
| `store.get/set` on `localStorage` keys `sotouhy.*` | `Save.gd` writing JSON to `user://save.json` and settings to `user://settings.cfg` (`ConfigFile`). Keep the same field names as `meta` so a future "import my web save" is easy. Steam Cloud can sync `user://` later. |
| Run log, `exportCSV()` | Same CSV format written to `user://` (and "open folder" button on desktop). |

### Input (§3.8)
| Web | Godot |
|---|---|
| `K[code]` keyboard map, `pollPad`, `isSony()`, `PADLBL` glyphs, deadzone 0.3 | The **Input Map** with actions `left right up down jump attack dash throw skill interact map pause radio mute`. Godot maps Xbox and PlayStation pads itself. For glyphs, read `Input.get_joy_name()` and keep the same Xbox-first check as `isSony()`. Deadzone 0.3 per action. |
| Menu navigation (`menuMove`) | Built into Godot's UI focus system: set focus neighbours, and `ui_*` actions work with pad and keyboard. |
| Touch buttons (`bindTouch`) | `TouchScreenButton` nodes on a `CanvasLayer`, shown only on touch devices. |
| Remappable keys (roadmap) | Add a rebinding screen in Phase 5; save to `settings.cfg`. |

### Text, Arabic and right-to-left (§4b localisation)
| Web | Godot |
|---|---|
| `tr('English','مصري')` inline | Godot already has `tr()`. UI strings go in `i18n/strings.csv` (columns `keys,en,ar`), imported as translations. Switch with `TranslationServer.set_locale("ar")`. |
| Data fields `an`, `dA`, `tA`, `subA`, `warnA`, `CAUSE_AR`, story cards `[speaker, en, ar]` | Kept in the exported JSON as they are, read through small helpers `nm(o)` and `dsc(o)` in `Lang.gd`. No need to move them into the CSV. |
| `:root[lang=ar]` CSS flips layout | Set `layout_direction = RTL` on the root UI `Control` when Arabic is on; containers mirror automatically. |
| `FM()` / `FD()` fonts: Comic Neue + Bangers (en), Baloo Bhaijaan 2 + Lalezar (ar) | Bundle the TTFs (all SIL Open Font License, free to ship). Make two `Theme` resources (en, ar) and swap them. Use a `FontVariation` with fallbacks so mixed text (numbers, English names inside Arabic) still renders. |
| `wtext()` sharp world text | World text (floaters, signs) lives on the full-resolution UI layer, positioned from world coordinates, never inside the 480×270 viewport. |

### Story and cinematics (§3.9, §3.10)
| Web | Godot |
|---|---|
| Intro cards, letterbox, camera zoom (`cam.z`), iris transition, speed lines | `ui/cine.tscn` + `AnimationPlayer` tracks; `Camera2D.zoom` tweens. |
| `STORY`, `PAGES`, `WHO`, `SHOUTS`, `playStory()`, `unlockPage()` | `data/story.json`, `data/pages.json`; `ui/story.tscn` with Next/Skip; `ui/notebook.tscn`. |
| `SCENES` sketched cutscene art (strokes recorded in a 360×150 space, drawn over 1.1 s with line boil) | Easiest path: dump each scene's stroke list to JSON from the web (`sketch(id)` already records them), then replay with `_draw()` (`draw_polyline`) in Godot, revealing strokes over time. Same look, no redraw needed. |
| Radio lines (`DJ`, `STORY.calls`, `sayLine`) | Data from JSON, shown in the kiosk and results screens. |

### Rendering and effects (§4, §4a, §4b 2.5D)
| Web | Godot |
|---|---|
| `drawSprite(sheet, frame, cx, bottomY, flip, white)`, `SPR_DEF` | `Sprite2D` or `AnimatedSprite2D` with `hframes` from `sheets.json`, `offset` so feet sit at the origin, `flip_h`. |
| `lit(fn, ...)` rim light and volume shading using the district `rim` colour | A `CanvasItem` shader on characters with a `rim_color` uniform set per district. |
| `drawLights(D)`: darkness layer with `destination-out` holes | `CanvasModulate` for darkness + `PointLight2D` on windows, lamps, kiosks, fire and Nour. This works in the Compatibility renderer; keep light counts modest for phones. |
| `drawFog`, `drawRays`, `drawGlow`, grain, vignette | Full-screen shaders on `ColorRect`s in the right layers. |
| `contactShadow()` | A small shadow `Sprite2D` under each character. |
| `GFX==='light'` mode | `Settings.gfx_light` turns off lights, fog, rays and grain. |

### Audio (§3.7): see [risk 1](#risk-1-the-procedural-music-biggest-risk)
| Web | Godot |
|---|---|
| Live Web Audio synthesis: `THEMES`, `PRESETS`, `RHY`, `section()`, `scoreStep` | **Phase 6 plan:** render each theme × style as **stems** (drums, bass, pad, lead, counter) with the existing `renderTrack()`, export to OGG, and play them in sync in Godot (`AudioStreamSynchronized`, Godot 4.3+). Raise or lower stem volumes for `Music.intensity` and `Music.combat`, exactly like the calm/combat layers now. |
| Radio stations (`STATIONS`, 9 of them), `AUTO_STYLE` by district | Each station = one set of stems per theme. Switching station crossfades to the other set at the next bar. |
| Mix buses, low shelf, high-pass, reverb, compressor, limiter; `Music.room` muffling indoors | Godot **audio buses** (Project → Audio tab): `Music` (EQ, compressor), `Sfx`, a `Reverb` send bus, and a `LowPassFilter` on `Music` whose cutoff follows the room type. A `HardLimiter` on `Master`. |
| `sfx.*` synthesized effects | Render each effect to WAV once (several variants for variety), play through `AudioStreamPlayer` with `AudioStreamRandomizer` for pitch variation. |
| `SET.music`, `SET.sfx` volumes, mute | `AudioServer.set_bus_volume_db` on the `Music` and `Sfx` buses. |

### Tests and tools (§8)
| Web | Godot |
|---|---|
| 12 Playwright scripts (`npm test`), CI in `.github/workflows/test.yml` | **GdUnit4** (or GUT) tests run headless with `godot --headless`. Port first: RNG parity, maze reachability (`maze.js`), seed repeatability, the bot finishing 30 seeded runs (`bot_levels.js`), both languages present on every string, and a fuzz run. A second CI workflow (`godot.yml`) runs only when `godot/**` changes, so the web CI is untouched. |
| `tools/make_sprites.py` | Unchanged. Its PNGs are copied into `godot/sprites/`. |

## 7. Phased milestones
Each phase ends with something you can **play or hear**. Estimates assume part-time work (about 8 to 10 hours a week) with an AI doing most of the coding.

| Phase | Goal | Done when | Est. |
|---|---|---|---|
| **0. Setup and learning** | Godot installed, basics learned, empty project in `godot/` with the settings in §5 | You finished the official "Your first 2D game" tutorial, and `godot/project.godot` opens with no errors | 1 week |
| **1. Vertical slice: movement** | Nour runs, jumps, wall-jumps, rolls, mantles and fast-falls in **one hard-coded room** (from `ROOMS`), with sprites, camera and keyboard + Xbox + PS input | Side by side with the web game, the feel is the same (same jump height, same wall-jump arcs). A test checks jump height ≈ 121 px | 2 weeks |
| **2. The maze** | Data export hook + `export_data.js`; `Rng.gd` with parity test; `Maze.gd`; tile rendering; doors, ladders, hatches, kiosks, chests, key and vault; minimap and map | Seed N gives the same maze as the web; the reachability test passes for all 33 rooms | 3–4 weeks |
| **3. Combat** | Weapons, combos, heavy, slam, throwables, skills, mana; all 5 enemies with telegraphs; elites; the boss | You can clear a district and beat the boss; counters, hit-stop and shake work | 4 weeks |
| **4. The run loop** | Districts and routes, kiosk perks, workshop, noor, death and loops, daily seed, saves, settings menu | A full run from title to ending saves and resumes progress; the bot test finishes 30 seeded runs | 3 weeks |
| **5. UI, Arabic, story** | All menus and HUD; English/Masri switch with RTL layout; fonts; story cards with sketched art; notebook; radio lines; remappable controls | A full run is playable in Arabic with no missing strings (test), and an Egyptian speaker reads it and approves | 3 weeks |
| **6. Audio** | `render_audio.js`; stems for every theme × station; music manager with intensity and combat layers, room muffling and radio switching; all sfx | Every station plays; combat brings drums in; indoors muffles; no clipping (meter check on `Master`) | 2–3 weeks |
| **7. Visual polish** | Rim light, lighting, fog, rays, grain, parallax, cinematic intro and deliver cards, light graphics mode | Screenshots match the web look; 60 fps on a mid-range Android phone in light mode | 2–3 weeks |
| **8. Export and test** | Windows, Linux, web and Android builds; `godot.yml` CI; performance pass; controller tests on real pads | Builds install and run on each target; CI is green | 2 weeks |
| **9. Release** | itch.io page (Windows, Linux, web, Android APK); then a Steam page and demo | First external players finish runs; feedback collected | ongoing |

**Parity rule (superseded 2026-11-30: the web is frozen at 0.6.0, see the port log):** while porting, the web game keeps getting new content. At the start of each phase, re-run `tools/export_data.js` so Godot gets the newest rooms, perks and story. After Phase 8, decide (and record in the log) whether the web becomes a frozen demo or keeps evolving.

## 8. Risks and how to handle them

### Risk 1: the procedural music (biggest risk)
- **The problem:** the whole soundtrack is synthesized live in Web Audio (oscillators, noise, Karplus-Strong plucks, maqam quarter tones, a generated reverb). Godot has no built-in synthesizer. It does have `AudioStreamGenerator`, which lets a script push raw samples, but doing all of that synthesis in GDScript is too slow for a full arrangement, especially on phones.
- **The plan:** use the web engine as a **recording studio**. `renderTrack(style, theme, secs, opts)` already renders offline to an `AudioBuffer`. `tools/render_audio.js` (Playwright + headless Chromium) will render each bus separately, encode to OGG, and save files like `audio/music/downtown_shaabi_drums.ogg`. In Godot the stems play in sync and fade with intensity and combat.
- **What you lose:** infinite variation. A rendered 32-bar cycle loops instead of the live engine's rotating leads. Fix it by rendering 2–3 cycles per theme (so leads still rotate), or alternate variations at section ends.
- **Size check:** about 1 MB per minute per stem at OGG quality 5. Budget: core set (4 district themes in their auto style + boss + title + kiosk) ≈ 7 themes × 2 min × 5 stems ≈ 70 MB, which is too much for web and Android. So: render shorter cycles (about 64 s), mix to 3 stems (rhythm, harmony, lead), and lower quality for the web build. Expect 25–40 MB for the core set, and offer extra stations as an optional download or desktop-only.
- **Later upgrade (optional):** a real-time synth as a **GDExtension** in C++ (or a port of the engine to C#), which would bring back live, never-repeating music. Only worth it after release.
- **Keep:** the 0.4 music style as the baseline (Hisham likes it), a modest low end, and varied arrangements.

### Risk 2: Arabic shaping and right-to-left layout
- **Good news:** Godot 4 shapes Arabic correctly by default (letters join, right-to-left order, mixed Arabic and English in one line).
- **Watch out for:**
  - Pixel-sized text: Arabic is unreadable at 480×270. Keep all text on the full-resolution UI layer (see §5).
  - Fonts: Lalezar and Baloo Bhaijaan 2 must be bundled as files; Google Fonts URLs don't work in an exported game.
  - Numbers and punctuation in RTL lines can land in odd places. Test every screen in Arabic and use `TextServer` structured text overrides where needed.
  - Web export: the advanced text server adds size to the download (ICU data). Accept it; it's what makes Arabic work.
  - RTL menus: check that pad navigation (left/right) still feels natural when the layout is mirrored.
- **Test:** a script loads every string in both languages and checks none are empty; a screenshot test captures every menu in Arabic for a human to review.

### Risk 3: feel drift
Small differences in physics order, frame timing or input buffering make the game feel "off". Mitigation: port `step()` literally, run at 120 Hz, and write tests for jump height, wall-jump distances and coyote/buffer windows using the same numbers as `tests/feel.js` and `tests/mech.js`.

### Risk 4: seed mismatch
One extra or missing `rng()` call changes every maze after it. Mitigation: the RNG parity test, plus a test that dumps the web maze for seeds 1–20 (grid and placements) to JSON and compares it with Godot's output.

### Risk 5: double maintenance
Two versions of the same game drift apart. Mitigation: content comes from the web through JSON exports, the parity rule in §7, and a hard decision point after Phase 8.

### Risk 6: beginner overwhelm
Godot plus a port is a lot. Mitigation: Phase 0 learning first, small PRs, and the AI explaining every new concept (as `AI_CONTEXT.md` already asks).

### Risk 7: web build size and audio start
Godot web builds are about 30–40 MB before audio (the HTML game is about 320 KB), and browsers block audio until a click. Mitigation: keep the HTML game as the main web version; the Godot web build is a secondary demo with a "click to start" screen.

## 9. Export targets: PC/Steam, Android, web

### Windows and Linux (and Steam Deck)
- Install export templates (Editor → Manage Export Templates → Download). Add Windows and Linux presets in Project → Export.
- **Steam:** a Steam Direct fee of US$100 per game. Use the **GodotSteam** add-on for achievements and cloud saves. The Steam Deck runs the Linux build (or Windows via Proton); test that the controller glyphs show Steam Deck/Xbox buttons.
- **itch.io:** free; upload the zip, or use the `butler` tool from CI.
- Code signing on Windows is optional at first (players see a SmartScreen warning).

### Android
- Needs: OpenJDK 17, the Android SDK (install Android Studio once to get it), and a keystore. Godot's Editor Settings → Export → Android point to them. The step-by-step page is "Exporting for Android" in the Godot docs.
- Use the Compatibility renderer, light graphics by default on phones, touch buttons, and landscape orientation.
- **Google Play:** a one-time US$25 developer fee, an AAB build, and (for new personal accounts) a closed test with real testers before public release. itch.io can host the APK with no fee.
- Test on a mid-range phone early (end of Phase 3), not at the end.

### Web
- Godot 4 web export with **thread support off**, so it runs on GitHub Pages and itch.io without special server headers.
- It must use the Compatibility renderer (the default in this plan).
- Keep the HTML game as the main web version (small, instant, works offline from a double-click). Publish the Godot web build as a demo, e.g. on itch.io, if wanted.

### How to make a build (step by step, for beginners)
The presets are already in the repo (`godot/export_presets.cfg`), so you only install the templates once.
1. In Godot: **Editor → Manage Export Templates → Download and Install**. It downloads about 1 GB once.
2. **Project → Export…** You'll see four presets: Windows, Linux, Web, Android.
3. Pick **Windows**, press **Export Project…**, untick "Export With Debug", and save. The default path is `build/windows/Sotouhy.exe` (next to the `godot` folder). That one `.exe` is the whole game; zip it to share.
4. **Web:** pick Web and export to `build/web/index.html`. To try it, the folder must be served (double-clicking won't work): from `build/web`, run `python -m http.server 8000` and open http://localhost:8000. For itch.io, zip the folder's contents and upload as an HTML game.
5. **Android** needs three things first:
   - **OpenJDK 17** (e.g. from adoptium.net) and **Android Studio** (open its SDK Manager once so it downloads the SDK).
   - In Godot: **Editor → Editor Settings → Export → Android**: set "Java SDK Path" and "Android SDK Path".
   - A **release keystore** (your signing key; keep it forever, Google Play needs the same key for every update): run `keytool -genkeypair -v -keystore sotouhy.keystore -alias sotouhy -keyalg RSA -validity 10000` and fill in Project → Export → Android → Keystore → Release. Never commit the keystore or its password.
   Then export `build/android/Sotouhy.apk`, copy it to the phone and open it (allow "install unknown apps").
From the command line (what the AI uses): `godot --headless --export-release "Windows"` from `godot/` (also "Linux", "Web", "Android").

### Later: consoles and iOS
- iOS needs a Mac and a US$99/year Apple account. Skip until there is demand.
- Xbox, PlayStation and Switch need developer approval and a porting partner (Godot can't export to consoles directly for licensing reasons). Keep it in mind; it's a "game did well on Steam" problem.

## 10. Beginner setup guide (Windows, step by step)
Your PC (Ryzen 5 5600X, RTX 3060 Ti, 16 GB RAM) handles all of this easily. Keep at least 10 GB free on the SSD you use for projects (Android tools are big).

1. **Get Godot.** Go to https://godotengine.org/download, pick Windows, and download **Godot Engine (the standard version, not .NET)**. Use the latest stable 4.x. Unzip it into `C:\Tools\Godot\`. There is no installer; double-click the `.exe`. (You can also get it free on Steam, which keeps it updated.)
   - On first setup, write the exact version you installed (for example 4.5.1) in the [port log](#12-port-log), and use only that version until the log says otherwise. Mixing versions breaks project files.
2. **Learn the basics first (about 4–6 hours).**
   - In the Godot docs: "Getting started → Introduction", then "Step by step", then **"Your first 2D game"** (Dodge the Creeps). Do it fully; it teaches nodes, scenes, scripts, signals and input.
   - Optional: GDQuest's free "Learn GDScript From Zero" (an in-browser app) if you want the language explained from scratch.
3. **Get the code.** You already have Git and the repo on GitHub. Clone it (GitHub Desktop: File → Clone repository → `Hishamohsen47/sotouhy`), or pull if you already have it.
4. **Create the project (Phase 0, first time only).** In the Godot Project Manager, click **Create**, set the folder to `...\sotouhy\godot`, choose the **Compatibility** renderer, and click Create. Then apply every setting in [§5](#project-settings-to-set-on-day-one). Commit with a message like "godot: empty project".
   - Every later time: Project Manager → **Import** → pick `sotouhy\godot\project.godot`.
5. **A code editor (optional).** Godot's built-in script editor is enough. If you prefer VS Code, install the "godot-tools" extension and set Godot's external editor to VS Code.
6. **Export templates.** Editor → Manage Export Templates → Download and Install. Needed before any build.
7. **Controllers.** Plug in your Xbox or PS pad, then run the "joypads" demo from the Godot asset library to see that buttons register. Godot reads both without drivers on Windows (DualSense over USB or Bluetooth).
8. **Android (only in Phase 8).** Install OpenJDK 17 and Android Studio, open its SDK Manager once, then point Godot's Editor Settings → Export → Android at both. Follow the "Exporting for Android" page.
9. **Working with an AI.** Start each session by giving it `AI_CONTEXT.md` and this file, and say which phase and checklist item you're on. Ask it to explain anything new, and to update the checklist and log at the end.

**Daily loop:** pull → open in Godot → pick the next unticked checklist item → make it work → press F5 to play → commit → push a branch → PR.

## 11. Resume checklist (for AI agents and for Hisham)
**How to continue this work (any AI, any account):**
1. Read `AI_CONTEXT.md` (rules), then this file top to bottom, then `docs/TECHNICAL.md` for the system you're porting.
2. Find the first unticked item below. Check the [port log](#12-port-log) for the last session's notes and any changed decisions.
3. Work only inside `godot/` and `tools/` (plus this file). Never edit `game/` or `src/` for port work.
4. Before you finish: the project opens with no errors; `godot --headless --script res://tests/run_tests.gd` and `godot --headless res://tests/flow_test.tscn` and `godot --headless res://tests/fuzz_test.tscn` (from `godot/`) all end with "0 failed"; tick the items you finished; add one port log line (date, who, what, what's next); commit on a branch and open a PR.
5. If you change a decision from §1, write it in the log with the reason.

### Phase 0: setup
- [x] Godot version chosen and written in the port log (4.7.2)
- [ ] Hisham finished "Your first 2D game"
- [x] `godot/project.godot` created with every setting in §5 (scale mode left at the default `fractional`)
- [x] `godot/.gitignore` ignores the `.godot/` cache folder and exported builds
- [x] `tools/sync_godot_assets.js` copies `game/sprites/*` into `godot/` (fonts are committed once in `godot/fonts/`)
- [x] Fonts downloaded (OFL TTFs) into `godot/fonts/` with their license files (Jersey 10 and Rakkas still to add)

### Phase 1: movement slice
- [x] `main.tscn` with the 480×270 `SubViewport` world + full-res `CanvasLayer`
- [x] Input actions defined in `autoload/controls.gd` (keyboard + Xbox/PS pads)
- [x] `Nour` scene: sprite sheet frames per `docs/SPRITES.md` (frame picking ported from `drawCourier`)
- [x] `step()` ported: gravity, run, jump with coyote + buffer + variable height
- [x] Collision against a tile grid built from `ROOMS` (read from `data/rooms.json`; three strips of rooms joined by doorways)
- [x] One-way platforms (`=`), springy clotheslines (`~`), rebar (`^`), pits, dishes (`b`), pulley planks (`P`), tanks and huts
- [x] Dodge roll with i-frames
- [x] Wall slide, wall climb and cross jump (`WALL`), limits
- [x] Ledge mantle, fast-fall
- [x] `Camera2D` follow (web look-ahead and easing) + shake (zoom effects wait for Phase 7)
- [x] Test: jump height 118.854 px, identical to the web measured the same way; wall-jump numbers match `tests/feel.js`

### Phase 2: maze
- [x] ~~Web PR: `window.__sotouhy.data()`~~ not needed: `tools/export_data.js` reads the table literals from the source text, and the web is frozen anyway
- [x] `tools/export_data.js` writes `godot/data/*.json` (ROOMS, ROOM_NAMES incl. the 0.5 additions, DISTRICTS, MAZE sizes)
- [x] `autoload/rng.gd` (`mulberry` port) + parity test against 5 000 web values (5 seeds)
- [x] `scripts/maze.gd`: `genMaze` port (tree, loops, exits, leaves, vault, key, kiosks, stitching, placement, elites, pigeons, spawn). Enemies, dogs and pigeons are generated as data but not shown until Phase 3
- [x] Maze parity test: 28 mazes (5 seeds × 4 districts, plus loop 1 for 2 seeds) identical to the web, down to tiles, enemy positions, chests, doors and spawn. Reference made by `tools/export_maze_reference.js` (Playwright) into `data/maze_reference.json`
- [x] Room rendering: `scripts/cell_art.gd` ports `buildCell` + all 16 `roomArt` set pieces (one node per room, Phase 7)
- [ ] Props: dishes, tanks (sprite), crates (sprite, not breakable yet), huts, pulleys and cracked walls (not breakable yet) done; lamps, dogs, pigeons, poles and cables still to draw
- [x] Chests, key, vault locks, kiosk teleports (stand at a found kiosk, press ↓, pick with ← →, jump)
- [x] Minimap, map screen, room names, waypoints and the guide arrow (`map_view.gd` `wp_path`/`wp_aim`, arrow in `cine.gd`)
- [ ] Reachability test for all room templates (port of `tests/maze.js`). The templates are the web's, already checked there, so this matters only when new rooms are added in Godot
- [x] Route: exit doors deliver to the next district (Downtown's two doors choose the route), Giza leads to the next night (loop + 1)

### Phase 3: combat
- [x] `scripts/combat.gd`: weapons and combos from `weapons.json` (stick, tray, keys, broom, pan, umbrella). You start with the stick; the others drop from crates as pickups until the workshop exists (Phase 4)
- [x] Charged heavy (hold attack 0.42 s), down-slam (↓ + attack in the air), counters ×1.6 on a winding-up enemy, hit-stop, combo counter (+4% per hit from the 4th, up to +40%)
- [x] Throwables (shibshib boomerang, firecracker that breaks cracked walls), pan reflects fireballs, umbrella glide
- [x] Mana (regen, perfect-dodge and kill refills) and the 3 Noor skills (burst, swallow sparks, blue-eye ward)
- [x] Enemies from the data `maze.gd` makes: smoke, lantern, shisha, ghoul, kite (with wind-up telegraphs), elites with traits and armour; roof dogs (boop them) and shai glasses (heal)
- [x] Boss Al-Mansi with the web 0.6 three phases; wakes on the exit building's roof in Giza and seals the exit doors until beaten
- [x] Damage, armour, life trail, perfect dodge, death (shows the cause in English/Masri, then replays the district with the same seed until Phase 4 adds the run loop)
- [x] Combat HUD (`scenes/hud_bars.gd`): life and mana bars, weapon / throwable / skill slots with cooldowns, combo, boss bar, floating numbers at full resolution
- [x] Tests: swing damage, counter, heavy, Noor burst, hurt, perfect dodge, death cause, boss spawn and defeat (52 tests in all)
- [ ] Rumble through `Settings.rumble` (rumble works; the on/off setting comes with the settings menu in Phase 4)
- [x] Hit sounds (Phase 6); kites, dogs and teas drawn like the web

### Phase 4: run loop
- [x] Districts, route choice by exit door (or at the first kiosk), loops ("Next night"), daily seed (today's date)
- [x] Deliver (speed bonus, noor banking), kiosk stop: Am Sayed's stall (shai, koshary, weapon swap, reroll, extra perk, haggle) priced in Masri money (gineih, big bareeza), and a free perk from the 18 web perks (3, or 4 with "Kiosk regular")
- [x] Workshop (`META_DEF`, all 13 upgrades, bought with banked noor)
- [x] `autoload/save.gd` (`user://save.json` with the web's `meta` field names, settings in `user://settings.cfg`)
- [x] Settings menu (music, sfx, shake, flash, rumble, speed); shake, rumble and speed already work, music and sfx wait for Phase 6
- [x] Title, pause (Esc / Start), death beat, the receipt screen with score and best, run log + CSV export (`user://sotouhy-runs.csv`)
- [x] Flow test `tests/flow_test.tscn` drives the real main scene: workshop, a run, deliver, kiosk, shop, perk, route, death, receipt, log, charm (16 checks)
- [ ] Bot test: 30 seeded runs reach the deliver state (needs a pathing bot; the web's `tests/levels.js` covers the same mazes, so this is low priority)
- [x] Reduced flashing softens enemy and kite flashes, hit pops and the charge glow, and Nour goes see-through instead of blinking

### Phase 5: UI, Arabic, story
- [x] Title, HUD (life, mana, trail), kiosk, shop, over, pause screens (`scenes/menus.gd`, `scenes/hud_bars.gd`)
- [x] Data helpers `nm()`/`dsc()` and `Lang.t()`; decision: no `strings.csv`/`TranslationServer`, strings stay next to the code in both languages like the web's `tr()`
- [x] Arabic theme fonts + RTL `layout_direction`; English theme fonts
- [x] Test: every table entry and all 64 story lines have English and Masri text (`test_strings`)
- [x] Story cards (`playStory`): prologue on the first run, district intros on first visit, the boss cards the first time he wakes, the ending, epilogue lines and the true ending
- [x] Sketched cutscene art: `scenes/story_art.gd` (ported in Phase 7)
- [x] Notebook (12 pages, all unlock conditions from the web) on the title screen; radio lines at the kiosk, Mona's call when a district starts, Am Sayed or Mona on the death receipt
- [x] Pad glyphs (Xbox / PlayStation) in hints and HUD slots
- [x] Remappable controls screen (Settings → Controls, keyboard and pad buttons; `Controls.rebind` and `rebind_button`, saved under [keys] and [pad] in settings.cfg)
- [x] Touch controls (`scenes/touch_pad.gd`, Phase 8): shown only on touch screens; each button presses the same input action as the keyboard
- [ ] Native Egyptian speaker review done (the lines are the web's, already in Masri)

### Phase 6: audio
- [x] `tools/render_audio.js`: copies the web's audio section into headless Chromium and renders with an OfflineAudioContext (same synthesis, note for note). One seamless 32-bar loop per track (the ring-out is mixed back into the start), OGG q3. Run it again whenever the web music changes; it takes about 11 minutes. Needs Playwright's Chromium and ffmpeg
- [x] Tracks: the 4 district themes in their "auto" station style (sha'bi, takht, tarab, mahraganat), each as an explore stem and a fight stem, plus boss, title and kiosk (11 files, 11 MB)
- [x] `autoload/audio.gd` (autoload `Audio`): synced explore/fight stems crossfaded by how many afareet are near (Music.combat on the web), track crossfades, music and sfx volume from settings
- [x] All 20 sfx rendered and wired to the game events, with pitch variation (rp() on the web)
- [x] Godot audio buses made in code: "Music" with a low-pass filter for room muffling (3200 Hz indoors, 950 Hz underground, like `G.room`), "SFX" with a reverb that echoes underground. The mix inside each track is still baked
- [x] Radio: 8 stations as one track each (`audio/music/st_*.ogg`, `node tools/render_audio.js st_`), N or L3 or Settings to switch, DJ line on screen, saved station. Decision: one track per station (each with one district's tune) instead of 32, to keep the download small (music is 18 MB now)
- [ ] Size budget for web and Android (music is 11 MB now)

### Phase 7: polish
- [x] Parallax skylines (`scripts/backdrop.gd`, a port of `genLayers`: dithered sky, stars, orb, far skyline with each district's landmark, haze, mid layer, near roofs and cables). Built once per district as cached draw lists, moved with the web's parallax numbers. Not `Parallax2D`: the hand-rolled version matches the web's maths exactly. No foreground blur yet
- [x] Darkness + lights (`scripts/lights.gd`: `CanvasModulate` + a pool of 14 additive `PointLight2D`, same sources and radii as `drawLights`)
- [x] Fog, rays, glow, motes, vignette (vignette is a tiny shader using `SCREEN_UV`). Grain not yet
- [x] Room art (`scripts/cell_art.gd`), kiosks, chests, key, locks, lamps, exit doors with the light beam, clotheslines with sag (`room.gd`)
- [x] Rim light shader with district colours (`shaders/rim.gdshader` on Nour's sprite and the combat layer; off in Light graphics)
- [x] Cinematic intro and deliver cards (both languages, warning line), iris, letterbox bars, camera push-in (`main.zoom`, the web's `cam.z`), camera pan to the door, speed lines (`scenes/cine.gd`, cards in `hud.gd`). Slow motion was already there
- [x] Sketched story art: `scenes/story_art.gd` ports `SCENES`, `sketch()` and `skDraw()` (all 15 scenes, paper, stroke-by-stroke draw-in, line boil)
- [x] Pigeons: flying flocks (hurt 8, roll through to scatter) and perched pigeons on huts (`combat.gd` `_upd_birds`)
- [ ] Rim light shader, particles polish, foreground blur. (Grain: the web defines `drawGrain` but never calls it, so it's skipped. Poles and street cables belong to the old non-maze levels, so they're skipped too)
- [x] Light graphics mode (setting "Light graphics": no fog, rays, glow or motes)
- [ ] 60 fps on a mid-range Android phone

### Phase 8: export
- [x] Export presets for Windows, Linux, Web and Android (`godot/export_presets.cfg`, builds go to `build/`, which git ignores)
- [x] Windows + Linux builds export; the Linux build was run and screenshotted here (the Windows exe still needs a run on a Windows PC)
- [x] Web build (threads off) exports and runs in Chromium here. Arabic and symbols needed a font fallback (DejaVu Sans Bold, set in `Lang._font_fallbacks()`), because the web has no system fonts
- [ ] Web build tested on GitHub Pages or itch.io
- [x] Touch controls, Android back button = pause, phone vibration on strong hits, landscape lock, ETC2/ASTC textures, light graphics by default on phones
- [ ] Android build tested on a real phone (needs JDK 17, the Android SDK and a keystore on Hisham's PC; see §9)
- [x] `.github/workflows/godot.yml` (headless tests, runs only on `godot/**` changes)
- [ ] Real Xbox and PS pads tested on PC

### Phase 9: release
- [x] itch.io release package for 0.7.0: builds, cover, screenshots, store text and upload steps (`docs/itch/`). Hisham does the upload
- [ ] Steam page, GodotSteam achievements, demo
- [x] Decision recorded: the web version is frozen at 0.6.0, and the Godot version is the main game (0.7.0)

## 12. Port log
Add one line per work session, newest at the bottom: date, who (Hisham / which AI), what was done, what's next, and any decision changed.

| Date | Who | What | Next |
|---|---|---|---|
| 2026-11-30 | Claude | Wrote this plan against web 0.5.0. No Godot code yet. | Phase 0: install Godot, record the version here, do the 2D tutorial. |
| 2026-11-30 | Claude | **Pinned Godot 4.7.2** (newest stable). Phase 0 and Phase 1 done: `godot/` project, fonts, sprite sync, `tools/export_data.js`, RNG port with parity test, Nour's movement ported from `step()`, three room strips (roofs, interiors, underground) from the real templates, camera, HUD in English/Masri with RTL, 28 headless tests passing, `godot.yml` CI. Flat placeholder art. Decision: input actions are defined in code (`autoload/controls.gd`) rather than in project settings, to keep them readable and remappable. Decision: the web data hook may not be needed, because `export_data.js` reads table literals from the source text. | Hisham: install Godot 4.7.2, play the slice side by side with the web game and report any feel difference. Next AI: Phase 2 (port `genMaze` into `scripts/maze.gd`, export more tables, maze parity test against web seeds 1–20). |
| 2026-11-30 | Hisham (via Claude) | **Decision changed: the web game is frozen at 0.6.0.** All new features go to Godot from now on. The web stays live as the playable demo, and its content tables (exported with `tools/export_data.js`) stay the reference for porting, but nobody adds content there. This replaces the "parity rule" in §7 and risk 5 (double maintenance). | Phase 2 waits until Hisham has connected his desktop and run the slice. |
| 2026-11-30 | Claude | **Phase 2 done.** `scripts/maze.gd` ports `genMaze` line by line; 28 of 28 reference mazes are identical to the web. `main.gd` now plays real district mazes: key, vault lock, chests, kiosks, kiosk travel, exit doors and the route, minimap and map screen (`scenes/map_view.gd`), district intro card. Tests: 40 passing. Controls changed: Tab / View opens the map (as on the web), N / RB new night, 1–4 jump to a district, T language. | Phase 3: combat (port `WEAPONS`, `startSwing`/`updAttack`, enemies from the data `maze.gd` already makes, the boss). |
| 2026-11-30 | Claude | **Phase 3 done.** `scripts/combat.gd` ports onAttack, updAttack, damageEnemy, killEnemy, comboHit, hurt, updEnemies, updBoss, updProj, crates, cracked walls, items, dogs and shai from web 0.6.0 with the web's numbers. New tables exported: weapons, seconds, skills, causes_ar, shouts. Combat HUD in `scenes/hud_bars.gd`. Controls added: J/X attack, K/C throw, Q/I/V skill (pad: X/□, Y/△ or LB, RB/R1 or LT). Testing helpers N, R, T, 1–4 are keyboard only now; B wakes the Giza boss. Dying replays the district (same seed) until Phase 4. Screenshot flags `--boss` and `--frames=N`. Note: `trait` is a reserved word in GDScript 4.7, so the enemy field is read with `e.get("trait")`. Tests: 52 passing. | Phase 4: the run loop (deliveries bank noor, kiosk perks, workshop, saves, settings, death screen and run log). |
| 2026-11-30 | Claude | **Phase 4 done.** The run loop: title screen, workshop, settings, pause, deliver with noor banking and speed bonus, Am Sayed's kiosk (stall + free perk + route choice), death beat, receipt with score/best, run log and CSV export. All 18 perks and 13 workshop upgrades work (perk effects in `nour.gd`, `combat.gd`, `main.gd`). New: `autoload/save.gd` (autoload `Save`), `scenes/menus.gd` (every menu, built in code, keyboard/mouse/pad through focus), `tests/flow_test.tscn` (16 checks, needs autoloads so it runs as a scene; added to CI). New tables exported: meta_def, perks, shop, shop_say, routes. Testing keys still work during play (N, 1–4, B, R). Screenshot flag `--menu=title|kiosk|over|workshop`. Decision: menus are plain Godot Controls made in code (no .tscn per screen) so an AI can read and change them in one file. | Phase 5: story and notebook (STORY cards, the notebook pages, Am Sayed/Mona radio lines), then the UI polish. |
| 2026-11-30 | Claude | **Phase 5 done** (except remapping, touch and the sketched art). Story cards and Teta's notebook: `scenes/story_art.gd` (placeholder art), story/notebook screens in `menus.gd`, `unlock_page()` and every story trigger in `main.gd` (prologue, district intros, boss cards, ending/epilogue/true ending, Mona's district calls, kiosk and death radio lines, all 12 page conditions). New tables: story, story_who, pages. Tests: 53 unit + 23 flow checks. New `main.state` value `"cut"` while cards show. Screenshot flags `--menu=story|notebook`. | Phase 6: audio (the procedural maqam music as stems or a GDScript synth, and the sfx). |
| 2026-11-30 | Claude | **Phase 6 done** (baked mix, no radio stations yet). `tools/render_audio.js` renders the web's own synth to `godot/audio/` (11 music loops, 20 sfx). `autoload/audio.gd` plays them: district explore/fight stems in sync, boss/title/kiosk tracks, sfx with pitch spread, volumes from settings. Sounds hooked in `nour.gd` (jump, double jump, roll, bounce), `combat.gd` (swing, hit, kill, throw, boom, tell, fire, crate, orb, boop) and `main.gd`/`menus.gd` (land, hurt, coin, pick, deliver, blip). Test: every sound the code asks for has a file. 54 unit + 23 flow checks. | Phase 7: visual polish (facades and room art, the sketched story art, lamps, pigeons, parallax, particles, light). |
| 2026-11-30 | Claude | **Phase 7, part 1.** The city behind the roofs and painted rooms. New `scripts/backdrop.gd` (parallax sky and skylines per district, fog, rays, motes, vignette; layer −1 under the world and a "Front" layer 1 over it), `scripts/cell_art.gd` (buildCell + roomArt, one node per room so only visible rooms draw), `scripts/lights.gd` (darkness by district and room kind with eased transitions, point lights, additive glow). `room.gd` now draws kiosks, chests, key, locks, lamps, doors like the web. Setting "Light graphics" added (`Save.settings.light`). Fixes: `--district` screenshots always showed Downtown (new_run reset it); smoke afreet lunge crashed on `_ov(box, P)` (Nour is a node, now handled). Screenshot flag `--room=in|under`. Gotcha: a `ColorRect` shader in a scaled CanvasLayer inside the SubViewport got wrong `UV`; use `SCREEN_UV` for screen-space effects. 56 unit + 23 flow checks. | Phase 7, part 2: cinematics (intro/deliver cards, iris, deliver zoom, speed lines), the sketched story art, rim light, pigeons and cables, grain. Then Phase 8 (exports, touch, Android). |
| 2026-11-30 | Claude | **Phase 7, part 2.** New `scenes/cine.gd` (letterbox, iris shader, speed lines) in the HUD; district and deliver cards rebuilt like `drawCine` (name, other-language name in orange, subtitle, warning); camera push-in/zoom and door pan in `main.gd`. `scenes/story_art.gd` rewritten as a port of the web sketches. Pigeons in `combat.gd`. Story art is 600×250 (the web's 360×150 scaled ×1.67) so washes clip like the web canvas. Screenshot flag `--menu=deliver`. 59 unit + 23 flow checks. | Rim light (optional), then Phase 8: export presets (Windows, Linux, web, Android), touch controls, 60 fps on a phone. |
| 2026-11-30 | Claude | **Phase 8 (most of it).** `godot/export_presets.cfg` (Windows, Linux, Web with threads off, Android arm64 `io.github.hishamohsen47.sotouhy` 0.7.0). Builds go to `build/` (git-ignored). Linux, Web and Windows exported here; Linux and Web run. New `scenes/touch_pad.gd` (on-screen buttons, only on touch screens; `--touch` forces them for screenshots). Android back = pause, `Input.vibrate_handheld` on strong hits, landscape lock, ETC2/ASTC, light graphics by default on phones. Fix: the web build had no Arabic or symbol glyphs (no system fonts on the web), so `fonts/DejaVuSans-Bold.ttf` is a fallback for every theme font. Gotcha: adding Baloo as a fallback for English made lines taller, so English falls back to DejaVu only. Gotcha: a TouchScreenButton's children still draw when the button hides itself, so the whole pad hides instead. 59 unit + 24 flow checks. | Hisham: export Android and try it on a phone, run the Windows exe, try a real pad. Then Phase 9 (itch.io page) with Hisham's go-ahead. Optional: rim light, remappable controls, radio. |
| 2026-11-30 | Claude | **Phase 9: release 0.7.0 for itch.io.** Hisham approved an itch.io release of the Godot version and dropped the web one. Made `config/version` 0.7.0 (shown on the title), added an app icon (`godot/icon.png`), turned the testing shortcuts off in exported builds (`OS.is_debug_build()`), and hid the Quit button on the web. Roof dogs are now drawn like the web's `drawDog`, and Reduced flashing is wired up (`combat.soft_flash()`). New screenshot flags: `--fight` (stand next to an afreet on a roof and swing), `--nocard`, `--nohud`. Store text, cover, 6 screenshots and upload steps are in `docs/itch/`, and the zips are in the project files under `sateh/itch-godot/`. The web build was checked in Chromium (no console errors). 59 unit + 24 flow checks. | Upgrades: radio station switcher, map waypoints, audio buses with muffling indoors, hit sparks and juice, remappable controls. Android on a real phone. |
| 2026-11-30 | Claude | **Upgrades after 0.7.0** (branch `godot/upgrades-2`). Map waypoints and the guide arrow; Teta's radio with 8 station tracks (`render_audio.js st_`, about 7 MB more); audio buses (music low-pass by room kind, SFX reverb underground); hit sparks, landing dust, rim light shader; remappable keyboard controls (Settings → Controls, `Controls.REBINDABLE`, `rebind`, `reset_keys`; hints and HUD slots read `Controls.key_name`). The debug new-run key is F2 now (N is the radio). New shot flags `--wp`, `--menu=controls`. Gotcha: a GDScript dictionary can't mix `key = v` and `"key": v` styles, and `in` is a keyword, so the room tables use the string style. Gotcha: `var x := a in [...] and ...` can't infer a type; write `var x: bool =`. 59 unit + 29 flow checks. | Release 0.8.0 when Hisham has tried these (new builds, new zips, a devlog on itch.io). Android on a real phone. |
| 2026-11-30 | Claude | **Upgrades, round 3** (branch `godot/upgrades-3`, stacked on `godot/upgrades-2`). New `scenes/stats_view.gd` (charts drawn in `_draw`: tiles, score bars, causes, districts) on a "Your stats and achievements" page; achievements table `Save.ACH` (16, stable ids for GodotSteam later), `Save.award`, `main._ach`, `_check_totals`, `hud.toast`. Godot-only stall items and workshop upgrades live in `main.GODOT_SHOP` / `GODOT_META`, appended after the JSON loads so a re-export never drops them: ful sandwich, blue eye bead, "Am Sayed's friend" (−10% per level, in `menus.stall_price`). Fix: `run.secrets` was never counted (new `combat.secret_found` signal). Shot flag `--menu=stats` fills made-up runs (never saved). 59 unit + 32 flow checks. | Release 0.8.0 after Hisham plays it. Ideas: a mid-boss for Islamic Cairo or Zamalek, a fifth district, GodotSteam. |
| 2026-11-30 | Claude | **Upgrades, round 4: enemies** (branch `godot/upgrades-4`, stacked on `godot/upgrades-3`). New `scripts/extras.gd`: a Godot-only pass after `MazeGen.generate` with its own seeded stream (seed xor `SALT`), so the maze parity test is untouched. It turns some smoke afareet on long floors into **spark afareet** (`type "spark"`, walker branch in `_upd_walker`, projectile kind `spark` that runs along the floor) and some roof lanterns into **laundry wraiths** (`type "wraith"`, `_upd_wraith`; a hit sets `nour.wrap`, which slows Nour down), and sets `lv.mid_pending` in district 2. **El-Ghaffir** (`type "watch"`, `spawn_watchman`, `_upd_watch`, `_watch_down` in combat.gd) uses `combat.boss`, so the HUD bar shows him (`boss.name`); main.gd spawns him near the door and keeps the door shut while he lives. Achievement `watchman`. Shot flag `--mid`. Tests: 59 unit, 39 flow. Screenshot `sateh/godot/screens/upgrade-ghaffir.png`. |
| 2026-11-30 | Claude | **Round 5: story and levels** (same branch). `main.GODOT_STORY` (`ghaffir`, `ghaffir_down`), `WHO.ghaffir`, and `GODOT_PAGES` (a page marked `bonus`, inserted before "name" and skipped by the "name" unlock check). New sketches `_ghaffir` and `_ghaffir_sleep` in `story_art.gd`. `Save.meta.ghaffirSeen` makes the first-meeting cards play once. `extras.gd` picks `lv.event` ("power", "wedding" or "") from its own stream, never in district 1 of night 1. `lights.gd` darkens a power cut (+0.3) and drops lamp and hut lights, `room.gd` draws the lamps unlit, and `combat.kill_enemy` drops wedding coins and confetti. Mona's warning: `main.EVENT_CALL` and `_event_t`. Shot flags `--event=power|wedding` and `--menu=ghaffir|ghaffir_down`. Flow tests: 42. |
| 2026-11-30 | Claude | **Round 6: UI and performance** (same branch). Settings `tells` (attack warnings, default on) and `fps` in `Save.settings`, with rows in `menus.show_settings`. `combat._draw` culls enemies to a view rect around `main.cam_tl`, skips far dogs, and draws the ! over `state == "wind"`. `_upd_parts` caps particles at 600. `hud_bars._edges()` draws the low-life heartbeat and the hurt flash, and `_fps` shows the counter. `menus.show_pause` lists run stats and owned perks. Shot flags `--lowhp` and `--menu=pause`. |
| 2026-11-30 | Claude | **Round 7: sound** (same branch). `tools/render_audio.js` has `sfx2()` (Godot-only sounds built from the web's tone, bell, whoosh and noise blocks) and `SFX2` (zap, whistle, flap, party), plus a `mid` track (`['boss', 'islamic', 'saba']`). Render one with `node tools/render_audio.js zap` (or `mid`), then run `godot --headless --import` so the `.import` files exist. Wired up in combat.gd (spark wind and stomp → zap, wraith drop → flap, whistle, wedding kill → party) and main.gd (`Audio.song("mid")` for El-Ghaffir). Flow tests: 43. |
| 2026-11-30 | Claude | **Round 8** (same branch, after the person said "Upgrade it" again). Brass kettle: `combat.WEAPONS.kettle` (added in `_init`, `burn = true`), `e.burn` ticks in `_upd_enemy`, workshop `kettle` in `main.GODOT_META`, `Save.pool` lists it. Godot-only icons in `sprites/icons_godot.png` (0 kettle, 1 pigeon; index 100+ in `ICON_W` and `_item_icon`). `main.GODOT_PERKS` (pigeon, sabr, sugar) appended to PERKS; Teta's pigeon is `combat.pigeon`, `_upd_pigeon`, `_draw_pigeon`. Setting `cb` (colour-blind friendly) in hud_bars and combat. Shot flags `--kettle` and `--cb`. Gotcha: a float timer counted down by 1/60 steps can end a hair above 0, so tests step past the end. Flow tests: 48. |
| 2026-11-30 | Claude | **Round 9: fixes and polish** (branch `godot/polish-9` from main, after PRs 2–6 merged). New `tests/fuzz_test.tscn`: 4 districts × 6 seeds × 3 events, 12 s of random input each, checks Nour stays in the level, states stay known and no afreet gets a NaN position, and that El-Ghaffir shows up (added to CI). It found no crashes. Fixes: El-Ghaffir now waits in the middle stop of either route (`Extras.apply(..., stage)` with `run.stage`; before, Zamalek runs never met him); he no longer walks over gaps (`_ground_top` check, jumps still cross); the wraith only wraps Nour on a real hit (not one the ward blocked); Teta's pigeon pecks lightly (no hit-stop, shake or knockback each peck). Balance: El-Ghaffir is worth 400 points, with a receipt line. Polish: the pause summary sits above the buttons. Balance, measured over 60 seeds per district: wraiths went from about 1 to 2 per district (lantern conversion 0.6 on roofs and arenas, 0.2 indoors), and Giza's wedding odds now match the others (it was 38% because it has no power cuts). Spark afareet: 2–3 per district on night 1. |
| 2026-12-01 | Claude | **Round 10** (branch `godot/upgrades-10`, stacked on `godot/polish-9`). New `scenes/tips.gd`: `TIPS` (id, en, ar with `{action}` placeholders filled from `Controls.key_name`) and `_due()` conditions, called from `main._physics_process` (not in screenshots); seen ids in `Save.meta.tips`; setting `tips`. Daily twist: `main.DAILY_RULES`, `daily_rule()` (`_daily_seed() % size`), `run.rule` and `combat.rule`; wedding and power force `lv.event`, glass doubles `mul()` and damage taken, pigeons and payday set perks. The title shows the rule under the daily button. Flow tests: 51. |
| 2026-12-01 | Claude | **Round 11** (branch `godot/upgrades-11`, stacked on `godot/upgrades-10`). El-Ghaffir's `lantern` attack when `loop >= 1`: projectile kinds `lamp` (arc) and `pool` (fire on the floor, 3.2 s, 8 damage). `extras.gd` no longer skips elites when converting. Pad rebinding in `controls.gd`: `main_button`, `button_name` (`BTN_XBOX` and `BTN_SONY`), `rebind_button`, saved under `[pad]` in settings.cfg; `menus._input` takes joypad buttons while an action waits. Flow tests: 55. |
| 2026-12-01 | Claude | **Round 12** (branch `godot/upgrades-12`, stacked on `godot/upgrades-11`). Afareet guide: `menus.BEASTS` and `_beast_guide` on the stats page. `combat.kinds`, `combat.seen` and `combat.burn_kills` count per run; `main._bank_beasts` adds them to `Save.meta.beasts`, `meta.met` and `meta.burnKills` when the run ends, and `main._look_around` marks afareet within about 500 px as met. Achievements `sparks20`, `laundry15`, `kettle30`, `twist` (21 in all). `main.GODOT_CAUSES_AR` merges the Godot-only death causes into `causes_ar`. Screenshot flag `--menu=guide`. Checked that the Web, Linux and Windows exports build, and the web build loads in Chromium with no console errors. Flow tests: 59. |
| 2026-12-01 | Claude | **Round 13** (branch `godot/upgrades-13`, stacked on `godot/upgrades-12`). Continue a run: `main._suspend` (called at the top of `start_district` when `run.live`, and in `_show_kiosk` with `kiosk = true`) writes `Save.meta.suspend` (run, di, loop, seed, `NOUR_KEEP`, `COMBAT_KEEP` fields, pigeon); `continue_run` restores it with `Save.ints` (JSON floats back to ints) and calls `start_district` or `_show_kiosk`. `run.live` is set by `start_run` and `replay`, never by the title's backdrop run. `Save.clear_run` in `_on_died` and `_show_over`. Title "Continue" button, pause "Save and go to the title". New enemy `dish` (`extras.gd` last pass, `diff >= 2`, 30% of smoke on floors of 120 px or more, so earlier draws are unchanged): `_upd_walker` branch (slow turn `turn_t`, `wind` aim with `_beam_len` stopping at walls, `beam` 0.35 s, 14 damage), `_draw_dish`. Achievement `dish10` (22), tip `dish`, guide entry, `GODOT_CAUSES_AR`. Shot flags `--dish=wind|beam`, `--menu=continue`. Flow tests: 64. |
| 2026-12-01 | Claude | **Round 14** (branch `godot/upgrades-14`, stacked on `godot/upgrades-13`). Match night: `extras.gd` event `match` (0.4 <= ev < 0.55, so other draws are unchanged); `main._goal_t` (first goal 16–26 s, then every 30–45 s) calls `combat.goal()`: `combat.freeze` (1.6 s, `_upd_enemies` skips every afreet but `boss` and `watch`, stars drawn over them), `nour.rush` (3 s, top speed ×1.35), `combat.fireworks` bursts in `_upd_parts`, sfx `goal` (`render_audio.js` SFX2). `EVENT_CALL.match`, achievement `hattrick` (23). Assist: `Save.settings.assist` 0/1/2, `combat.assist_mul()` used in `hurt` and Nour's fall damage, Settings row. Fuzz test now has 4 events (289 checks, about 55 s). Shot flag `--goal`. Flow tests: 67. |
| 2026-12-01 | Claude | **Round 15** (branch `godot/upgrades-15`, from main after PRs 9–12 merged). New `scenes/photo.gd` (a CanvasLayer at layer 5, `PROCESS_MODE_ALWAYS`; made in `main._ready`, opened from the pause menu): moves `main.cam_tl` and `main.zoom` while the tree stays paused, a screen-texture shader for the film looks and the vignette, a second CanvasLayer for the help line, the grid and the viewfinder marks (hidden while `take()` grabs the viewport). Saves to `user://photos`, or `JavaScriptBridge.download_buffer` on the web. Achievement `photo` (24). Fireworks particles get `glow = true` (a halo in `_draw_front`). Shot flags `--menu=photo`, `--take`. Checked `godot --headless --editor --quit` on a fresh checkout: it rewrites no tracked files. Flow tests: 68. |
| 2026-12-01 | Claude | **Round 16** (branch `godot/upgrades-16`, stacked on `godot/upgrades-15`). Football: `combat.SECONDS.ball` (added in `_init`, cd 2.8, dmg 18), `on_secondary` makes projectile kind `ball` (gravity, bounces off `_ground_top` floors and walls, `hit` list cleared on each bounce, gone after 2.6 s or 6 bounces), drawn in `_draw_front`; half cooldown when `lv.event == "match"`. Workshop entry `ball` in `GODOT_META`, `Save.pool("s")` includes it, icon 102 in `sprites/icons_godot.png` (now 42×14). Achievement `golazo` (25). The fuzz test picks a random throwable. Shot flag `--ball`. Flow tests: 70. |
| 2026-12-01 | Claude | **Round 17** (branch `godot/upgrades-17`, stacked on `godot/upgrades-16`). Second full boss En-Nadaha: `combat.spawn_boss` calls `spawn_nadaha` when `loop % 2 == 1`; `_upd_nadaha` (states rise, idle, wind, call, mist, water, rec; `phase` 2 at half life), projectile kinds `mist` and `ripple`, `_nadaha_down`, `_draw_nadaha`, `combat.is_boss()` (no knockback, no goal freeze, no small life bar), `nadaha_kills` (score 1500, receipt line, `COMBAT_KEEP`). `main.gd`: song `nadaha` (`render_audio.js` MUSIC), `GODOT_STORY.nadaha` / `nadaha_down` (story_art `_nadaha`, `_nadaha_river`), `WHO.nadaha`, bonus page `nadaha`, door message, `Save.meta.nadahaSeen`. Achievement `nadaha` (26), guide entry, 3 death causes. Fuzz: odd seeds play Giza on night 2 and meet her. Shot flags `--nadaha`, `--menu=nadaha|nadaha_down`. Flow tests: 72. |
| 2026-12-01 | Claude | **Round 18** (branch `godot/upgrades-18`, stacked on `godot/upgrades-17`). **Hero renamed Nour → Abu Saree (أبو سريع)** at Hisham's request: every player-facing string (`data/story.json`, `data/story_who.json` via `hero()` in `tools/export_data.js`, so CI's re-export check stays clean; En-Nadaha's call in `main.gd`/`combat.gd`), comments, tests and docs (STORY, DESIGN, README, AI_CONTEXT). Code identifiers stay (`nour`, `nour.gd`, `NOUR_KEEP`, node `Nour`). The noor currency (نور, light) is unchanged. **Teta's challenges:** `main.HEAT` (tough, hitters, notea, dark, rush), `heat_on()`/`toggle_heat()` on `Save.meta.heat`, copied to `run.heat` and `combat.heat` in `new_run` (empty on daily runs), kept in `COMBAT_KEEP`. `combat._tough(e)` ×1.5 life in `reset` and the three boss spawns; hurt ×1.3; `_upd_enemies(dt*1.2)`; kiosk skips the heal; `lvd.event = "power"` unless storm. `score() = base_score() × heat_mul` (1 + 0.2 each), receipt line, log/CSV column `heat`. `menus.show_challenges()` + title button. Achievement `teta3` (27). | Hisham: try a run with 2–3 challenges; say if the name should be spelled differently in English. Next AI: package 0.8.0 once Hisham has played. |
| 2026-12-01 | Claude | **Round 19** (branch `godot/upgrades-19`, from main), a big round. **Abu Rigl Maslukha** (`type = "rigl"`): `extras.gd` converts smoke afareet on floors at least 180 px wide when diff >= 1, in a pass appended last. `combat._upd_walker` branch: wind (crouch), leap (vy -720, vx aimed at Abu Saree and clamped to its own floor), slam (a 140 px box, only if Abu Saree is on the ground), rec. `leap` is exempt from the floor clamp and the hurt state. Drawn by `_draw_rigl`. **Fanous** `WEAPONS.fanous` (`stun`, `light`): the last combo hit calls `combat.stun(e, 1.2)`. A generic `e.stun` in `_upd_enemy` holds an afreet (with gravity for walkers) and is drawn with stars. `lights.gd` widens the light hole and adds a warm glow. Icon 103 in `icons_godot.png` (now 56×14), `GODOT_META.fanous` (80), `Save.pool`. **Ramadan night** `lv.event = "ramadan"` when 0.55 <= ev < 0.68 (same draw, so other events are unchanged). `main._iftar_t` (22 s, then every 55 s) calls `combat.iftar()`, which stuns afareet within 900 px for 2.5 s and sets off fireworks. `combat.iftars` counts booms for the `iftar` achievement. Song `ramadan` (`['sufi','kiosk','bayati']`, in FIGHT) and sfx2 `cannon` in `render_audio.js`. Garlands come from `backdrop.event` (own RNG) and fawanees from the lamps in `room.gd`. **Story:** `GODOT_STORY.nickname`, shown once in `_show_kiosk` after the first delivery (`Save.meta.nickSeen`). Art scenes `bread`, `rigl`, `ramadan` in `story_art.gd`. Bonus pages `abusaree`, `rigl`, `ramadan`. Achievements `bogeyman`, `iftar` (30 total). Shot flags `--rigl=wind|leap|rec`, `--fanous`, `--event=ramadan`, `--menu=nickname|ramadan_card|rigl_card`. Tests: flow 88, fuzz 289 (even seeds play Ramadan instead of the wedding; fanous among the random weapons). | Hisham: meet Abu Rigl in Islamic Cairo, try the fanous in a power cut, and watch for a Ramadan night. Next AI: package 0.8.0 once Hisham has played. |
| 2026-12-01 | Claude | **Round 20** (branch `godot/upgrades-20`, stacked on `godot/upgrades-19`). **Teta's flock** `SKILLS.flock` (added in `combat._init`; cost 45, dmg 16): `on_skill` makes 9 `flock` projectiles that start behind Abu Saree and fly ahead, each with its own `hit` list. HUD/item icon 101 (the pigeon). **Haunted pigeon tower** `type = "tower"`: `extras.gd` converts smoke afareet on roof/arena cells (30%, diff >= 1) in a pass appended last. `_upd_walker` branch: idle, wind (coo), rec. `dive` projectiles climb for 0.35 s, then lock their aim at Abu Saree once and dive in a line. Armoured (no knockback). Drawn by `_draw_tower`. **Side orders** `lv.side = {x, y, got, done, k}`: `main._setup_side()` (own RNG; needs 2+ kiosks and a coin outside the first room and the target kiosk's room), `_upd_side()` from `_upd_maze`. Rewards: coins +25, noor +12, `run.sides`, `Save.meta.sides`, score +300 each. Drawn in `combat._draw`; orange square on `map_view`. Achievements `sides5`, `coop10` (32). CSV column `sides`. Shot flags `--tower`, `--flock`. Flow test 95. | Hisham: try the flock skill, break a pigeon tower, and follow a side order on the map. Next AI: package 0.8.0 once Hisham has played. |
| 2026-12-01 | Claude | **Round 21** (branch `godot/upgrades-21`, stacked on `godot/upgrades-20`). **Rain night** `lv.event = "rain"` when 0.68 <= ev < 0.78 and the district has no storm. In `nour.gd`, ground friction ×0.3. `backdrop.gd` draws a `rain` node on the front layer and a lightning `flash` (`soft` = Reduced flashing). `main._bolt_t` (6 s, then every 9–18 s) plays sfx2 `thunder` and counts `combat.thunders` toward the `storm` achievement. Fire projectiles die after 0.9 s. **Clay pot** `SECONDS.qulla` (cd 3.2, dmg 14): a `qulla` projectile arcs and splashes within 80 px, setting `e.slow = 3` (handled at the top of `_upd_enemy`: dt ×0.5, so timers slow too), clearing burning and killing nearby `fire`/`lamp` projectiles. Icon 104 (`icons_godot.png` now 70×14), `GODOT_META.qulla` (50), `Save.pool("s")`. **Perks** `runner` (max speed ×1.12 in `nour.gd`) and `khamsa` (1/6 chance in `hurt`). Achievement `storm` (33). Shot flag `--qulla`. Tests: flow 100; fuzz even seeds play rain instead of the match, with the clay pot among the throwables. | Hisham: play a rain night, and try the clay pot on a lantern. Next AI: package 0.8.0 once Hisham has played. |
| 2026-12-01 | Claude | **Round 22** (branch `godot/upgrades-22`, from main). **Controller fix:** `Controls._pad_ui()` adds JOY_BUTTON_A to `ui_accept` and JOY_BUTTON_B to `ui_cancel` (they only had keys, so menus moved with the pad but could not confirm or go back); `menus._open` adds a pad hint label when `Controls.pad_kind() != ""`. **Air dash:** `nour.air_dashes` counts dashes since leaving the ground, `air_dash_max()` is 1, or 2 with `perks.dash`; reset on landing and by the slam bounce. **Dash strike:** `combat.on_attack` during a dash ends it and starts swing 0 with `atk.dash = true`; damage ×1.5, crit, gold `lv.fx` ring. **Afterimages:** `nour.ghosts` + `_ghost_step()` + `_draw()` (Node2D draws under its Sprite child). **Sky life:** `backdrop.sky_life` (flock, star, plane; randf, cosmetic) drawn in `_draw_sky_fx`. **Graffiti:** `main._setup_tags()` (2 per maze district at coin spots in other cells than the start and the side order, own rng stream), `_upd_tags()` (dash within 64×38 px sprays it: `run.tags`, `Save.meta.tags`, +6 noor, +100 score, receipt line), `combat._draw_tags()` in Lalezar; `TAG_WORDS`/`TAG_COLS` in main.gd; sfx `spray` (render_audio.js SFX2); achievement `tags12`; tip `airdash`. Shot flag `--tags`. The unit test for "no roll in the air" now checks one free air dash and no second. |
| 2026-12-01 | Claude | **Round 23** (branch `godot/upgrades-23`, stacked on `godot/upgrades-22`). Design lessons from action roguelites (opt-in risk for reward, rewarding aggressive flow), all original. **Hexed parcel:** `main._setup_hex()` (own rng stream, 50% of maze districts except district 1 on night 1, at a coin spot in a cell without a tag or the side order), `_hex_near()`, `open_hex()` (↓ in `_unhandled_input`, before kiosk travel), `hex_kills()` 8 / 10; `nour.curse` counts down in `combat.kill_enemy`; in `combat.hurt` a hexed hit does `max(d, hp)` with cause "The hex caught up with you" (charm still saves). Drawn in `combat._draw` (parcel) and `nour._draw` (wisps and eye); HUD text and violet edges in `hud_bars.gd`. **Kill streak:** `combat.streak/streak_t/best_streak`, `STREAK_T` 3 s, `_streak_kill()` rewards at 3, 6, 10 and every 5 after; reset by a hit that lands. **Spirit column:** `combat._soul(e)` adds an `lv.fx` kind `pillar` plus embers. Sfx `hex`, `zaghrouta` (render_audio.js SFX2). Achievements `unhexed`, `zaghrouta`. Shot flag `--hex`. |
| 2026-12-01 | Claude | **Round 24** (branch `godot/upgrades-24`, stacked on `godot/upgrades-23`). Build variety and readability. **Craft marks:** `combat.MARKS` (hot, sharp, heavy, lucky, thirsty with en/ar names and descriptions), `roll_mark(r, k)` (60% marked), `weapon_label(id, mark)`. Weapon items get `it.mark` lazily in `_upd_items` (randf, after generation, like chest money); picking up swaps `P.mark` with `it.mark`. Effects in `_upd_attack` (sharp counts `P.mark_n`, heavy ×1.1 dmg and ×1.5 kb, thirsty +2.5 mana, hot `e.burn` 1.5 s) and `kill_enemy` (lucky: 60% extra coin). Drawn as the floor item glow and arc, an inner swing arc (hot sheds embers), and a gem on the HUD weapon slot. The stall "weapon" always rolls a mark. `NOUR_KEEP` now saves `mark` and `curse`. **Shadows:** `combat._draw_shadows(view)` draws ellipses under grounded afareet (not kites, lanterns, wraiths or towers) and under Abu Saree, projected to the floor below in the air. Shot flag `--mark=<id>`. |
| 2026-12-01 | Claude | **Round 25** (branch `godot/upgrades-25`, from main). Time pressure and rooftop life. **Express chest:** `main._setup_express()` marks the small chest farthest from `lv.spawn` (at least 600 px) with `express`, `limit = clamp(d / 120 + 22, 35, 95)` and `left`; `_upd_express(dt)` counts down and sets `shut`; `_upd_maze` skips shut chests; `open_chest` adds the bonus (`run.express`, `Save.meta.express`, ach `express5`). Drawn by `combat._draw_express()` (countdown ring, shutter creeping down, padlocked shutter), a gold dot in `map_view.gd`, a timer in `hud_bars.gd`. **Cats:** `main._setup_cats()` (own rng stream, 1–3 cats dropped from coin spots to the roof below), `_upd_cats(dt)` (states sit/run/gone; petting is 0.8 s standing still within 34 px, +3 life, sfx `purr`, heart particles `heart = true`; dashing, attacking, running fast or an afreet within 90 px makes them bolt), `combat._draw_cats()` with `CAT_COLS`; ach `cats10`. **Footwork:** `combat._feet_fx(dt)` from `update()`. Shot flag `--cats`. |
| 2026-12-01 | Claude | **Round 26** (branch `godot/upgrades-26`, stacked on `godot/upgrades-25`). A challenge room in the spirit of action-roguelite combat trials, original to the roofs. **Rooftop arena:** `main._setup_arena()` (own rng stream, 55% of maze districts, a coin spot dropped to a roof with 300 px of flat open tiles, not in the start cell) stores `lv.arena = {x, y, st, wave, t, l, r, msg}`; `_arena_near()` + `start_arena()` (↓ in `_unhandled_input`, checked before the hexed parcel); `_arena_wave()` spawns `ARENA_WAVES` [2, 3, 4] (+1 after night 1) smoke/lantern/ghoul afareet tagged `arena = true`, bounded to the posts, through `combat._tough`, with `lv.fx` kind `portal`; `_upd_arena(dt)` forfeits if you leave the posts by 30 px or fall 120 px, starts the next wave 1 s after a wave is cleared, and on the last pays 40×mult money, 20 noor and drops a weapon item with a random craft mark (`run.arenas`, `Save.meta.arenas`, ach `arena3`). Drawn by `combat._draw_arena()`. Shot flag `--arena` (waits until Abu Saree is on the ground). |
| 2026-12-01 | Claude | **Round 27** (branch `godot/upgrades-27`, from main). Environmental tactics. **Gas cylinders:** `main._setup_gas()` (own rng stream, 1–3 per district, dropped from coin spots to the roof, at least 300 px from the spawn) fills `lv.gas` with `{x, y, st, t, fuse}`. `combat._upd_attack` ignites one the swing touches (`gas_box`), `_upd_gas` also ignites on enemy `fire` projectiles, hisses (`st = "hiss"`), then `_gas_blast()`: 40×(1+0.25·loop) to afareet within 110 px, `hurt(…, "Caught in a gas blast", 18)` within 80 px, crates broken, nearby cylinders ignited with a 0.35 s fuse, ach `gasboom` for 3 kills. Drawn by `_draw_gas()`. Shot flag `--gas` (waits until Abu Saree is on the ground). |
| 2026-12-01 | Claude | **Round 28** (branch `godot/upgrades-28`, stacked on 27). **Phantom tuk-tuk:** `extras.gd` converts some smoke walkers on runs ≥260 px (diff ≥1, 12%) to `type = "tuktuk"` (46×36); `combat._upd_walker` idle → wind (sfx `honk`, level and within 440) → charge (±520, 600 elite; `hurt(…, "Run over by a phantom tuk-tuk", 16)`; armored) → rec 1.5 s; drawn by `_draw_tuktuk`; page/tip/BEASTS entry, ach `tuktuk5` (41). **Perks** `fuse` (blast radius 165, no self-damage) and `drum` (streak_t ×5/3). **Receipt** adds arenas ×250, express ×100, best streak. **Sketchbook:** `menus.show_sketchbook(tab, back)` with `PEOPLE`, `BEAST_SC`, `GUIDE` (bilingual, `{action}` keys via `_keys`), `person_known(id)`; new StoryArt scenes teta, cat, a_* per afreet. Shot flags `--tuktuk=wind|charge|rec`, `--menu=sketchbook|sketch_afareet|sketch_guide`. |
| 2026-12-01 | Claude | **Round 29** (branch `godot/upgrades-29`, from main). **Three Godot-only districts** (indices 4–6, appended after `data/districts.json` because CI re-exports it): `main.GODOT_DISTRICTS` (Maadi, Helwan, El-Shobak El-Gharbi; extra fields `like` = web district whose room templates `maze.gd` borrows, `flavor` = afareet pass in `extras.gd` (dish / sha3bi = tuktuk+spark / rif = tower+rigl), `far_h`/`mid_h` = backdrop heights), maze sizes appended in `_ready` (6×3, 5×4, 7×2), `GODOT_ROUTES`, `GODOT_STORY_DIST`, `GODOT_CALLS`, new `monaRoute`. **Fork:** `main._pick_doors()` (own stream) sets Downtown's two `exits[].to` to two of `MIDDLE = [1, 2, 4, 5, 6]`; `combat._draw_door_signs()` hangs a bilingual sign over each. **Backdrop:** `backdrop.gd` far-layer landmarks by name plus `_godot_mid()` on its own stream (villas+pools, rebar blocks+washing, mud houses+pigeon towers+palms). **Music:** `tools/render_audio.js` adds maqamat rast and ajam and tracks maadi/helwan/shobak (+ fight); `Audio.DISTRICT_SONGS` has 7. Ach `beyond` (42, `Save.meta.newd`). El-Ghaffir guards any middle district. Fuzz now covers 7 districts (505 checks). Shot flags `--district=0..6`, `--doors`. |
| 2026-12-01 | Claude | **Round 30** (branch `godot/upgrades-30`, from main). District props: `main._setup_props()` (own stream, up to 5, kind from `PROP_OF[D.flavor]`: sha3bi → `vent`, dish → `pool`, rif → `hay`; whole width on roof with open air) fills `lv.props` with `{kind, x, y, w, t, on, used, wob}`. `combat._upd_props()`: vent cycle `VENT_CYCLE` 3.2 s, on for `VENT_ON` 0.9 s, launches vy −900 and resets air dashes, 6 damage + knock-up to walkers; pool heals 4/s as whole points up to 15 per pool (`o.t`); hay bounces vy −720 on landing, and `_upd_attack` spills 4×mult coins once. `_draw_props()`. Ach `local` via `_prop_used()` (`Save.meta.props`), 43 achs. SFX2 `steam`, `splash`. Tip `props`. Shot flag `--props`. |
| 2026-12-01 | Claude | **Play online** (branch `godot/play-online`). `.github/workflows/pages.yml`: on push to `main`, installs Godot 4.7.2, pulls only `web_nothreads_release/debug.zip` out of the export-template `.tpz` (cached), exports preset "Web" (`thread_support=false`, so GitHub Pages needs no COOP/COEP headers; checked in Chromium served with no special headers), copies `game/` to `/classic/`, and deploys with `actions/deploy-pages`. Needs Settings → Pages → Source "GitHub Actions" once. |
| 2026-12-01 | Codex | **Round 31.** Added ten weapons and three throwables in `scripts/workshop_gear.gd`, with bilingual Workshop unlocks and shared pixel art. Revealed rooftop landmarks now appear on the map, and route cards describe their gameplay uses. | Playtest gear balance and landmark readability. |
| 2026-12-02 | Codex | **Round 37.** Added the Nile relay trial in Zamalek and a wave and objective display for all signature trials. The relay uses the existing trial reward and save flow. | Check relay readability and combat balance in a full run. |
| 2026-12-02 | Codex | **Round 38.** Unified map and minimap waypoint display, kept markers for unclaimed trial prizes, and cleaned up surviving wave enemies after a forfeit. | Check a full run with touch controls and a controller. |
| 2026-12-02 | Codex | **Round 39.** Added an upward cursor control to the touch map, trimmed the controls shown in each map mode, and labeled where a saved run resumes. | Verify the touch map and Continue on a phone. |
| 2026-12-02 | Codex | **Round 40.** Added the Lantern roof trial in Islamic Cairo, with two rooftop lanterns, two enemy waves, and a bonus notebook page. | Check that both lanterns are easy to spot from the center of the roof. |
| 2026-12-02 | Codex | **Round 41.** Updated skyline colors and façades across seven districts, with parallax clouds on standard graphics, new façade details in playable rooms, and clearer delivery doors and trial lights. | Compare outdoor and indoor screenshots and check Light graphics. |
| 2026-12-02 | Codex | **Round 42.** Added distinct El-Ghaffir warning glyphs, a sweep preview drawn from the collision range, and layered melee and Noor trails. | Check the sweep cue and shot trails in busy fights with Reduced Flashing enabled. |
| 2026-12-02 | Codex | **Round 43.** Refreshed map panels and marker shapes, added a bilingual map key, and made the current-room outline steady. | Check the map on desktop and with the touch pad visible. |
| 2026-12-02 | Codex | **Round 44.** Added the Moon Mirror Roof trial in Giza, a bonus notebook page, movement accents for Abu Saree and afareet, and distinct critical and ranged effects. | Check mirror placement, reward restoration, and effect readability. |
| 2026-12-07 | Codex | **Round 81** (from merged main after Round 80). Added a bilingual District Journal for all destinations. Status, checklist counts and Noor rewards derive from the active save profile and existing route endings. Home and Pause open the journal; from Pause, a known current objective can be marked on the ordinary map and the run resumes with the map open. Unexplored targets remain hidden. | Check all three statuses and a partial checklist in both languages. From Pause, mark a known kiosk/trial/chest target and confirm the map waypoint; confirm no button appears for a hidden target. |
| 2026-12-12 | Codex | **Round 90.** Touch controls use the 960x540 HUD-space player position to ease each visible button and the left stick to 22% alpha when overlapping Abu Saree, then recover smoothly across a 30 px margin. Per-control texture radius keeps 44 px controls distinct; map/inactive states reset alpha. Full suite: 101 unit, 1,111 flow and 1,009 fuzz checks passed; all four smoke presets reported ready. | Hisham: verify on a phone at 960x540 and 1280x720 in English and Masri; overlap the left stick and a right-side action, then confirm both still respond. |

| 2026-12-12 | Codex | **Round 91.** Evidence-led quality rebuild, no new content or balance changes. Added test teardown, memory instrumentation, exact recovery/Express boundaries, skipped Supplies, invalid Continue values and six bilingual prop-guidance regressions. Fixed obsolete steam/hay launch instructions for Helwan, El-Shobak, the pump, trials and Local knowledge; combat changes are comments only. Full suite: 102 unit, 1,138 flow, 1,347 fuzz assertions passed, four smoke presets ready, exit 0, 236.8s, no script/parse errors or shutdown warnings. 336 fuzz snapshots: Godot static memory 63-74.6 MiB; objects 1962-2162; resources 63-65; nodes 121-140; zero orphan nodes. Headless fuzz excludes audio; earlier ~4.1 GB report is not verified physical/private RAM (a later sample showed ~4.2 GB virtual address space). Rendered seed 3, RTX 3060 Ti, audio enabled: 10s warm-up + 20s measurement per configuration, one restart each. Standard 720p/1080p/1440p: 119.02/118.69/118.59 FPS, sampled working set 263/341/350 MiB, p95 frame time 8.60/8.72/8.77 ms; 1440p Light 118.95 FPS, 337 MiB, p95 8.64 ms. 1440p render target correct; OS window 2560x1410. Approx. 151-154 ms worst frame gaps unattributed; no before/after optimization claim. Six controlled rendered EN/Masri encounters (seeds 3, 42, 65) dodged the ticket, landed a counter, confirmed partner release and both previews. | Hisham: play from spawn through both delivery routes; verify real phone/controller input, Reduced Flashing, colour-blind assistance, audio and longer sessions. Next quality pass: address exceptional Express +10 preview, investigate frame spikes and audio lifetimes, then extend evidence-led audit to existing districts. Routine profiles prioritize 720p Light/Standard, 1080p Standard and 1440p Standard; 1440p Light remains compatible but low priority. |

- Round 58 separates Home from Play and adds proportional movement on a left touch stick, a dedicated Down button, and a player-triggered fullscreen toggle. The game keeps its 16:9 layout and the Android export retains immersive mode.
