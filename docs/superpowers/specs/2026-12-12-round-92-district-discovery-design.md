# Round 92 — Campaign discovery and district progression design

Status: proposed for Hisham's design approval. This supplements the approved Round 92 quality-rebuild design and supersedes its assumption that every normal Downtown opening offers two contracts. Task 2 is already committed at d40f88c; retain its truthful previews and HUD fixes for branching nights. Do not implement progression changes or start the old Task 3 traversal plan until this design is approved and its implementation plan is revised.

## Intent and scope

Make district discovery intentional rather than offering unfamiliar destinations randomly from the beginning. Give a new courier one guided three-stop night, then progressively open the existing route graph. A fixed destination does not mean a fixed room layout: retain seeded layouts, exploration, combat, delivery gates, kiosk perks, story, recovery, and existing district identities. Do not add content, new rewards, extra nights per run, abilities, enemies, mechanics, or menus.

## Approaches considered

1. Existing two random doors from the first district: immediate variety, but no controlled introductory sequence.
2. Guided first night of three districts, then branching across progressively available destinations (chosen approach, approved in conversation). Fits the existing three-slot route and Giza's finale, and limits onboarding complexity without sacrificing future replayability.
3. Four or more compulsory districts before branching: teaches more content, but changes run length, fixed route-size validation, kiosk indexing, receipts, ending pacing and potentially difficulty. Not chosen.

The exact graph, gates, legacy migration, and treatment of introductory contract rewards below are proposed builder decisions awaiting approval, not already authorized implementation decisions.

## Exact proposed graph

### Guided opening (new profile, until the introductory normal night is completed)

```
Downtown [0] -- one delivery door --> Islamic Cairo [1]
Islamic Cairo [1] -- one delivery door --> Giza [3]
Giza [3] -- existing finale and ending --> branching available
```

Use route [0, 1, 3], stage 0..2, loop 0, existing normal campaign layout generation. Giza remains a finale, not a pass-through district. Last Call is still a Giza variant, not a fifteenth district. A single physical exit must be represented consistently in the generated layout, maze exit metadata, room visuals, minimap, objective markers, interaction zones and destination preview. Do not just hide a second door. Ordinary alternate paths, kiosks, vaults, secrets and procedural variation remain. Death before completing Giza allows another guided attempt; a saved run resumes at its existing checkpoint. Already earned profile discoveries are not erased.

### Branching nights (all subsequent normal nights and future normal runs on that profile)

Downtown always remains the start and offers two distinct middle-district doors selected from the currently available pool. A middle district leads to Giza; the existing later-night alternatives remain when eligible. Each night still contains exactly three deliveries.

| Tier | Stable IDs | Added middle destinations | Availability rule |
| --- | --- | --- | --- |
| Intro | 0, 1, 3 | Downtown, Islamic Cairo, Giza | New profile |
| Urban | 2, 4, 7 | Zamalek, Maadi, Pigeon Loft Roof | Complete the guided Giza finale |
| Traversal | 5, 6, 8 | Helwan, El-Shobak El-Gharbi, The Scaffold | Deliver in at least one Urban middle district (2, 4, or 7) |
| Outer Cairo | 9, 10 | Fifth Settlement, 6th of October City | Deliver in at least one Traversal middle district (5, 6, or 8) |
| Regional | 11, 12, 13 | Alexandria, Sinai, Aswan | Reach an eligible gateway in an existing later-night run |

Islamic Cairo remains available in all branching pools. Urban pool = [1,2,4,7]; Traversal pool = [1,2,4,5,6,7,8]; Outer pool = [1,2,4,5,6,7,8,9,10]. These are cumulative pools, not mandatory destinations. Completing a delivery (not merely seeing a door, entering a district, defeating an enemy, or completing an optional checklist) earns the next tier. The tier gate can be satisfied on a successful middle-district delivery even if the player later dies; new options take effect at the next night boundary or new normal run. No requirement to complete all three districts of a tier. Later-night means the existing loop > 0, not an account-wide counter. No change to the existing loop difficulty increment.

All 14 IDs remain unchanged. Difficulty grouping is a design hypothesis based on existing district definitions and traversal cues, not a proven ranking: Downtown diff 0; Islamic Cairo diff 1; Giza diff 3 finale; Maadi and El-Shobak inherit diff 1, Zamalek and Helwan diff 2; Pigeon Loft uses the El-Shobak base with slow planter lifts; Scaffold uses the Helwan base with fast suspended platforms. The outer-city routes inherit their original base settings. Do not adjust numbers solely to force tiers to match an assumed difficulty ladder.

### Finale edges

