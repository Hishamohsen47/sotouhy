# Round 81: District Journal

## Intent
Make district completion progress from Round 80 easy to review and act on. Players should see which places are untouched, underway, or complete, and which step remains in a district checklist.

## Scope
- Add a bilingual District Journal for the active save slot, listing every available district.
- Derive Unvisited / In Progress / Complete from the existing district checklist and route-journal records; do not add another save format.
- Show checklist counts and the one-time Noor reward where configured.
- Link the journal from Home and Pause. In a live campaign, let the player set a map waypoint to the current objective only when its target is already known on the map; then return to play with the map open.
- Keep the existing Route Journal and regional planning flow intact.

## Out of scope
- New district objectives, new rewards, map fog changes, or waypoint persistence across runs.
- Changes to Classic, maze generation, or unrelated UI.

## Approaches
- Add a separate District Journal page and derive its rows from the existing save: recommended because it keeps the national route atlas focused and reuses profile progress.
- Replace the Route Journal with a combined atlas and checklist: rejected because that screen already handles regional route choices and story endings.
- Add a new save record for journal statuses: rejected because the state is already derivable and would risk stale duplicate data.

## Implementation calls
- “Complete” means all configured district steps are recorded, or an existing route ending has been recorded for a district without checklist steps.
- For districts without a checklist, show route discovery/completion based on the existing route journal.
- A waypoint is offered only for a resolvable known cell (active trial arena/prize, a known unclaimed chest, a known harbour landmark, or delivery exit). Unknown targets remain hidden by the existing map fog.
- Add focused flow assertions and rely on the repository’s required full Godot check before opening a PR.

## Acceptance
- All districts appear in both English and Masri with accurate status and checklist progress.
- Progress follows the active save slot and survives reload through the existing saves.
- Home and Pause entry points return to the right screen.
- Marking a known objective sets the ordinary map waypoint, resumes the run, and opens the map; hidden objectives cannot be marked.
- Existing route selection, fog rules and map waypoint behavior remain intact.
