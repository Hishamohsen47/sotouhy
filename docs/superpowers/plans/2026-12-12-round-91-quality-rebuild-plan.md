# Round 91 Quality Rebuild Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILLS: Use superpowers:using-git-worktrees to detect/reuse isolation, then superpowers:executing-plans to implement this plan task-by-task. This planning checkout is already a linked worktree, so do not create a nested worktree. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Improve the reliability, fairness, performance and consistency of the existing Downtown encounter and delivery-contract flow, using measured evidence and without adding player-facing content.

**Architecture:** Preserve the current Godot scene/script architecture and use Downtown as the controlled slice. First make the automated test harness report and clean up its own resources, then add focused boundary regressions for Fathy, Express/Supplies and save validation. Audit runtime behavior, architecture, localization and compatibility; change production code only when a reproducible defect is demonstrated.

**Tech Stack:** Godot 4.7.2, GDScript, Node.js test wrapper, existing headless test scenes and Windows desktop profiling.

**Spec:** `docs/superpowers/specs/2026-12-12-round-91-quality-rebuild-design.md`

## Global Constraints

- Keep Godot 4.7.2 and the existing GDScript architecture unless evidence requires a narrowly scoped change.
- Keep the existing 960x540 logical coordinate system and 120 Hz physics behavior unless a tested defect requires otherwise.
- Preserve deterministic generation, district IDs, save keys and backward compatibility, existing player-facing content, English/Masri coverage and current accessibility settings.
- Add no dependencies.
- Work from a separate clean checkout based on latest merged `main`; keep changes inside the active Godot project and its necessary tests/docs.
- No new enemies, districts, story, weapons, perks, abilities, mechanics, modes, rewards, progression systems, menu pages or optional activities.
- No changes to the archived Classic game in `game/` or its generated artifact.
- No export builds, store release, publication or merge. Hisham handles the merge.
- Add a regression test before each production behavior fix. Do not weaken tests or suppress engine diagnostics.
- Keep the work sequential in one implementation thread; do not delegate tasks to parallel agents.

## Review Focus

1. **Fathy's exact recovery boundary:** the existing test checks 0.60 s and 0.90 s, but not immediately before and exactly at `DistrictAfareet.TICKET_RECOVERY` (0.85 s). Pin the partner's release and usher's rewind-to-idle transition at both sides of that boundary in Task 3.
2. **Express contract boundaries:** current checks cover an immediate on-time result and a late result, but not the exact deadline or the 70% fast-bonus threshold. Pin both inclusive boundaries and their coin awards in Task 3.
3. **Supplies skipped outcome:** current coverage exercises cache collection and the stocked finale aid. Explicitly verify that skipping the cache records `skipped` and never grants the finale aid in Task 3.
4. **Repeated district replacement and test cleanup:** the fuzz suite creates 336 district/event scenarios, and test scenes currently exit while their root test scene is still alive. Measure Godot object/resource/node counts during the existing run and verify shutdown cleanup in Task 2 before attributing the 4.1 GB process peak to gameplay.
5. **Invalid persisted numeric state and platform paths:** current Continue checks reject incomplete snapshots and impossible destinations, but do not pin non-finite numeric fields. Add those checks in Task 3; in Task 4 re-run the existing bilingual, touch, pad, display-size and accessibility checks and record phone/real-controller items that need Hisham.

---

### Task 1: Start a fresh Round 91 branch in the existing isolated checkout

**Files:**
- Keep: `docs/superpowers/specs/2026-12-12-round-91-quality-rebuild-design.md`
- Keep: `docs/superpowers/plans/2026-12-12-round-91-quality-rebuild-plan.md`

**Interfaces:**
- Consumes: the existing linked worktree at `$HOME/.codex/worktrees/downtown-rebuild/sotouhy` and latest merged `origin/main`.
- Produces: the same isolated worktree on a new branch `godot/round-91-quality-rebuild`, starting exactly at `origin/main`, with both planning documents preserved.

