# Sotouhy (سطوحي): the Godot 4 port

Work in progress. The full plan, the rules and the resume checklist are in [`../docs/GODOT_PORT.md`](../docs/GODOT_PORT.md).
Godot is the active game. The archived Classic edition lives in `../game/`.

**Engine version: Godot 4.7.2 (standard, not .NET).** Use exactly this version until the port log says otherwise.

## Play it
1. Open Godot 4.7.2. In the Project Manager click **Import**, pick `godot/project.godot`, then **Import & Edit**.
   The first open takes a minute while Godot imports the sprites and fonts.
2. Press **F5** (or the ▶ button at the top right).

Open **Play** from Home to start or continue a run, play the Daily City, or enter practice. Settings, the journal and the guide are available from Home. Use **Fullscreen / windowed** on Home or in Settings. On the web, tap or click it to request fullscreen. The game keeps its aspect ratio on wide screens.

On touch screens, drag the left stick to walk or run. Use ▼ for doors, kiosks, drop-throughs and slams. Weapon and Noor buttons are numbered 1 and 2. Throwing weapons use the same two slots as other weapons. Jump, roll and the health flask have their own buttons. The map switches to directional buttons and releases movement.

| Action | Keyboard | Xbox pad | PlayStation pad |
|---|---|---|---|
| Move | Arrows / WASD | Left stick / d-pad | Left stick / d-pad |
| Jump (hold for higher) | Space / W / ↑ / Z | A | ✕ |
| Roll | Shift / L | B or RT | ○ or R2 |
| Drop through a plank, fast-fall | S / ↓ | Down | Down |
| Weapon 1 (hold for heavy; ↓ in the air to slam) | J / X | X | □ |
| Weapon 2 (hold for heavy; ↓ in the air to slam) | U / H | Y | △ |
| Noor skill 1 (costs mana) | Q / I / V | RB | R1 |
| Noor skill 2 (costs mana) | E / G | LB | L1 |
| Drink health flask | F | R3 | R3 |
| Map | Tab | View | Create |
| Travel (standing at a found kiosk) | S / ↓, then ← → and jump | Down, then ← → and A | Down, then ← → and ✕ |
| New run on a new seed (testing) | N | | |
| Jump to a district (testing) | 1 2 3 4 | | |
| Wake the Giza boss now (testing) | B | | |
| Pause | Esc / P | Menu | Options |
| Menus: move, pick, back | Arrows, Enter, Esc (or the mouse) | D-pad, A, B | D-pad, ✕, ○ |
| English / عربي | T | | |
| Back to the start of the district | R | | |

