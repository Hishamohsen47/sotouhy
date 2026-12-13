# Round 92 — Delivery contract and progression implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans sequentially. Steps use checkbox (`- [ ]`) syntax. No subagents.

**Goal:** Correct the existing delivery choice information and verify the actual first-night route transitions before investigating the next geometry and runtime phases.

**Architecture:** Retain main.gd's existing delivery state machine and HUD label, and menus.gd's existing Courier shift guide. Reuse the Round 91 flow harness; temporary rendered input-driven probes are isolated and not shipped as gameplay features.

**Tech Stack:** Godot 4.7.2 GDScript, existing Node.js test wrapper, Windows Godot console/GUI builds.

**Spec:** `docs/superpowers/specs/2026-12-12-round-92-gameplay-consistency-design.md`

## Global constraints
- Godot 4.7.2, existing GDScript architecture, 960x540 logical HUD, 120 Hz physics; preserve current gameplay, stable district IDs, deterministic seeds, save keys and legacy saves.
- No new districts, enemies, bosses, weapons, rewards, abilities, mechanics, modes, or graphics settings. No dependencies, Classic edits, exports, releases or automatic merge.
- Bilingual English and Egyptian Arabic. Existing input, graphics and accessibility options remain independent. Routine benchmarks prioritize 720p Light/Standard, 1080p Standard and 1440p Standard; 1440p Light remains supported but low priority.
- Hisham handles merges. Work sequentially in the existing isolated checkout based on latest merged origin/main. Test-first for verified production defects; retain all current coverage.

## Review focus
- Far-exit threshold at 70%, base 25 at deadline, +15 now only on first eligible Express selection; test all four cases and no reward claim in non-far runs.
- Normal finale without relays versus Last Call with relays; guide must not imply guaranteed relay benefit. Supply aid is conditional and capped.
- Re-entering stage 2 or continuing a saved stage 1 must not reset elapsed time or pay twice.
- Daily, subsequent night, map-open and blocked delivery paths must not display misleading first-night bonus or permit delivery incorrectly.
- Actual EN/AR glyph shaping and touch layout at the real door; no clipping or collision with required notices.

## Phase 1 — delivery and progression (implementation steps)

### Task 1: Establish the branch and preview regressions
**Files:** godot/tests/flow_test.gd.
**Interfaces:** main.new_run(seed,false), main.start_district(false), main.door_preview(door), main.first_route_reward(door), Lang.lang, Menus.money(int).
- [ ] Verify branch from merged Round 91 (origin/main e646b91), clean worktree, local plan/spec commit; do not reset or recreate existing branches. Run quick baseline using installed Godot console executable, require 102 unit passes and four smoke presets ready.
- [ ] Extend the existing seed-65 route preview loop, preserving existing assertions. In EN/AR assert far-exit Express advertises 25 on time, extra 10, and 70% threshold; non-far Express omits extra 10 and threshold. First-night preview still shows immediate 15; when loop=1 or delivered>0 this immediate amount is absent. Supplies has no Express amounts, still requires cache collection. Daily preview has no shift details. Restore run/loop/language before subsequent assertions.
- [ ] Run flow and inspect RED output. Expected failures specifically for missing far-exit bonus/threshold, no parse errors. Do not change production code until observed.

### Task 2: Make existing copy truthful and readable
**Files:** godot/scenes/main.gd, godot/scenes/menus.gd, godot/tests/flow_test.gd; godot/scenes/hud.gd only if measured fit requires.
**Interfaces:** main._shift_preview(express: bool) -> String, main.door_preview(door: Dictionary) -> String, existing Courier shift guide entry, HUD.door_action Label.
- [ ] Update the existing _shift_preview only to describe the conditional far-exit bonus using existing Menus.money formatting; compact EN equivalent "Express · 25 gineih on time · +10 by 70% of limit"; Masri equivalent "إكسبريس · 25 جنيه في المعاد · +10 لو خلصت في 70% من الوقت". Non-far branch retains existing base reward; existing immediate reward suffix remains separate. Adjust phrasing only for measured fit, never omit the condition.
- [ ] Before guide change, add assertions for guide copy (read the current menu entry's owning constant/function, then assert both language strings explain the conditional relay benefit and actual capped Supplies aid). Run RED. Update the existing guide, not a new page, with current reward rules; do not conflate the separate normal delivery flask with the cache. Run flow GREEN; keep actual reward logic unchanged.
- [ ] Use rendered isolated-profile scenes at actual door zones (no --doors relocation). Capture Express and Supplies, English/Masri, desktop and forced touch at 960x540 and 1280x720. Check rendered font size, full text, wrap height, action label and control/notification overlap. Existing label width is 670 logical px; initial height 30 px. If text does not fit, first shorten redundant words; if still needed, make the existing label accommodate two lines within available space and add an actual layout regression before code. Verify no layout changes on other prompts.
- [ ] Run flow, confirm all prior + new assertions pass, no errors, and commit the verified preview/guide/layout changes only.

### Task 3: Progression contract and real traversal evidence
**Files:** godot/tests/flow_test.gd; temporary probe files under godot/tests (remove after review); local ignored evidence logs. Production owner only if a reproducible defect is found.
**Interfaces:** main._try_delivery_door() -> bool, main.delivery_exploration() -> Vector2i, main._deliver(ex: Dictionary), main._settle_shift(), main._prepare_shift_entry(), main._suspend(kiosk=false), main.continue_run(), main._open_map(travel:bool), main._close_map().
- [ ] Extend Round 91 boundary cases: assert far-exit exactly 70% awards 35 once, after 70% but before deadline 25 once, late zero; use nonzero start times for values exactly representable to avoid cancellation ambiguity. Assert on-time Express pre-tunes first relay only in actual relay finale. Assert collected cache grants its capped flask, then one capped flask and +35 capped HP in finale, with no repeat on reentry.
- [ ] Add Continue round-trip checks for a stage-1 contract in progress: original started time and elapsed run.time preserved, outcome unchanged, already-collected cache does not respawn, saved coins/flasks preserved. Validate map pauses gameplay time and blocked door retains stage/coins/delivered count; use actual door zone and existing exploration gate rather than forcing _deliver. Run flow; if behavior fails, isolate root cause with RED and fix smallest owning code. Do not arbitrarily adjust economy, timers or exploration requirement.
- [ ] In isolated save profile, start seed 42 at original spawn and attempt each route using actual movement/jump/attack/down and in-game map navigation. Record route choice, elapsed simulated time, explored rooms, HP/deaths, exact blocking geometry, stage and reward. Continue through second delivery and finale where feasible. Repeat seed 3/65 if needed to reproduce or disambiguate a failure. Log unfinished attempts as such. A controlled fixture, teleport or direct state change is not traversal evidence.
- [ ] Compare actual outcome with preview and regression matrix. Retain evidence for geometry phase. Commit test additions/verified fixes only. Report completion and blockers at checkpoint before geometry work.

## Verification commands
Use existing installation; no new dependencies:
```powershell
$env:GODOT_BIN = Join-Path $HOME "Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
node tools/godot-check.js quick
node tools/godot-check.js flow
node tools/godot-check.js full
```
Full suite required before PR; baseline 102 unit, 1138 flow, 1347 fuzz, four smoke presets. Check git diff --check, no unexpected generated data changes and clean scoped commits.

## Remaining approved Round 92 phases
After this phase: geometry/fairness, runtime profiling (frame gaps and audio lifecycle), accessibility, final verification and PR. Produce focused plans using actual findings before changing those systems. Do not open a premature PR for incomplete Round 92. Preserve the raw profiling evidence and existing Round 91 tests.
