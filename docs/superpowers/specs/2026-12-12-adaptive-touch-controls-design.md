# Adaptive Touch Controls Design (Round 90)

## Intent
On touch devices, Abu Saree can reach the screen edges and become obscured by the fixed on-screen controls. Keep the established layout and make only the controls visually recede when they overlap the character.

## Approaches
1. **Per-control proximity fade (chosen):** calculate Abu Saree's position in the existing 960x540 HUD coordinate space, then smoothly fade only nearby touch-control artwork. This preserves muscle memory and leaves every touch target active.
2. **Dynamic repositioning:** move controls away from Abu Saree. Rejected because controls would move under the player's thumbs and could become harder to reach or learn.
3. **Fade or hide whole control clusters:** simpler, but would dim unrelated actions and could hide controls the player still needs.

## Approved design
- Use `hud.cine.nour_screen()` as the player position; it already reports coordinates in the same logical 960x540 space used by `TouchPad`.
- Fade each visible `TouchScreenButton` according to the distance between its visual centre and Abu Saree. Include the left analog stick's background, ring and thumb in the same behavior.
- Treat the character as a 36 px visual radius, each button as half its texture width, and the stick as its existing 57 px radius. Reach 22% opacity at overlap, then ease back to full opacity across a 30 px margin.
- Change only visual alpha. Do not move controls, change actions or hit shapes, or disable input. Restore full opacity outside active gameplay and while the map is open.

## Goals and non-goals
**Goals:** preserve positions and input behavior; make overlapping controls less obstructive; keep the fade smooth and reversible; cover both the analog stick and buttons in automated tests.

**Non-goals:** redesign the control layout, change movement/combat/camera behavior, add player-facing copy, or modify the archived Classic game.

## Constraints and acceptance
- Godot 4.7.2; no new dependencies.
- Use the existing logical 960x540 HUD coordinate system so the fade scales with the game's existing `canvas_items` / `keep` display setup.
- Verify that a faded button still emits its original input action, the stick still receives movement, map mode restores normal opacity, and the full Godot quick/flow/fuzz checks pass.
- The full suite covers the existing 720p and 1440p render-target sizing checks; manual phone verification of touch overlap at 960x540 and 1280x720 in English and Egyptian Arabic remains a release check.
