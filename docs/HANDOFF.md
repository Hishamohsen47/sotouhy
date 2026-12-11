# Sotouhy development handoff

**Godot is the active game.** Open `godot/project.godot` with Godot 4.7.2. The root GitHub Pages build comes from Godot. The HTML game at `/classic/` is an archive and receives fixes only when requested.

- [Current game](https://hishamohsen47.github.io/sotouhy/)
- [Campaign routes](CAIRO_ROUTE_SKETCH.md)
- [Recent changes](../CHANGELOG.md)
- [Godot controls, tests and export notes](../godot/README.md)
- [Project brief and design rules](../AI_CONTEXT.md)

## Current handover

Round 83 is ready for Hisham to merge in [PR #83](https://github.com/Hishamohsen47/sotouhy/pull/83). It adds the Sinai ridge-versus-wadi choice and Suleiman on the lower route, then shows Nabawiya's chair and parcel after an Alexandria delivery. Do not reimplement these changes while the PR is pending. Full Godot checks passed: 95 unit checks, 987 campaign checks and 1,009 randomized-play checks. To playtest after merging, start a Sinai run and compare both routes; deliver in Alexandria and revisit the harbour landmark.

## Working on an upgrade

1. Start the round from the latest merged `main`. Use a separate checkout so the local Godot editor and any unsaved work can stay where they are.
2. Develop in `godot/`. Keep important text in English and Egyptian Arabic, save existing run compatibility, and preserve seeded generation. Add changes to the changelog and give the PR a round number.
3. Run the quick check while iterating and use a focused playtest for visual or gameplay changes. Run the full checks before asking for a merge.
4. Open the PR and report the results. **Hisham handles the merge and the local pull.** GitHub Pages exports and publishes the merged build.
5. After a round is merged, verify that its checkout is clean and that its commits are on GitHub before removing the checkout. Keep local edits and reusable tools.

## Checks and playtests

Run these from the repository root with Node.js and Godot available. If the Godot command is unavailable on the path, set `GODOT_BIN` to the executable. On Windows, use the Godot console executable for test logs.

| Command | What it does |
| --- | --- |
| `node tools/godot-check.js quick` | Imports the project, runs the unit suite and smoke-checks the playtest presets. |
| `node tools/godot-check.js flow` | Checks the actual campaign, save and menu flows. |
| `node tools/godot-check.js fuzz` | Runs the full seeded random-play suite. |
| `node tools/godot-check.js full` | Runs the quick, campaign and random-play checks with a single import. |
| `node tools/godot-check.js play ardi` | Starts just outside an underground encounter. Move toward the crack to trigger Ardi. |
| `node tools/godot-check.js play sinai-oasis` | Starts beside the oasis with missing health. Walk right to test one-time recovery. |
| `node tools/godot-check.js play second-night-receipt` | Opens a winning receipt seeded with old split times. It should show only the current three deliveries. |

Try `node tools/godot-check.js play lantern-maze 3` to enter the Islamic Cairo prototype directly. Seeds 3, 7, and 42 show different paths.

Each command uses a temporary profile isolated from personal saves. Godot CI runs the quick, flow and fuzz jobs independently. The Classic workflow runs its browser suite when Classic or shared inputs change. Regenerate shared JSON with `node tools/export_data.js` when changing the export source or exporter.

Keep music original and follow the established Egyptian sound. Maintain broad platform checks when changing movement, visual effects or input. Desktop, keyboard and controller smoke checks are separate from testing the published web build.
