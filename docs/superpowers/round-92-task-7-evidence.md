# Round 92 Task 7 verification

## Automated results

Verified code commit `8e7a477f` on draft PR #92. GitHub Actions ran Quick, Flow and Fuzz. There were 175 unit checks, four smoke presets, 1,394 Flow checks and 3,202 Fuzz checks with zero failures. Repository tests and Pages build passed. Regenerating the shared data left the data files unchanged. Git reported no whitespace defects in the Task 7 code changes.

## Coverage

The selector traversal followed doors returned by `RoutePolicy.offer` across 24 branching seeds and the guided route. It reached 14 district IDs, routes of three, four and five stops, and seven endings or variants. The endings were Giza, Last Call, Pigeon Loft Roof, The Scaffold, Alexandria, South Sinai and Aswan. The fuzz suite generated 38 distinct district, stage, guided-mode and finale fixtures, compared their physical exits with the offered descriptors, and retained the original 336 random-play scenarios and orphan-node checks.

Flow exercises normal startup, invalid discovery, Continue, Replay, saves and kiosk checkpoints, physical delivery zones, contract settlement, terminal gates, legacy and Daily City. Selector traversal and fixtures do not measure input-driven route completion.

## Render checks

Captured the guide, route atlas, receipt and generated doors in English and Egyptian Arabic at 960 × 540 and 1280 × 720 on a desktop. Each resolution and language was tested with keyboard hints and with forced-touch controls. All 24 guided, Express and Supplies prompt cases used an 18-point font, showed every line and had zero glyph intersections with the measured keyboard-hint and touch-control rectangles. A separate 1280 × 720 forced-touch Last Call capture verified the terminal label while the guardian was active.

- Moved the atlas Back action to the top so initial focus no longer scrolls past the district list.
- Used the default glow for the Last Call guardian, whose data has no boss phase.
- Positioned door and relay prompts above the boss bar. The Last Call capture confirmed separation from the guardian name and health bar.

Both display sizes were simulated on desktop. A physical phone and controller remain unverified. Audio was muted for throughput and was outside this check.

## Input-only attempts from Downtown

The short attempts used movement, jump, attack, dash and interaction from the generated spawn. The longer attempts followed the in-game waypoint using the same input actions. They used starter equipment and default difficulty without repositioning, direct delivery calls or healing overrides.

| Seed | Offered exits | Short attempt rooms | Waypoint attempt seconds | Rooms | Kills | HP | Flasks | Coins | Final position |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| 597522479 | Islamic Cairo, guided | 3 | 88.6 | 3 | 3 | 26 | 3 | 4 | (2612.5, 409.8) |
| 486787669 | Islamic Cairo Express, Fifth Settlement Supplies | 1 | 89.5 | 3 | 1 | 58 | 3 | 6 | (2197.0, 416.7) |
| 664536877 | Islamic Cairo Express, Maadi Supplies | 2 | 89.6 | 3 | 2 | 90 | 3 | 2 | (2788.8, 403.1) |

All three entry checkpoints were available before and after the attempts. The probes stayed in play and reached neither a delivery door nor a kiosk. They recorded zero deliveries, deaths, contract rewards and kiosk choices. The stopping positions identify where to resume a geometry and traversal pass. These limited input sequences do not establish an impassable route.

Full guided, Express and Supplies journeys and representative three-, four- and five-stop traversals remain open. There is no measured comparison with the old campaign or the six-to-ten-minute target. Reward amounts and difficulty were left as configured.

## Diagnostics

The Windows editor import emitted a safe-save diagnostic, and the disposable input and capture harness reported object and resource cleanup diagnostics at exit. The harness was removed. The rendered Last Call script error was reproduced and corrected separately. Review runtime and audio cleanup in the dedicated follow-up phase.
