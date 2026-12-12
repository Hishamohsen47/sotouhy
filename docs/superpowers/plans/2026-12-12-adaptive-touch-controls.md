# Adaptive Touch Controls Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make touch controls visually fade when they overlap Abu Saree without changing their positions or input behavior.

**Architecture:** `TouchPad` will compare the player's existing HUD screen position with the centres of its buttons and analog stick. It will change only visual alpha, using the same 960x540 logical coordinates as the HUD; the touch shapes and actions remain untouched.

**Tech Stack:** Godot 4.7.2, GDScript, existing Godot flow tests and `tools/godot-check.js`.

**Spec:** `docs/superpowers/specs/2026-12-12-adaptive-touch-controls-design.md`

## Global Constraints
- Keep all touch-control positions, action names, visibility rules, hit shapes and movement behavior unchanged.
- Use the 960x540 logical HUD coordinate space returned by `hud.cine.nour_screen()`.
- Fade only visible controls during gameplay; restore full opacity when the map is open or the pad is inactive.
- Do not modify the archived Classic game or add dependencies or player-facing strings.

## Review Focus
- Player overlaps the left stick: background, ring and thumb fade together, but movement input remains enabled.
- Player overlaps a right-side action button: only nearby buttons fade; the action and hit shape remain intact.
- Smaller 44 px controls use their own visual radius rather than the large-button radius.
- Map, pause and non-gameplay states restore opacity and preserve the existing map-control visibility rules.
- The fade uses logical HUD coordinates and remains consistent under the existing aspect-preserving display scaling.

---

### Task 1: Add adaptive visual fading to touch controls

**Files:**
- Modify: `godot/scenes/touch_pad.gd`
- Test: `godot/tests/flow_test.gd`
- Modify: `CHANGELOG.md`
- Modify: `docs/GODOT_PORT.md`

**Interfaces:**
- Consumes: `main.hud.cine.nour_screen()` for the player position; existing `TouchScreenButton.position`, `texture_normal`, and `action` values.
- Produces: visual alpha updates in `TouchPad._process()` and the analog-stick `_draw()` path. No new gameplay or input API is exposed.

- [x] **Step 1: Write the failing flow assertions first.**

Extend the existing touch-control flow test. Place the real player at a chosen HUD coordinate using the existing camera transform, then invoke the real pad process. Assert that an overlapped action button fades but remains visible and keeps its action; tapping it still presses that action; a distant button returns to full opacity; the analog stick fades but still responds to a drag; and map mode restores full opacity.

- [x] **Step 2: Run the focused flow test and verify RED.**

Run: `node tools/godot-check.js flow`
Expected: the new overlap-opacity assertion fails because controls remain fully opaque; no GDScript parse error.

- [x] **Step 3: Implement the minimal visual-only fade.**

In `godot/scenes/touch_pad.gd`, add a distance-based alpha helper with a 36 px player radius, each button's actual visual radius, the existing 57 px stick radius, a 30 px easing margin, and a 0.22 minimum alpha. Call it after the existing button-visibility updates. Fade the stick's drawn colors together. Reset alpha when the pad is hidden or the map is open. Do not alter button positions, `action`, `shape`, `visible`, or `_input` behavior.

- [x] **Step 4: Re-run the focused flow test and verify GREEN.**

Run: `node tools/godot-check.js flow`
Expected: the new touch-overlap assertions and all existing campaign-flow checks pass with `0 failed`.

- [x] **Step 5: Run the complete Godot verification suite.**

Run: `node tools/godot-check.js full`
Expected: import, unit tests, all four smoke presets, campaign flow and random-play fuzz checks complete with exit code 0 and no script/parse errors.

- [x] **Step 6: Record the round and manual playtest instructions.**

Add a Round 90 changelog entry and a dated Godot port-log row. Include manual checks at 960x540 and 1280x720, in English and Egyptian Arabic, including a player position over the left stick and a right-side action button.

- [x] **Step 7: Commit the implementation.**

Run: `git add -- godot/scenes/touch_pad.gd godot/tests/flow_test.gd CHANGELOG.md docs/GODOT_PORT.md && git commit -m "Godot round 90: fade touch controls under player"`
Expected: one focused implementation commit; the design and plan documents remain in their own earlier commit.