## What's in it (Phases 1 to 6)
- Sotouhy's movement, ported line by line from `step()` in the web game: run, variable jump, coyote time, jump buffer, wall slide, wall climb and cross jump, roll, ledge mantle, fast-fall, one-way planks, springy clotheslines, satellite dishes, pulley planks, rebar and pits.
- The real seeded district mazes (`scripts/maze.gd`, a port of `genMaze`): the same seed builds exactly the same maze as the web game. Exit doors take you along the route (Downtown → Islamic Cairo or Zamalek → Giza → the next night).
- Teta's key, the locked vault, chests, kiosks and kiosk travel, a minimap and a map screen.
- The web camera (look-ahead and easing), screen shake and rumble.
- A full-resolution HUD in English or Masri with a right-to-left layout and the game's fonts.
- Combat (`scripts/combat.gd`, Phase 3): stick combos, charged heavy, down-slam, counters, hit-stop, throwables, the three Noor skills, mana, perfect dodge; smoke afreets, lanterns, shisha afreets, tank ghouls, kites, elites, roof dogs, shai; the Great Afreet in Giza. Godot-only: spark afareet, laundry wraiths, satellite dish afareet and El-Ghaffir, the mid-boss in the second district, placed by `scripts/extras.gd` after the maze is built (it also picks the district event: power cut, wedding or football match). Life/mana bars and skill slots in `scenes/hud_bars.gd`.
- The run loop (Phase 4): title screen, three deliveries per night, Am Sayed's kiosk between them (a stall priced in gineih and big bareezas, haggling, and one free perk), the route choice, Teta's workshop for permanent upgrades bought with banked noor, the receipt with your score and best, "Next night", the daily city, settings, pause and a run log you can export as CSV.
- The story (Phase 5): the prologue, district intros, the Great Afreet's cards, the ending and the true ending, Mona's radio calls and Am Sayed's lines, and Teta's notebook with 12 pages to unlock (on the title screen). The cutscene pictures are the web's ink sketches, drawn in line by line.
- Music and sound (Phase 6): the web game's maqam music and sound effects, rendered from its own synth into `audio/` by `node tools/render_audio.js`. Each district has an explore stem and a fight stem that crossfade when afareet are near; the boss, title and kiosk have their own tracks.
- Saves in `user://save.json` (on Windows: `%APPDATA%\Godot\app_userdata\Sotouhy\`).
- The art (Phase 7): each district's evening city in parallax behind the roofs (the Downtown tower, Islamic Cairo's domes and minarets, the Nile in Zamalek, the Giza pyramids), painted rooms with their set pieces, fog, light rays, dust, darkness indoors and underground with lamps and lanterns lighting it, cinematic district and delivery cards with an iris wipe and letterbox, pigeons, and a "Light graphics" setting for slow machines.
- Builds and phones (Phase 8): export presets for Windows, Linux, web and Android (Project → Export; step by step in `docs/GODOT_PORT.md` §9), on-screen touch buttons that only appear on touch screens, the Android back button pauses, phones vibrate on big hits and start in light graphics.

## Folders
| Path | What |
|---|---|
| `project.godot` | Project settings (960×540, Compatibility renderer, 120 physics ticks, nearest filtering) |
| `autoload/` | Always-loaded scripts: `lang.gd` (English/Masri), `controls.gd` (input actions, pad type, rumble), `save.gd` (workshop, run log, settings), `audio.gd` (music stems and sounds), `rng.gd` (the web's seeded random) |
| `scenes/` | `main.tscn` (world viewport + HUD), `nour.tscn`, `hud.gd`, `hud_bars.gd` (life, mana, slots, boss bar, floating numbers), `map_view.gd` (minimap and map), `menus.gd` (title, workshop, settings, pause, kiosk, receipt), `photo.gd` (photo mode), `tips.gd` (first-time tips), `stats_view.gd` (charts) |
| `scripts/` | `nour.gd` (movement), `combat.gd` (attacks, enemies, boss, projectiles), `maze.gd` (seeded maze generator), `extras.gd` (Godot-only enemies, mid-boss and district events, added after the maze so parity holds), `room.gd` (draws the level, answers collision questions) |
| `data/` | JSON exported from the web game by `node tools/export_data.js` (and `maze_reference.json` by `tools/export_maze_reference.js`). Don't edit by hand. For `story.json` and `story_who.json`, the exporter swaps the hero's name to Sotouhy in those two (`hero()` in the script), because the frozen web still says Nour |
| `sprites/` | Copied from `game/sprites/` by `node tools/sync_godot_assets.js`. Edit the originals |
| `audio/` | Music loops and sound effects, including recorded foley |
| `fonts/` | Comic Neue, Bangers, Baloo Bhaijaan 2, Lalezar (SIL Open Font License), DejaVu Sans Bold as the fallback for Arabic and symbols in web and phone builds (licences included) |
| `tests/` | `run_tests.gd`, headless tests |

## Tests
From this folder:
```bash
godot --headless --import                              # first time, or after adding files
godot --headless --script res://tests/run_tests.gd     # must end with "0 failed"
godot --headless res://tests/flow_test.tscn            # the run loop through the real game; must end with "0 failed"
godot --headless res://tests/fuzz_test.tscn            # random play in every district and event (about 40 s); must end with "0 failed"
```
On Windows, use the full path to the Godot `.exe`, or use the `_console.exe` that comes in the zip, so you see the output.
CI runs the same tests (`.github/workflows/godot.yml`) whenever `godot/` changes.

Screenshot for checking visuals (needs a display; on a Linux server wrap it in `xvfb-run`):
```bash
godot --rendering-driver opengl3 --resolution 960x540 -- --shot=shot.png --district=1 --seed=7 --lang=ar --run   # --district goes 0–6 (4 Maadi, 5 Helwan, 6 El-Shobak); add --doors for Downtown's two doors and their signs, --props for the district's vent, pool or haystack, --tuktuk=wind|charge|rec for the phantom tuk-tuk, --gas for a gas cylinder blast, --arena for a rooftop arena fight, --cats for rooftop cats and an express chest, --mark=hot|sharp|heavy|lucky|thirsty for a craft-marked weapon, --hex for the hexed parcel, the hex aura and a kill streak, --tags for graffiti walls, a busy sky and an air dash with afterimages, --rigl=wind|leap|rec for Abu Rigl Maslukha, --tower for a haunted pigeon tower, --flock to cast Teta's flock, --qulla to throw the clay pot, --fanous for Teta's fanous, --event=power|wedding|match|ramadan|rain, --menu=nickname|ramadan_card|rigl_card for the new story cards, --menu=sketchbook|sketch_afareet|sketch_guide for Teta's sketchbook, --map for the map, --boss for the Giza boss, --menu=title|kiosk|over|workshop|story|notebook for a menu, --frames=N to wait longer, --touch to show the touch buttons, --fight to stand next to an afreet and swing, --nocard to skip the district card, --nohud for a clean shot, --wp for a waypoint on the delivery door (shows the guide arrow), --menu=controls for the key remapping page, --menu=stats for the stats page (with made-up runs), --menu=guide for the afareet guide on it, --menu=continue for the title with a saved run, --dish=wind|beam next to a satellite dish afreet, --goal for a goal on match night, --menu=photo for photo mode (add --take to save a photo), --ball to kick the football, --nadaha for Giza on night 2 next to En-Nadaha, --menu=nadaha|nadaha_down for her story cards
```

### Recorded sound effects

- Tea pickup uses seconds 3.08–3.98 of [sipping a coffee](https://freesound.org/s/447388/) by Florian Reichelt, licensed CC0.
- Dog attack uses [Dog bark 1](https://freesound.org/people/Sadiquecat/sounds/850822/) by Sadiquecat, licensed CC0.
