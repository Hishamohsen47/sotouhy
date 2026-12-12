# Project-wide Quality Rebuild Design (Round 91)

## Intent

Strengthen the existing Godot game through evidence-led technical and gameplay work, without expanding its content. The seven quality objectives are engineering standards for this rebuild, not a mandate to change seven unrelated systems in one round.

Round 91 starts with the Downtown prototype already in the game: Fathy's ticket encounter, its smoke-afreet partner, and the existing Express/Supplies delivery choice. Audit the systems they touch, establish a repeatable quality baseline, and fix only defects or weaknesses demonstrated by tests, profiling, or playtesting. Use what this slice teaches us to decide which existing systems and districts deserve the next pass.

The goal is a more coherent, reliable and polished game—not a larger game.

## Approaches

1. **Prototype-first, evidence-led (chosen):** use the Downtown encounter and route choice as a controlled slice; apply all seven quality standards to it, fix verified problems, and expand the audit based on evidence. This gives us a playable reference and limits regression risk.
2. **Whole-campaign audit first:** inspect all 14 districts and systems before changing anything. This gives broader initial coverage, but delays learning from the prototype and creates a large diagnosis phase.
3. **Broad hardening sweep:** change architecture, balance, performance and compatibility across the project at once. This creates the largest immediate diff and the highest risk of regressions without proving which changes matter.

The chosen approach combines the first option with the second option's audit discipline. Do not broaden the implementation just to make the round look larger.

## Goals

- Make the existing Downtown teaching encounter readable, fair and consistent across deterministic seeds.
- Verify that route previews, route selection, delivery outcomes and actual rewards describe the same existing contract.
- Inspect the architecture and important state transitions around combat, HUD, maps, saves and delivery flow; improve boundaries only where a real problem is found.
- Establish repeatable performance and memory measurements, separate from the cost of the automated test harness.
- Audit existing English and Egyptian Arabic guidance, accessibility settings, input methods and supported display sizes.
- Add regression coverage for demonstrated gaps while preserving the existing test suites.
- Produce a prioritized evidence-based list of remaining issues for later rounds.

## Non-goals and anti-goals

- No new enemies, districts, story, weapons, perks, abilities, mechanics, modes, rewards, progression systems, menu pages or optional activities.
- No content expansion disguised as balancing or polish.
- No wholesale rewrite, file splitting or dependency addition solely for architectural neatness.
- No arbitrary damage, timing or difficulty changes without playtest evidence.
- No weakening, skipping or suppressing tests and engine diagnostics to obtain a green result.
- No changes to the archived Classic game in `game/` or its generated artifact.
- No export builds, store release, publication or merge. Hisham handles the merge.

## Scope: seven quality objectives

### 1. Deep technical improvements

Review the responsibilities and coupling of `godot/scenes/main.gd`, `godot/scripts/combat.gd`, `godot/scripts/room.gd`, the save autoload and the HUD. Pay particular attention to state ownership, repeated scene/room refreshes, encounter setup, save-snapshot validation and resource lifetimes. The two central scripts are currently about 3,473 and 3,940 lines; size alone is not a reason to split them. Make the smallest change that improves a demonstrated boundary or defect, with tests around the affected contract.

### 2. Gameplay refinement and balancing

Use Fathy and the smoke afreet as the first controlled encounter. Review warning readability, the marked ticket strip, jump-clear timing, recovery/counter opportunity, partner release timing, damage, spacing and player response options. Exercise Downtown seeds 3, 42 and 65, then use additional seeds or loadouts only where they reveal a real edge case. Preserve the distinct jobs of the two existing enemies. Do not add attacks or enemies.

Review Express and Supplies as existing alternatives: compare their previews with their actual conditions, outcomes and rewards, including the immediate rooftop reward and the later finale assistance. Balance only when repeatable playtest evidence shows that one choice or encounter is unfair, unclear or ineffective.

### 3. Performance optimization

Capture comparable measurements before and after changes. Separate normal gameplay performance from editor/import cost and from automated fuzz-test cost. Profile the Downtown encounter, room transitions, HUD/map activity and representative visual effects. Record frame-time distribution, frame rate, memory use and any avoidable repeated work. Establish thresholds only after measurements are repeatable; avoid flaky wall-clock CI gates.

The initial full-check run completed, but its random-play test process reached approximately 4.1 GB working set / 4.1 GB private memory on this PC. That measurement belongs to the headless fuzz run, not ordinary gameplay, and must be investigated separately before drawing conclusions about game memory.

### 4. Existing systems and interactions

Test the seams between the encounter and its surrounding systems: HUD prompts and optional notifications, route arrows and manual waypoints, map/pause transitions, door interaction, route selection, delivery settlement, reward grants, save suspension and Continue. Verify that state changes happen once, in the correct order, and do not leave stale prompts, arrows, rewards or input state behind.

### 5. Overlooked inconsistencies

Audit player-facing guidance against current mechanics and route geometry in both English and Egyptian Arabic. Recheck the known stale Helwan and El-Shobak references to steam/haystack boosts removed in Round 84. Check that names, button prompts, route descriptions, notices, rewards and save/progression status agree with what the game actually does. Correct only confirmed mismatches.