- [x] **Step 1: Verify and reuse the existing isolation**

  The current checkout is already a linked worktree: `git rev-parse --git-dir` and `git rev-parse --git-common-dir` return different paths, and it is not a submodule. Follow the `using-git-worktrees` skill's detection rule: do not create a nested worktree.

- [x] **Step 2: Fetch and record the latest main**

  Git is not currently on this PowerShell session's PATH. Use the GitHub Desktop Git executable:
  ```powershell
  $git = Join-Path $HOME "AppData\Local\GitHubDesktop\app-3.7.1\resources\app\git\cmd\git.exe"
  if (-not (Test-Path $git)) { throw "GitHub Desktop Git executable not found; locate the installed git.exe before proceeding." }
  & $git fetch origin
  $base = & $git rev-parse origin/main
  $base
  ```
  Expected: record the current remote main commit. Do not use the old `godot/round-90-adaptive-touch` branch as the implementation base.

- [x] **Step 3: Create a new branch from origin/main in this worktree**

  ```powershell
  $git = Join-Path $HOME "AppData\Local\GitHubDesktop\app-3.7.1\resources\app\git\cmd\git.exe"
  $existing = & $git branch --list "godot/round-91-quality-rebuild"
  if ($existing) { throw "Round 91 branch already exists; inspect it and reconcile before proceeding." }
  & $git switch -c godot/round-91-quality-rebuild origin/main
  ```
  Expected: the current linked worktree is now on the new branch at the recorded base. The two untracked planning documents remain in place. Do not reset, force-switch or overwrite existing work.

- [x] **Step 4: Verify the clean implementation base**

  ```powershell
  $git = Join-Path $HOME "AppData\Local\GitHubDesktop\app-3.7.1\resources\app\git\cmd\git.exe"
  & $git status --short --branch
  & $git rev-parse HEAD
  & $git rev-parse origin/main
  ```
  Expected: branch is `godot/round-91-quality-rebuild`, HEAD equals `origin/main`, and the only untracked files are the two Round 91 planning documents.

- [x] **Step 5: Commit the planning documents**

  ```powershell
  $git = Join-Path $HOME "AppData\Local\GitHubDesktop\app-3.7.1\resources\app\git\cmd\git.exe"
  & $git add docs/superpowers/specs/2026-12-12-round-91-quality-rebuild-design.md docs/superpowers/plans/2026-12-12-round-91-quality-rebuild-plan.md
  & $git commit -m "docs: plan round 91 quality rebuild"
  ```

---

### Task 2: Instrument the fuzz run and make test shutdown deterministic

**Files:**
- Modify: `godot/tests/fuzz_test.gd`
- Modify: `godot/tests/flow_test.gd`
- Modify: `godot/tests/run_tests.gd`
- Modify: `godot/tests/playtest.gd`

**Interfaces:**
- Consumes: Godot's `Performance.get_monitor()` monitors and the existing `MainScene` lifecycle.
- Produces: `func _log_memory_snapshot(label: String) -> void` in `fuzz_test.gd`, plus test scenes that release their temporary scene trees before quitting.

- [ ] **Step 1: Add a runtime snapshot helper to `godot/tests/fuzz_test.gd`**

  Implement `_log_memory_snapshot(label: String) -> void`. Print the label and these monitors as integers: `Performance.MEMORY_STATIC`, `Performance.OBJECT_COUNT`, `Performance.OBJECT_RESOURCE_COUNT`, `Performance.OBJECT_NODE_COUNT`, and `Performance.OBJECT_ORPHAN_NODE_COUNT`.

- [ ] **Step 2: Sample the existing deterministic fuzz workload**

  Call `_log_memory_snapshot("seed %d district %d event %s" % [sd, d, ev])` once after each seed/district/event simulation, outside the 12-second input loop but inside the event loop. This yields 336 comparable checkpoints without changing the random input or gameplay workload.

