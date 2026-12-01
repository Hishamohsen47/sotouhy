# Handoff: how to continue Sotouhy

This file is for whoever picks the project up next: another AI agent, another Claude account or a person. Read it, then `AI_CONTEXT.md` (the binding rules) and `docs/TECHNICAL.md` (how the code works).

## Where things stand (Godot 0.7.0, 2026-11-30)
- **The Godot version is the main game now, and 0.7.0 is its first release** (itch.io: Windows, Linux and web). The release files are made with Project → Export (`docs/GODOT_PORT.md` §9); the store text, cover, screenshots and beginner upload steps are in `docs/itch/`. Hisham does the upload to itch.io. Phase 9's itch.io step is ready; Steam comes later.
- The game is complete and playable: 4 districts built as seeded mazes of 33 hand-made rooms, 5 enemies plus elites with traits, a 3-phase boss, 6 weapons, 18 kiosk perks, 13 workshop upgrades, Am Sayed's stall, a story with sketched cutscenes and a true ending, 9 radio stations of generated Egyptian music, and full English and Egyptian Arabic (Masri).
- `CHANGELOG.md` lists every version, newest first. Its top entry is the latest work.
- The live build is served by GitHub Pages from `game/` on `main`. The `tests` GitHub Action runs on every push.
- **Godot 4 port (in progress, Godot 4.7.2):** the plan, its rules and a resume checklist are in `docs/GODOT_PORT.md`; the project is in `godot/` (see `godot/README.md`). Phases 1 (movement), 2 (the seeded maze, identical to the web) 3 (combat: weapons, skills, every enemy and the boss) 4 (the run loop: kiosk, perks, workshop, saves, menus) 5 (story cards and Teta's notebook) and 6 (music and sound, rendered from the web synth by `tools/render_audio.js`) are done. Phase 7 (visual polish) is done too: parallax city, painted rooms, darkness and lights, cinematic cards and iris, the sketched story art and pigeons. Phase 8 is mostly done: export presets for Windows, Linux, web and Android (`godot/export_presets.cfg`; how to build is in `docs/GODOT_PORT.md` §9), touch controls, and a font fallback so the web build shows Arabic. Still open: an Android build on a real phone and a real pad on PC, which need Hisham's machine. Phase 9: Hisham approved an itch.io release of the Godot version (2026-11-30), and 0.7.0 is packaged for it. Steam needs a new go-ahead. The port never edits `game/` or `src/`.
- **Where people play (2026-12-01):** https://hishamohsen47.github.io/sotouhy/ is the latest Godot web build, exported and published by `.github/workflows/pages.yml` on every push to `main` (the site needs Settings → Pages → Source: "GitHub Actions"). The frozen web 0.6 lives at `/classic/` as an archive. The 0.6 and Godot 0.7.0 itch.io builds are kept only as documentation; the next itch.io release is 0.8.0.
- **The web game is frozen at 0.6.0** (the person's decision, 2026-11-30). New features go to the Godot port only. Fix web bugs only if the person asks.

## The person's preferences (keep these)
- **Music:** the person loves the 0.4 sound. Keep the bass low, keep sections that change (intro, A, B in a new key, break, finale), and keep the lead instruments rotating. Never copy real songs. New tunes go in `THEMES` and new styles in `PRESETS`. Check new music with `tests/music.js`, which measures loudness, clipping and the bass share.
- **Masri everywhere:** every player-facing string needs English and Egyptian Arabic (colloquial Masri, not MSA). The money uses Egyptian names: جنيه (gineih) is the coin, فضة (fadda) is loose change, صلادي is slang for cash, and 100 جنيه = بريزة كبيرة (a big bareeza). See `money(n)`.
- **Original content only:** no names, art, levels or music from other games.
- The person asks for broad upgrades ("upgrade it") and follows up with specific feedback. Ship a version, give a short list of what changed, then react to the feedback.

## How a Godot release is made (checklist)
1. Work in `godot/` on a branch from `main`. Run the three test commands from `godot/`: `godot --headless --script res://tests/run_tests.gd`, `godot --headless res://tests/flow_test.tscn` and `godot --headless res://tests/fuzz_test.tscn` (random play, about 40 s). Each must end with "0 failed".
2. Raise the version in `godot/project.godot` (`config/version`, shown on the title screen) and in `godot/export_presets.cfg` (the Windows file and product versions, plus the Android `version/name` and `version/code`).
3. Add an entry to `CHANGELOG.md` and a row to the port log in `docs/GODOT_PORT.md`. Update this file and "Current state" in `AI_CONTEXT.md`.
4. Export the builds. From `godot/`, run `mkdir -p ../build/windows ../build/linux ../build/web`, then `godot --headless --export-release "Windows"` (and the same for "Linux" and "Web"). This needs the 4.7.2 export templates.
5. Zip each build: the web zip must have `index.html` at its top level. Name the zips `sotouhy-<version>-<platform>.zip`. For new screenshots, use the `--shot` flags in `godot/README.md` (`--fight --nocard` for action shots, `--nohud` for the cover).
6. Open a PR. Hisham merges it and uploads the zips to itch.io by following `docs/itch/UPLOAD_STEPS.md`.

The testing shortcuts (F2 new run, R respawn, B boss, 1–7 districts in Godot) work only when the game is run from the editor, never in exported builds.

## How a web release was made (frozen at 0.6.0; for reference)
1. Edit `game/index.html` only, keeping the terse style and small diffs. Then run `npm run sync`, which writes `src/sotouhy.artifact.html`.
2. Add or extend a test in `tests/` for the new feature (the files are small Playwright scripts that use `window.__sotouhy`). Add it to the `test` script in `package.json`.
3. Run `npm test`. Every suite must end with `no errors`, and every level in `bot_levels.js` must say `deliver`.
4. Bump `version` in `package.json`, add a `CHANGELOG.md` entry, and update "Current state" in `AI_CONTEXT.md`, the version line in `README.md`, and the relevant section of `docs/TECHNICAL.md`.
5. Commit and push to `main`. GitHub Actions runs the tests, and Pages deploys.
6. Optional, for claude.ai: publish `src/sotouhy.artifact.html` as an Artifact.

## Tips that save time
- Run tests with Playwright installed: `npm install && npx playwright install chromium`.
- **New rooms:** check them with the reachability checker in `tests/maze.js` before running the whole suite. Platforms must be at most 3 rows apart, and an up-jump of 3 rows allows only 1 column of horizontal offset. Keep the shaft columns 13–18 clear in `in`/`under` rooms, and keep rows 12–15 at the edges free.
- Level generation must stay seeded (`rng()`, `R()`, `RI()`, `pick()`). Cosmetic randomness at runtime uses `Math.random()` or `pick2()`.
- Cutscenes freeze the game with `state='cut'`. Bots and tests click `#stSkip` to get past them.
- When a test moves an enemy, also move its patrol range (`minX`/`maxX`). Walkers snap back into it.
- The music engine has offline helpers on the test hook, `renderTrack` and `auditionLead`, for measuring sound without a speaker.

## What to do next
See "Roadmap" in `AI_CONTEXT.md`.