### 6. Accessibility and compatibility

Review the existing keyboard, mouse, controller and touch paths; Xbox/PlayStation glyphs and rebinding; English and Arabic RTL layouts; reduced flashing; light graphics; colour-blind assistance; notification readability; and 960x540, 1280x720 and 1440p display behavior. Automated coverage does not replace physical-device checks. Record any phone or real-controller check that cannot be performed in this environment for Hisham's manual verification.

### 7. Automated testing and reliability

Build on `node tools/godot-check.js full` and its existing unit, smoke, campaign-flow and random-play suites. Inspect current coverage before adding tests: the flow suite already exercises Fathy across seeds 3, 42 and 65, bilingual approach guidance, warning and recovery behavior, partner timing, route previews and reward conditions. Extend those tests for uncovered edge cases rather than duplicating assertions.

Add regression tests before behavior changes. Preserve seeded reproducibility, stable district IDs, existing save/profile compatibility and all existing test modes. Triage ObjectDB/resource shutdown diagnostics rather than hiding them.

## Baseline observed on 2026-12-12

- Active game: Godot 4.7.2; project version 0.8.48; logical viewport 960x540; compatibility renderer.
- The inspected checkout is clean. Its tree matches `origin/main` exactly (local HEAD `43bca48`; `origin/main` `1046b2d`). The implementation branch must start from the latest `origin/main`, not reuse the old Round 90 branch.
- `node tools/godot-check.js full` completed with exit code 0: 101 unit checks, four smoke presets ready, 1,111 campaign-flow checks and 1,009 random-play checks. Total runtime was about 247 seconds; random play took about 180 seconds.
- The four smoke presets emitted shutdown diagnostics: 14–18 leaked ObjectDB instances and 6–8 resources still in use per preset. Random play emitted 54 leaked ObjectDB instances and 22 resources still in use. These did not fail the current runner, but they are a reliability/resource-lifecycle investigation item.
- The random-play process reached about 4.1 GB working set / 4.1 GB private memory during the run. This is a test-harness observation, not yet evidence of the normal game's runtime footprint.
- Existing tests already cover 720p and 1440p render-target sizing, save-slot and Continue flows, touch input, pad rebinding, bilingual strings and the Downtown encounter/route behavior. Physical phone and real-controller verification remain separate.

## Constraints

- Keep Godot 4.7.2 and the existing GDScript architecture unless evidence requires a narrowly scoped change.
- Keep the existing 960x540 logical coordinate system and 120 Hz physics behavior unless a tested defect requires otherwise.
- Preserve deterministic generation, district IDs, save keys and backward compatibility, existing player-facing content, English/Masri coverage and current accessibility settings.
- Add no dependencies.
- Work from a separate clean checkout based on latest merged `main`; keep changes inside the active Godot project and its necessary tests/docs.
- Follow the repository workflow: focused regression tests, full Godot checks, changelog and Godot port-log updates, then report the PR for Hisham to review and merge.

## Acceptance criteria

1. Fathy and the smoke partner remain distinguishable and fair: the warning communicates the danger, the player has a real response window, and the partner does not erase the ticket encounter's intended recovery/counter opportunity across the tested seeds.
2. Express/Supplies previews accurately describe the existing conditions and outcomes in English and Masri; actual settlement and rewards match the selected route and collected/skipped cache state.
3. Every implemented defect fix has a regression test. Existing test coverage is retained; the full check passes with no new script or parse errors.
4. Resource warnings and fuzz memory use are investigated and attributed. Fix issues in touched code; document unrelated pre-existing diagnostics without suppressing them.
5. Performance is measured in comparable scenarios before and after. No material regression beyond repeatable measurement noise is accepted; any target is based on the recorded baseline rather than an invented number.
6. Existing input, language, accessibility, save and display behavior remains compatible. Manual-only checks are listed clearly.
7. No new gameplay content or player-facing feature is introduced. If one of the seven audit areas has no demonstrated defect in this slice, record that finding instead of forcing a code change.

## Implementation sequence

1. Start a clean Round 91 checkout from latest merged `origin/main`.
2. Record the test, memory and gameplay-performance baseline; investigate the existing shutdown and fuzz-memory diagnostics.
3. Play and test the Downtown encounter and route choice across the selected deterministic seeds. Map each finding to one or more of the seven quality objectives.
4. Rank findings by player impact, reliability risk and evidence. Implement only the highest-value confirmed corrections, with failing regression tests first.
5. Re-run focused checks after each change, then the full suite and comparable performance measurements.
6. Update the changelog and Godot port log with actual changes, test results, known limitations and precise manual verification steps.
7. Report the completed Round 91 work for review. Do not merge or publish.

## Builder decisions

The builder may choose the specific code seams, profiling method and test organization after inspecting the relevant implementation. Those choices must preserve the constraints above and be justified by evidence. Do not turn this design into a broad refactor or a content roadmap.