- Every eligible middle destination (1,2,4,5,6,7,8,9,10) retains its ordinary Giza exit [3].
- At loop > 0 retain the existing Last Call alternative (Giza [3] with final_signal true), subject to the existing generator's valid exit placement. No Last Call during the guided opening.
- At loop > 0 retain precisely the existing regional gateway edges: 5 -> 13 (Helwan -> Aswan), 6 -> 13 (El-Shobak -> Aswan), 9 -> 12 (Fifth Settlement -> Sinai), 10 -> 11 (6th October -> Alexandria).
- Aswan can become available once the Traversal pool opens, through Helwan or El-Shobak. Sinai and Alexandria become available once Outer Cairo opens. Regional status is availability to plan a gateway, not automatic discovery of the regional finale. Actual regional arrival marks it visited; completing its parcel/ending marks delivery.
- Preserve the existing ordinary/Last Call/regional exit choices rather than inventing direct transfers, regional loops, or new endings. Region completion ends that night exactly as today.
- Results-screen regional planning may request only a gateway in the available pool; preserve the existing preferred/discovered gateway preference within that eligible set. Locked destinations cannot be selected through the journal or kiosk fallback. Explain the unlock condition in existing bilingual UI. No extra planning screen.

### Door selection and determinism

Freeze the set of available middle destinations and the guided/branching mode at the start of each night. Use the existing seed/night-based selection (separate route RNG), with a deterministic sorted pool and an explicit eligibility filter. For a branching night, select two distinct allowed destinations. If any available destination has never been delivered, guarantee at least one such destination among the two (so discovery does not depend on repeatedly hoping for an unknown door). Where an eligible regional gateway is explicitly requested, reserve one of the two door slots for it; the other can prioritize a not-yet-delivered destination. Keep the existing later-night gateway bias when it does not violate eligibility or the new-destination guarantee. No duplicates; known routes remain selectable when the pool allows them. Freeze selected IDs/order and relevant policy inputs for Continue and same-seed Replay rather than recomputing them from mutable profile progress. Daily City uses its unchanged selection and seed policy.

## Delivery contracts

The guided opening contains no Express or Supplies choice. It is a standard delivery route. Do not silently assign Express because the only door happens to be array index 0. The guide and preview should make the guided destination clear without contract wording. No immediate 15-gineih Express payment, timed Express bonus, cache flask or contract finale aid on this opening. Ordinary delivery banking, flask, time/score, kiosk and existing district-completion rewards remain unchanged. This deliberately changes the first-time player's available economy relative to Round 91, so compare the guided route's actual starter-loadout clear and healing needs against the current version; do not introduce compensation or balance changes without evidence and separate approval.

Once branching is available, keep Round 92 Task 2's accurate previews and original contract conditions on the two doors. The immediate +15 remains tied to the existing first eligible Express selection on loop 0; continuing directly to night 2 after the guided night does not pay that first-night bonus. On future normal runs starting at loop 0, branching Express retains it. Preserve the existing 25 on-time payout, far-exit additional 10 within 70%, conditional relay help, Supplies cache flask and capped finale healing/flask. No new reward. Update existing Delivering guide so it does not imply that every first opening is a choice. Gate contract creation, immediate reward, layout logic and payout together; don't rely on physical door array index alone to tell whether a guided route has a contract.

## Persistent discovery and compatibility

Existing Save.DISTRICT_STEPS lists checklist requirements for only IDs 0,1,2,3,9,10,11; do not use checklist completion as a universal district gate and do not extend checklist rewards to untracked districts. Existing seenD records narrative visits, and route_journal records regional/finale exits and ending cards. Preserve both. Add only minimal versioned, profile-local discovery data needed for the remap: intro_completed, visited_ids, delivered_ids, legacy_open. These are proposed additive fields under a single route_discovery key, not a new economy or menu. Derive unlocked pools from these data; never store independently drifting unlock flags. Mark visits at actual normal district entry and deliveries at successful normal delivery settlement; mark intro_completed at normal guided Giza completion. Idempotent, validated integer IDs, no duplicates, atomic existing save write/rollback semantics, no reward for changing discovery. Daily, practice, screenshot/test setup must not advance persistent campaign discovery. Do not relock a district because of death or replay.

