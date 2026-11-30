# Sotouhy (سطوحي): the Godot 4 port

Work in progress. The full plan, the rules and the resume checklist are in [`../docs/GODOT_PORT.md`](../docs/GODOT_PORT.md).
The web game in `../game/` is still the main version and is untouched by this folder.

**Engine version: Godot 4.7.2 (standard, not .NET).** Use exactly this version until the port log says otherwise.

## Play it
1. Open Godot 4.7.2. In the Project Manager click **Import**, pick `godot/project.godot`, then **Import & Edit**.
   The first open takes a minute while Godot imports the sprites and fonts.
2. Press **F5** (or the ▶ button at the top right).

| Action | Keyboard | Xbox pad | PlayStation pad |
|---|---|---|---|
| Move | Arrows / WASD | Left stick / d-pad | Left stick / d-pad |
| Jump (hold for higher) | Space / W / ↑ / Z | A | ✕ |
| Roll | Shift / L | B or RT | ○ or R2 |
| Drop through a plank, fast-fall | S / ↓ | Down | Down |
| Next strip (roofs → inside → underground) | N | RB | R1 |
| English / عربي | T | View | Create |
| Back to the start | R | Y | △ |

## What's in it (Phase 1)
- Nour's movement, ported line by line from `step()` in the web game: run, variable jump, coyote time, jump buffer, wall slide, wall climb and cross jump, roll, ledge mantle, fast-fall, one-way planks, springy clotheslines, satellite dishes, pulley planks, rebar and pits.
- Three strips built from the real room templates (`data/rooms.json`): all 14 rooftops, 11 interiors and 7 underground rooms, side by side.
- The web camera (look-ahead and easing), screen shake and rumble.
- A full-resolution HUD in English or Masri with a right-to-left layout and the game's fonts.
- Placeholder flat art for the rooms. The 2.5D buildings and lighting come later.

## Folders
| Path | What |
|---|---|
| `project.godot` | Project settings (960×540, Compatibility renderer, 120 physics ticks, nearest filtering) |
| `autoload/` | Always-loaded scripts: `lang.gd` (English/Masri), `controls.gd` (input actions, pad type, rumble), `rng.gd` (the web's seeded random) |
| `scenes/` | `main.tscn` (world viewport + HUD), `nour.tscn`, and their scripts |
| `scripts/` | `nour.gd` (movement), `room.gd` (tiles → collision and drawing) |
| `data/` | JSON exported from the web game by `node tools/export_data.js`. Don't edit by hand |
| `sprites/` | Copied from `game/sprites/` by `node tools/sync_godot_assets.js`. Edit the originals |
| `fonts/` | Comic Neue, Bangers, Baloo Bhaijaan 2, Lalezar (SIL Open Font License, licences included) |
| `tests/` | `run_tests.gd`, headless tests |

## Tests
From this folder:
```bash
godot --headless --import                              # first time, or after adding files
godot --headless --script res://tests/run_tests.gd     # must end with "0 failed"
```
On Windows, use the full path to the Godot `.exe`, or use the `_console.exe` that comes in the zip, so you see the output.
CI runs the same tests (`.github/workflows/godot.yml`) whenever `godot/` changes.

Screenshot for checking visuals (needs a display; on a Linux server wrap it in `xvfb-run`):
```bash
godot --rendering-driver opengl3 --resolution 960x540 -- --shot=shot.png --strip=1 --lang=ar --run
```