- [ ] **Step 3: Make synchronous unit-test helper cleanup immediate**

  In `godot/tests/run_tests.gd`, change `free_world(w)` to free the two temporary test nodes immediately rather than queueing deletion that cannot be flushed before the synchronous `SceneTree.quit()`.

- [ ] **Step 4: Free the flow and fuzz test roots before exit**

  In `godot/tests/flow_test.gd` and `godot/tests/fuzz_test.gd`, free the instantiated `main` scene after assertions and temporary-file cleanup, await one `get_tree().process_frame`, then print the result and quit. Keep the test result and exit-code behavior unchanged.

- [ ] **Step 5: Free smoke-preset scenes before exit**

  In `godot/tests/playtest.gd`, when the `--smoke` argument is present, free the instantiated `main` scene, await one process frame, then quit. Apply the same cleanup before early quit paths that occur after `main` has been instantiated. Do not free `main` for an interactive non-smoke playtest.

- [ ] **Step 6: Run the quick and flow suites**

  From the repository root, point the wrapper at the installed Godot 4.7.2 console executable:
  ```powershell
  $env:GODOT_BIN = Join-Path $HOME "Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
  node tools/godot-check.js quick
  node tools/godot-check.js flow
  ```
  Expected: both exit 0, all smoke presets report ready, all checks report zero failures, and no new parse/script errors appear. Record whether ObjectDB/resource shutdown warnings have disappeared.

- [ ] **Step 7: Run the fuzz suite and inspect the snapshots**

  ```powershell
  $env:GODOT_BIN = Join-Path $HOME "Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
  node tools/godot-check.js fuzz
  ```
  Expected: 1,009 existing random-play assertions still pass, followed by the 336 memory snapshots. Compare object, resource, node and orphan-node counts across repeated district/event cycles. Treat `MEMORY_STATIC` and the Windows process working set as separate measurements; do not infer a gameplay leak from a high-water process peak alone.

- [ ] **Step 8: Commit the harness-only change**

  ```powershell
  $git = Join-Path $HOME "AppData\Local\GitHubDesktop\app-3.7.1\resources\app\git\cmd\git.exe"
  & $git add godot/tests/fuzz_test.gd godot/tests/flow_test.gd godot/tests/run_tests.gd godot/tests/playtest.gd
  & $git commit -m "test: profile fuzz memory and clean Godot test exits"
  ```

**Decision gate:** If object/resource/node counts stabilize after warm-up and shutdown diagnostics disappear, record the 4.1 GB figure as a fuzz-process high-water observation unless further profiling proves otherwise. If counts grow across equivalent cycles or orphan nodes remain, isolate the owning subsystem before changing production code; add a focused lifecycle regression to the nearest existing test suite, then fix only the demonstrated owner/cleanup defect. Never silence the warnings.

---

### Task 3: Add boundary regressions for Fathy, delivery contracts and Continue validation

**Files:**
- Modify: `godot/tests/flow_test.gd`

**Interfaces:**
- Consumes: `main.combat._update_ticket_usher(usher, player_x, player_feet)`, `main.combat._ticket_partner_can_attack(partner)`, `main._express_deadline()`, `main._settle_shift()`, `main._prepare_shift_entry()`, and `main.can_continue()`.
- Produces:
  - `func _test_round91_ticket_recovery_boundaries(main: Node, usher: Dictionary, partner: Dictionary) -> void`
  - `func _test_round91_express_boundaries(main: Node) -> void`
  - `func _test_round91_supply_skip(main: Node) -> void`
  - `func _test_round91_invalid_suspend_numbers(main: Node) -> void`