Legacy policy:
- Keep all pre-existing progress, ending cards, banked Noor, workshop upgrades, district IDs, save slots and valid suspended runs. No mass save rewrite.
- An unversioned profile with established campaign evidence (a recorded win, seen middle/finale district, delivered middle/finale step, regional/finale journal entry, or valid existing normal suspend) is grandfathered into the existing open route pool. Existing wins can include Daily, so this is intentionally generous to old profiles rather than risk removing options. Seed genuinely evidenced visits/deliveries only; never fabricate completion to unlock old content. Old profiles without established campaign evidence may start the guided introduction. Fresh profiles initialize new policy explicitly before their first normal night. Daily/practice must not initialize or mutate discovery.
- Existing suspended runs without the new route-policy fields remain on their original generation/door rules until the run ends. Do not merge fresh policy defaults into a legacy snapshot on Continue. New snapshots retain [route0,route1,route2], the current stage and the frozen policy (mode, allowed middle IDs, selected IDs/order or deterministic inputs, eligibility and new-destination inputs). Validate the optional fields without breaking old snapshots; malformed new metadata must be handled safely and must not silently reopen locked routes. Preserve existing difficulty, daily, layout, shift and regional flags. Exact migration/serialization tests required.
- Same seed plus same night, layout version and frozen policy reproduces the same exits. Explicit Replay of a recorded opening should reproduce its policy, not become a different route simply because an unlock was earned meanwhile. A new normal run uses the latest profile eligibility. Any new policy field/version must be scoped to normal campaign; test fixtures and legacy saves retain their original mode unless explicitly requesting the guided policy.
- Keep each profile independent. Existing district checklist progress and route journal ending status remain independent of accessibility/visit/delivery state. Reuse the existing atlas/journal/district status UI to indicate locked, available/unvisited, visited and delivered where useful; explain availability separately from checklist complete. Use labels/shape as well as color, in EN and Masri. No new menu or rewards.

## Integration boundaries found in the current code

- main.gd new_run, start_run, replay, next_night, continue_run, _valid_suspend, _pick_doors, pick_route, _deliver, _after_deliver, _advance, first_route_reward, door_preview, _setup_shift_room: three-slot route, frozen generation policy, deterministic destination assignment, existing contracts and persistence.
- scripts/maze.gd generate and its DistrictRoutes/LanternMaze planners currently assume split_finale OR di == 0. Thread guided single-exit intent explicitly into planning before room construction; keep default legacy behavior. Verify physical room, maze metadata, key/lock objectives, minimap, map waypoints, delivery exploration and seeded topology all agree. No deletion of alternate physical door after construction as a substitute for correctly generating one exit.
- autoload/save.gd: existing transactional write path, district step whitelist and profile slots; do not change checklist bonus or old fields. Implement additive validated discovery policy and explicit save-error behavior.
- menus.gd show_routes, pick_route, route_journal, district status and existing Delivering guide; route_atlas.gd currently depicts selected Greater Cairo/gateway pins and national finales, not all 14 district connections. Adapt existing presentation rather than build another screen. Use a single route policy source so journal, fallback and physical doors cannot disagree.
- tests/flow_test.gd, tests/run_tests.gd, tests/fuzz_test.gd and existing rendered probe evidence: preserve Round 91/92 tests and fixtures; add targeted policy tests before implementing. Existing layout regressions remain valid on branching nights.

## Acceptance and implementation gates

1. Fresh profile: exact three-stop guided route, one actual exit per district across representative seeds and all seeded layout modes supported for that policy; no alternate contract preview or reward; full delivery and ordinary finale, existing ending preserved.
2. Branching: test every pool and threshold, retry/death/Continue, later-night gateway behavior, locked-route rejection at every selection path, same-seed replay, 14/14 district reachability (graph proof plus generation tests; not a claim of human playability). From a fresh profile, all 14 reachable through normal play with no practice, Daily, debug, save manipulation or paid unlock. Include every existing Giza/Last Call/regional ending path.
3. Persistence: legacy profiles and normal/daily suspended snapshots continue unchanged; no renumbering, no loss of journal/rewards, no cross-slot unlocks, no duplicate unlock or reward. Malformed new fields handled without crash or unauthorized route expansion. Test saved policy before/after new discovery.
4. Rendered actual-door preview and atlas/journal/fallback verification in EN/Masri at desktop/forced-touch 960x540 and 1280x720; no new prompt clipping. Existing graphics modes remain intact.
5. Natural input-driven guided run from original spawn, then branching Express and Supplies route attempts, with starter equipment and normal speed. Record elapsed time, actual selected destinations, rewards, deaths and geometry obstructions. A route graph or direct _deliver fixture does not prove traversal. Attempt representative routes, then reuse findings for approved geometry/fairness phase. If introductory difficulty or economy is worse, present evidence and request a balance decision instead of silently adjusting.
6. Full Godot suite, unchanged generated data where appropriate, no new engine diagnostics; test old policy and Daily separately; record limitations. No content expansion, new achievement/reward, Classic edits, exports, dependencies or merge.

## Builder decisions and sequencing

The detailed migration helper placement and test architecture are builder choices, provided the policy is centralized and the contracts above are preserved. Implementation plan must revise Round 92 Task 3 to establish the new graph/save compatibility, test guided/branching generation, then complete actual traversal. Later geometry, runtime and accessibility work remains evidence-led. Do not expand to the next district design merely because it is unlocked; Downtown still establishes the combat/quality reference. Hisham reviews the exact proposed tier assignment and the guided opening without Express/Supplies before implementation. No independent reviewer; design self-reviewed against inspected current source and the three-slot constraints.
