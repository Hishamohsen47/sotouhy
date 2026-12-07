# Round 81 implementation plan: District Journal

## Task 1 — Derive district state
- Add small helpers to the journal UI for required steps, saved steps, route discovery, completion and current objective target.
- Keep all state derived from `Save.meta`, `Save.DISTRICT_STEPS`, `main.data.districts` and the current live level.
- Add flow assertions for unvisited/in-progress/complete states and waypoint eligibility before writing product code.

## Task 2 — Build the bilingual journal
- Create a scrollable District Journal page with aggregate completion, every district, status, step count and Noor reward note.
- Add Home and Pause entry points, preserving each page’s back action and focus behavior.
- Add a “Mark on map” action only when a safe known target cell exists; it sets the normal map waypoint, resumes the paused run and opens the map.
- Add Masri labels and descriptions for every status/action.

## Task 3 — Verify and hand off
- Run focused flow checks, then the required `node tools/godot-check.js full`.
- Update `CHANGELOG.md` and the Godot port log with Round 81 and playtest instructions.
- Review the diff, commit on `godot/round-81-district-journal`, push and open a PR; Hisham merges after review.

## Review focus
- Legacy or empty profile without `district_progress`.
- District with no configured steps but an existing discovered/completed route entry.
- A target hidden by the map fog must not be exposed by a journal waypoint.
- Waypoint button from Pause must preserve pause/map state and the regular delivery guide.
