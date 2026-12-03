# AGENTS.md: instructions for AI coding agents

This file is for any AI agent working in this repo: Codex, Cursor, Copilot, Gemini CLI, Aider, Claude Code and others.
**Sotouhy (سطوحي)** is an original 2D action roguelike platformer set on the rooftops of present-day Cairo. Godot is the active game. The standalone HTML game is the archived Classic edition.

## Read first
0. `docs/HANDOFF.md`: the short version. It covers where the project is, how a release is made, the person's preferences, and what to do next.
1. `AI_CONTEXT.md`: the full brief, with the design pillars, the hard technical rules and the current state. **Its rules are binding.**
2. `docs/TECHNICAL.md`: the architecture, every system, and recipes for adding a weapon, enemy, perk, district or skill.
3. `docs/SPRITES.md`: sprite sheet layouts (frame sizes and frame order).
4. `docs/GODOT_PORT.md`: the plan for porting the game to Godot 4, with a resume checklist. Read it before any work in `godot/`.

## Where things are
| Path | What it is |
|---|---|
| `game/index.html` | Archived Classic game. Change it only for requested Classic fixes. It's one IIFE with sections marked `/* ============ name ============ */` |
| `game/sprites/*.png` | Pixel-art sheets, one row of frames each. Sizes must match `SPR_DEF` in the code |
| `src/sotouhy.artifact.html` | A generated copy without the HTML wrapper. Never edit it by hand: run `npm run sync` |
| `tests/*.js` | Playwright tests that drive the game through `window.__sotouhy` |
| `godot/` | The active Godot 4 game. Read `docs/GODOT_PORT.md` and `godot/README.md` first. Never edit `game/` for port work |
| `tools/make_sprites.py` | Regenerates the default sprites. It overwrites edited PNGs, so don't run it unless asked |
| `docs/` | GUIDE (for beginners), TECHNICAL, DESIGN, SPRITES, GODOT_PORT (the Godot 4 port plan) |

## Commands
```bash
npm install && npx playwright install chromium   # once
npm start        # serve game/ at http://localhost:8080
npm test         # all tests; must end with "no errors" and every level "deliver"
npm run sync     # copy game/index.html → src/sotouhy.artifact.html
npm run test:maze | test:levels | test:music | test:content | test:combat6 | test:stall   # single suites
```

## Classic rules (full list in AI_CONTEXT.md)
- **No libraries, no frameworks, no build step.** Plain Canvas 2D and Web Audio. The game must run by double-clicking `game/index.html` offline.
- **Original content only.**
  - Genre inspiration is fine.
  - Never copy names, characters, art, levels or music from existing games.
  - Never reproduce real songs. All music is generated procedurally.
- **Seeded level generation:** inside `genMaze`, `genLevel` and `genLayers`, use `rng()`, `R()`, `RI()` and `pick()`, never `Math.random()`.
- **Physics constants** (gravity 1900, jump −680) set the gap widths. If you change them, run `npm run test:levels`.
- **Every player-facing string exists in English and Egyptian Arabic (Masri, not MSA).**
  - Use `tr('English','مصري')`.
  - In data tables, use the `an`, `dA` and `tA` fields.
  - In static HTML, use `data-ar`.
- **Keep the test hook** `window.__sotouhy` and its fields working.
- **Data-driven tables:** add content as entries in `ROOMS` (maze room templates; see docs/TECHNICAL.md §3.12), `DISTRICTS`, `WEAPONS`, `SECONDS`, `PERKS`, `META_DEF` and `SKILLS`.
- **Rendering:**
  - Draw world graphics on the low-res buffer.
  - Snap with `SN()` and draw sprites with `drawSprite()`.
  - Draw world text with `wtext()`, never `fillText` in the world pass.
- **Settings:** respect `GFX==='light'` and the `SET` settings (shake, flashing, rumble, volume).
- **localStorage** goes only through `store.get/set`, with keys prefixed `sotouhy.`.
- **Keep diffs small.**
  - Match the terse existing style (`P` player, `L` level, `D` district).
  - Don't reformat the file.
  - Don't remove features.

## Before you open a Godot pull request

- Run `node tools/godot-check.js full`. For a quick iteration use `node tools/godot-check.js quick`.
- Update the changelog and describe how to playtest the changes. Hisham handles the merge.

## Before you open a Classic pull request
1. `npm test` passes.
2. Run `npm run sync` and commit `src/sotouhy.artifact.html` with your change.
3. Add an entry to `CHANGELOG.md`. Update "Current state" in `AI_CONTEXT.md` if the feature list changed.
4. Describe how to test the change in the game: what to do and what you should see.
