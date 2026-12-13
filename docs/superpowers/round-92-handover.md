# Sotouhy Round 92 handover

Start the next chat with this instruction.

> Continue Sotouhy Round 92 on draft PR #92. Read this handover and the Task 7 evidence. Continue the Downtown geometry and fairness investigation from room 8. Work sequentially, keep the PR in draft, and stop at the next evidence checkpoint. Hisham handles the merge.

## Branch and verification

- Repository `Hishamohsen47/sotouhy`, branch `godot/round-92-gameplay-consistency`, based on `main`. [Draft PR #92](https://github.com/Hishamohsen47/sotouhy/pull/92)
- Tasks 1–6 and Task 7 automated and rendered verification are complete. The campaign starts from the normal New Run entry point on this branch. The guided path is Downtown → Islamic Cairo → Giza. Later nights branch. Replay freezes the same policy and seed, and existing suspended legacy runs and Daily City keep their rules.
- The Task 7 code baseline is `8e7a477f`. Local full and GitHub checks passed with 175 unit checks, four smoke presets, 1,394 Flow checks and 3,202 Fuzz checks. The selector covered fourteen districts and seven endings or variants. [Task 7 evidence](https://github.com/Hishamohsen47/sotouhy/blob/09748fdd8f7feace0cb7f9fe5177658cebb22476/docs/superpowers/round-92-task-7-evidence.md)
- The subsequent gameplay change is guide text only at `6ad5e81e`. It explains holding the bound Down action through a one-way platform in English and Masri. Local Quick passed with 175 unit checks and four smoke presets. Windows Godot import emitted the previously observed safe-save diagnostic. The temporary geometry probe also reported object cleanup at exit. Neither is evidence of clean rendered shutdown.
- Read the live PR head and checks before starting. The Windows worktree at `$HOME\.codex\worktrees\downtown-rebuild\sotouhy` was behind GitHub. Git transport could not resolve GitHub in this session. An isolated copy of the local files with GitHub changes applied supported desktop Godot 4.7.2 testing. If Git transport is available, use a fresh checkout of the live branch.

## Downtown geometry checkpoint

The three Task 7 seeds were `597522479` (guided), `486787669` (branching) and `664536877` (branching). All three selected door-zero routes use the same room sequence `2 → 7 → 8 → 9 → 14 → 13 → 12 → 11 → 6`, with zero-based room IDs. The probes examined the first two seams.

- **Room 2 → 7.** The waypoint aims at world `(2385, 480)`. Six one-way tiles span x=2310–2490 at y=480. From a controlled position above the center, one-frame Down taps every 29 physics ticks left the courier at roughly `(2375, 446)`. Holding Down crossed and landed at `(2375, 986)` on all three seeds, without a collision edit.
- **Room 7 → 8.** The waypoint is `(2880, 960)`. The upper wall spans x=2850–2910 and y=570–810. From the controlled landing in room 7, moving right with timed jumps and attacks reached room 8 at roughly `(2871, 980)` on all three seeds.
- **Spawn attempts.** The adapted input sequence held Down on the shaft and reached room 7 from spawn on all three seeds. Two runs later died, and the third timed out. None reached room 8 from spawn, selected a contract, or delivered. Normal flask use was allowed. The controlled seam probes started near the shaft and are separate from the spawn attempts.

## Resume here

Verify the connector from room 8 toward room 9, with the next waypoint near `(3840, 960)`. Then retry from the original Downtown spawn using normal movement, timing and starter equipment. Log position, collision solids, controls, time, health, flasks, rooms and the actual outcome. Distinguish a timing or navigation problem from a blocked seam before changing geometry.

Complete guided, Express and Supplies playthroughs and representative three-, four- and five-stop local and regional routes before drawing conclusions about fairness, rewards or the six-to-ten-minute target. The later phases are runtime and audio profiling, accessibility and final verification. Keep the existing art, district identities, movement constants and reward amounts unless new evidence justifies a change and the relevant scope is approved. Do not merge, publish, or build EXE/APK exports.
