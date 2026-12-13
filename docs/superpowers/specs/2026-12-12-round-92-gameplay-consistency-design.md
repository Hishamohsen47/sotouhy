# Round 92 — Gameplay consistency design

## Intent
Continue the approved Option C quality rebuild from merged Round 91. Make the existing campaign clearer and demonstrably playable; do not make it larger. The Downtown delivery decision remains the first reference slice. The approved order is delivery contract/progression, geometry/fairness, runtime optimization, accessibility, final verification.

## Approach
Evidence-led sequential development, selected by Hisham. Improve the existing implementation rather than replace it or add new content. A wholesale campaign rewrite or additional mechanics are out of scope. Each phase must leave a testable branch; audit findings determine whether further code changes are justified. Plan the first phase concretely now; derive later phase-specific implementation details from its measured evidence, not invented defects.

## Constraints
- Godot 4.7.2, existing GDScript architecture, 960x540 logical HUD, 120 Hz physics; preserve current gameplay, stable district IDs, deterministic seeds, save keys and legacy saves.
- No new districts, enemies, bosses, weapons, rewards, abilities, mechanics, modes, or graphics settings. No dependencies, Classic edits, exports, releases or automatic merge.
- Bilingual English and Egyptian Arabic. Existing input, graphics and accessibility options remain independent. Routine benchmarks prioritize 720p Light/Standard, 1080p Standard and 1440p Standard; 1440p Light remains supported but low priority.
- Hisham handles merges. Work sequentially in the existing isolated checkout based on latest merged origin/main. Test-first for verified production defects; retain all current coverage.

## Phase 1: Delivery contract and progression
Confirmed in main.gd: normal new runs set far_exits; _shift_preview currently omits the extra 10 gineih earned for finishing at or before 70% of the deadline. _settle_shift already awards 25 on time, plus 10 for far exits at that threshold, once. first_route_reward grants 15 immediately only for the first-night Express route before first delivery. Normal deliveries also grant one capped flask independent of route; do not mislabel that as a contract benefit. _prepare_shift_entry grants stocked Supplies up to 35 HP and one capped flask at stage 2; _update_shift_pickup grants one capped flask upon collection. _setup_shift_room lights the first relay on an on-time Express outcome only when the finale has relays.
- Make preview and existing Courier shift guide match these actual rules. Preview uses compact language with separate conditional amounts, no absolute promise of relay aid on ordinary finales. The guide may explain longer rules including the conditional relay and Supplies amounts. Avoid exposing a fixed number of seconds before the actual second district and exit geometry are known. Preserve the immediate reward and action hint.
- Use the existing prompt and guide; no new menu or HUD widget. Keep the rendered prompt readable in EN/Masri and forced-touch/desktop. Fit actual fonts using measurement and screenshots; only adjust the existing label if necessary. Do not cover touch controls, status notices, or important delivery warnings.
- Verify both route selections, reward settlement, stage transitions, Continue behavior and existing map/exploration gates. Attempt actual input-driven traversal from spawn for each route, starting with seed 42, then 3 and 65 as needed. Record elapsed simulated time, rooms explored, deaths, geometry failures, actual selected route and outcome. Do not count teleporting, forced enemy deaths, direct _deliver calls or modified speed as full traversal. If a run fails, preserve evidence; controlled test probes remain valid for narrower assertions only.

## Later phases (evidence gates)
2. Geometry/fairness: reproduce any traversal obstruction with exact seed, district, coordinates and actual collision solids; inspect all mandatory seams and relevant encounter placements; keep original art, identities and movement constants; no change based on the invalid Round 91 fixture.
3. Runtime: attribute ~151–154 ms worst frame gaps to events or subsystem timing using comparable rendered sessions. Profile audio enabled at actual cadence and compare an audio-disabled diagnostic control; track players, cache, resource/object counts, static memory and OS working set/private bytes. Never equate virtual address reservation with RAM or mute the shipped game to fix a test. Optimize only a reproduced problem; preserve music, SFX, crossfades and web behavior.
4. Accessibility: inspect existing bilingual label fit, reduced flashing, colour-blind cues and input settings; test supported desktop/forced-touch and actual hardware only if accessible. Correct demonstrated gaps rather than invent a setting.
5. Final: full Godot suite, changelog/port log, self-review, PR to main, no merge. Record limitations and remaining issues.

## Acceptance
Existing contract and payout agree in both languages including conditional thresholds. No duplicated rewards on resume/re-entry; no change to numerical rewards. Clear UI in the tested desktop/touch layouts. At least one genuine traversal attempt per route, with honest completion/failure status. Every production fix has a failing regression first; full suite and generated data checks pass before PR. Evidence and separate future plans for phases 2–4 recorded when their findings are known. No claim of complete campaign playability or universal device compatibility without actual verification.