- [ ] **Step 1: Add the Fathy recovery-boundary test**

  Add `_test_round91_ticket_recovery_boundaries` and call it inside the existing Downtown seed loop after the current rewind/partner timing checks. Read the exact duration from `load("res://scripts/district_afareet.gd").TICKET_RECOVERY`. Assert that at `recovery - 0.001` the usher remains in `rewind` and the smoke partner cannot attack; at exactly `recovery`, the usher becomes `idle` and the partner can attack. Restore the encounter state before the existing subsequent-hit assertions.

- [ ] **Step 2: Run the focused flow test to verify the new assertions**

  ```powershell
  $env:GODOT_BIN = Join-Path $HOME "Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
  node tools/godot-check.js flow
  ```
  Expected: the new assertions pass against the current implementation. If one fails, inspect the actual state/timer sequence before changing production behavior.

- [ ] **Step 3: Add Express deadline-boundary tests**

  Add `_test_round91_express_boundaries`. Set `run.stage = 1` and explicitly control `run.far_exits`. Assert:
  - At exactly `_express_deadline()`, `_settle_shift()` records `on_time` and awards 25 coins.
  - At `deadline + 0.001`, it records `late` and awards no coins.
  - With `far_exits = true`, at exactly `deadline * 0.7`, it awards 35 coins.
  - Just beyond the 70% threshold but still within the deadline, it awards 25 coins.
  Reset `run.shift`, `run.time` and the coin count between cases so no result leaks into the next assertion.

- [ ] **Step 4: Add the Supplies skipped-path test**

  Add `_test_round91_supply_skip`. With `run.stage = 1`, `run.shift = {kind = "supplies", picked_up = false}`, assert `_settle_shift()` records `skipped`. Move to stage 2 with low health and zero flasks, call `_prepare_shift_entry()` twice, and assert that neither health nor flasks increase. Preserve and restore the original run fields around this helper.

- [ ] **Step 5: Add non-finite Continue-snapshot tests**

  Add `_test_round91_invalid_suspend_numbers` using a deep copy of a valid suspend snapshot. Assert `main.can_continue()` returns false when `di` is `NAN`, when `loop` is `INF`, and when a saved district time is non-finite. Restore the valid snapshot after the assertions.

- [ ] **Step 6: Run the flow suite**

  ```powershell
  $env:GODOT_BIN = Join-Path $HOME "Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
  node tools/godot-check.js flow
  ```
  Expected: all existing and new campaign-flow checks pass with zero failures and no script/parse errors.

- [ ] **Step 7: Commit the regression coverage**

  ```powershell
  $git = Join-Path $HOME "AppData\Local\GitHubDesktop\app-3.7.1\resources\app\git\cmd\git.exe"
  & $git add godot/tests/flow_test.gd
  & $git commit -m "test: cover ticket and delivery contract boundaries"
  ```

---

### Task 4: Audit the existing systems and profile actual gameplay

**Files:**
- Review: `godot/scenes/main.gd`
- Review: `godot/scripts/combat.gd`
- Review: `godot/scripts/room.gd`
- Review: `godot/scripts/backdrop.gd`
- Review: `godot/scripts/cell_art.gd`
- Review: `godot/scenes/hud.gd`
- Review: `godot/scenes/hud_bars.gd`
- Review: `godot/scenes/map_view.gd`
- Review: `godot/scenes/menus.gd`
- Review: `godot/autoload/save.gd`
- Review: `godot/autoload/controls.gd`
- Review: `godot/autoload/lang.gd`
- Review: `godot/tests/run_tests.gd`
- Review: `godot/tests/flow_test.gd`

**Interfaces:**
- Consumes: the stable baseline and regressions from Tasks 2–3.
- Produces: a short evidence log of confirmed defects, measured performance, existing coverage and manual-only verification. Any production fix must be implemented in the owning existing file and have a failing regression test first.

- [ ] **Step 1: Trace the encounter and route state transitions**

  Inspect `main.start_district()`, `main._setup_ticket_encounter()`, `combat._update_ticket_usher()`, `combat._ticket_partner_can_attack()`, `hud._process()`, `hud._ticket_approach_context()`, `hud._ticket_context()`, `map_view.wp_aim()`, `main._deliver()`, `main._settle_shift()`, and `main._prepare_shift_entry()`. Check state ownership, stale prompts/waypoints, repeated reward settlement and room rebuild behavior. Reuse the existing tests before adding new ones.

- [ ] **Step 2: Audit room and rendering resource lifetimes**

  Trace `room.load_level()` → `room._build_cells()`, `backdrop.setup()`, and `combat.reset()` across repeated starts and changing district sizes. Use the Task 2 counters to determine whether any object, resource, node or orphan-node count grows after warm-up. Do not split `main.gd` or `combat.gd` merely because they are large.

- [ ] **Step 3: Capture a normal-game performance baseline**

  Launch the Godot 4.7.2 GUI build in its deterministic Downtown screenshot-runner mode:
  ```powershell
  $env:GODOT_BIN = Join-Path $HOME "Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"
  $shot = Join-Path $env:TEMP "round91-profile.png"
  & $env:GODOT_BIN --path .\godot --resolution 1920x1080 -- "--shot=$shot" --district=0 --seed=3 --fight --nocard --frames=999999
  ```
  The high frame count keeps this seeded run open; close the game after measuring rather than waiting for the eventual screenshot. `--fight` places Abu Saree beside the nearest eligible smoke/ghoul, which should put the Downtown ticket partner in the test area. If it does not, move to Fathy manually. Turn on the existing Settings → Show FPS option. Warm up for 10 seconds, then record FPS/frame-time behavior and process working set/private bytes over a consistent 60-second window. Repeat at the same settings after any rendering or gameplay change. Keep this measurement separate from headless fuzz-test memory. Use Windows process sampling; if launched from the editor, also capture Godot's Debugger/Monitors panel.

- [ ] **Step 4: Compare supported display and graphics configurations**

  Repeat the same visual/combat scenario at 1280x720 and 2560x1440, changing both the window size and the existing Settings → Display Size target to 720p (index 0) and 1440p (index 3). Compare standard graphics with the existing Light graphics setting. Check camera framing, HUD/map readability, room rendering and frame-time changes. Do not add a CI wall-clock performance threshold; report repeated measurements and their spread.

- [ ] **Step 5: Audit English, Masri, input and accessibility behavior**

  Review the existing `Lang.t` text, the Downtown route/booth guidance, HUD floating labels and the known stale Helwan/El-Shobak steam/haystack references removed in Round 84. Re-run the existing tests for strings, Arabic floater bounds, touch overlap/map input, controller menu actions/rebinding and 720p/1440p render-target sizing. Manually inspect the existing colour-blind assistance and Reduced Flashing settings; add focused automated coverage only if their logic exposes an untested, reproducible defect. Do not rewrite correct copy or duplicate already-covered assertions.

- [ ] **Step 6: Perform available desktop playtests**

  Check the Downtown seeds 3, 42 and 65 in English and Masri, using the long-running launch from Step 3 with `--seed=<value>` and `--lang=en` or `--lang=ar`. Verify the ticket warning, jump response, recovery/counter opportunity, smoke-partner release, route prompts, map arrow and actual Express/Supplies outcome. If a confirmed issue appears, first add a failing assertion to the closest existing test, then make the smallest correction in the owning file and rerun that focused test.

- [ ] **Step 7: Record manual-only checks**

  Record these as not verified rather than assuming they pass if the hardware is unavailable: phone touch at 960x540 and 1280x720 in both languages; left-stick/right-action overlap; real Xbox and PlayStation navigation, glyphs and rebinding; colour-blind assistance, Reduced Flashing and Light graphics on a mid-range device.

- [ ] **Step 8: Commit only evidence-backed production fixes**

  If Task 4 finds no reproducible production defect, make no production-code changes. If it does, add the regression test first, implement only the narrow fix, run the focused suite, and commit the owning code and test together with a message describing the verified defect.

---

### Task 5: Full verification, documentation and review handoff

**Files:**
- Modify: `CHANGELOG.md`
- Modify: `docs/GODOT_PORT.md`
- Review: all changed files and the full branch diff

**Interfaces:**
- Consumes: verified commits and the evidence log from Tasks 1–4.
- Produces: a fully tested Round 91 branch, updated project history and a review-ready report/PR. No merge or publication.

- [ ] **Step 1: Update the changelog**

  Add a Round 91 entry at the top of `CHANGELOG.md` describing only changes that actually shipped in this branch. Do not list planned work or claim that a manual device check passed when it was not performed.

- [ ] **Step 2: Append the Godot port log**

  Add one dated Round 91 row to the end of §12 in `docs/GODOT_PORT.md`: actual changes, exact suite results, resource/memory findings, performance comparison, manual checks still needed, and the next recommended step. Do not alter completed phase checkboxes unless a phase item genuinely changed.

- [ ] **Step 3: Run the complete Godot check**

  ```powershell
  $env:GODOT_BIN = Join-Path $HOME "Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
  node tools/godot-check.js full
  ```
  Expected: import succeeds; unit checks pass; all four smoke presets report ready; campaign flow and random play each end with zero failures; no new script or parse errors. Record the actual assertion counts and any remaining engine shutdown diagnostics.

- [ ] **Step 4: Check the diff and CI scope**

  ```powershell
  $git = Join-Path $HOME "AppData\Local\GitHubDesktop\app-3.7.1\resources\app\git\cmd\git.exe"
  & $git diff --check
  & $git status --short
  & $git diff --stat origin/main...HEAD
  ```
  Expected: no whitespace errors, no generated data drift, and changes limited to the Godot project, its tests and the required docs. Confirm the existing GitHub Actions quick/flow/fuzz matrix covers all modified test files.

- [ ] **Step 5: Review the branch against the spec**

  Verify every acceptance criterion in `2026-12-12-round-91-quality-rebuild-design.md`. Remove speculative or unrelated edits. Confirm no new gameplay content, dependency, save-key change, district-ID change, Classic-game edit, export or publication was introduced.

- [ ] **Step 6: Commit the documentation and final verified changes**

  ```powershell
  $git = Join-Path $HOME "AppData\Local\GitHubDesktop\app-3.7.1\resources\app\git\cmd\git.exe"
  & $git add CHANGELOG.md docs/GODOT_PORT.md
  & $git commit -m "docs: record round 91 quality rebuild"
  ```
  If a file has no actual change, do not create an empty commit.

- [ ] **Step 7: Prepare the review handoff**

  Open or prepare the PR from `godot/round-91-quality-rebuild` to `main`, with the test results, measured performance, resource diagnostics and manual verification checklist. Do not merge, export, release or publish.

---

## Acceptance Checklist

- [ ] Fathy's 0.85-second recovery boundary is tested on both sides; the smoke partner does not erase the recovery/counter opportunity.
- [ ] Express's exact deadline and 70% fast-bonus boundary are tested; the awarded coins match the route contract.
- [ ] Supplies skipped/collected states and one-time finale aid are verified.
- [ ] Non-finite Continue snapshot values are rejected safely.
- [ ] Test-scene shutdown warnings and fuzz memory growth are measured and attributed; no diagnostic is suppressed.
- [ ] Normal gameplay performance is measured separately from fuzz-test memory, with comparable before/after scenarios.
- [ ] Existing English/Masri, touch, controller, accessibility, save and display behavior remains compatible.
- [ ] Every production defect fix has a regression test; the full Godot suite passes.
- [ ] No player-facing content or feature was added; unverified hardware checks are explicitly listed.
- [ ] Changelog and Godot port log reflect only verified work; PR is ready for Hisham, with no merge or publication.
