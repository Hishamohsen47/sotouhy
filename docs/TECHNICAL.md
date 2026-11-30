# Sotouhy: technical documentation

This file explains how the code works so that a developer, or an AI, can change it without breaking anything.
Line numbers refer to `src/sotouhy.artifact.html` (v6.0, 1686 lines; section line numbers below are from v5 and have moved by about 10 to 50 lines, so search for the section markers). In `game/index.html` every line sits **8 lines lower**, because of the wrapper.

---

## 1. The big picture

- **One file.** The page holds the HTML, CSS and JavaScript together: `<style>` for the menus, then a `<canvas id="game">` plus the overlay `<div>`s (title, kiosk, game over), then one `<script>`.
- **No libraries and no assets.** Every picture is drawn with Canvas 2D calls, and every sound is made with Web Audio oscillators, noise and a Karplus-Strong plucked string. Nothing is downloaded at runtime, except two Google Fonts (Reem Kufi and IBM Plex Mono). When you're offline the game falls back to system fonts.
- **Fixed logical resolution of 960×540.** The canvas backing store is `960·DPR × 540·DPR`, with DPR capped at 2, and CSS scales it to fit the window.
- **One global state machine** in the variable `state`:

```
title ──Start/Daily──▶ intro ──(cards finish)──▶ play ──door reached──▶ deliver ──▶ kiosk ──▶ intro (next district)
                                                  │                                  │
                                                  └─life = 0────▶ dying ──▶ over ◀───┘ (after the final district)
over ──"Another night"──▶ intro (loop+1, harder)    over ──"Workshop"──▶ title
```

- **Main loop.** `frame(now)` (line ~1412) runs on `requestAnimationFrame`:
  1. `pollPad(dt)` reads the controller.
  2. If `state==='play'`, it runs `step(h)` in substeps of about 1/120 s, unless `hitstop>0`.
  3. Then `render(dt)` draws everything.
  - `dt` is capped at 0.05 and multiplied by `slowmo`, which is used for the boss kill and for dying.

## 2. File map (section markers in the script)

| Line | Section | What's there |
|---|---|---|
| 1–210 | HTML + CSS | `<title>`, fonts (Reem Kufi, IBM Plex, **Cairo** for Arabic), CSS including the `:root[lang=ar]` RTL rules, touch buttons (with ✺ skill), title / kiosk / over panels with `data-ar` translations, workshop `#shop`, `#radioBtn`, `#langBtn` / `#langBar` |
| 211 | **basics** | `W,H`, `$()`, `ctx` (a `let`, because `lit()` swaps it), `rng` + `mulberry`, **i18n helpers `lang`, `tr()`, `FM()`, `nm()`, `dsc()`**, helpers, the `store` wrapper |
| 230 | **districts** | `DISTRICTS[]`, now also with `subA`, `warnA` (Arabic), and `rim` / `fog` colours used for lighting |
| 252 | **audio** | `MAQAM`, `Music`, instruments, radio (`STATIONS`, `stName()`), the sha'bi / mahraganat / takht schedulers, `sfx` |
| 433 | **background layers** | `genLayers(D)`: far and mid skylines, plus the **blurred foreground** (`layers.fore`) and the **fog sheet** (`layers.fog`) |
| 505 | **level generation** | `genLevel(di,loop)` |
| 593 | **combat data** | `WEAPONS`, `SECONDS`, `META_DEF` (with `an`/`dA`), **`SKILLS`**, meta load/save, `renderShop`, `pool` |
| 635 | **state** | `P` (now with `hp, max, trail, hpFlash, mana, manaMax, skill, skillCd, ward`), `newRun`, `startDistrict` |
| 654 | **input + gamepad** | keyboard (`SKL` = Q/I/V), `pollPad` (RB/LT = skill), actions including **`onSkill()`** (line ~742) |
| 767 | **update** | **`heal()`, `hurt(fromX, cause, dmg)`**, combat, enemies, projectiles (including skill `bolt`s and `L.fx` rings), **`step(dt)`** (line ~941; it also handles mana regen and the life trail), `deliver`, `score` |
| 1059 | **perks / kiosk** | `PERKS[]` (with `an`/`dA`/`tA`), kiosk, routes, game over, `CAUSE_AR`, **`applyLang()` / `toggleLang()`** (line ~1125) |
| 1139 | **drawing** | `shade()`, `poly()`, **`box3d()`** (1162), `drawBuilding`, **`lit()`** (1291), `groundBelow`, **`contactShadow()`**, characters and enemies (`drawEnemy` → `drawEnemyBody` + `drawEnemyOver`), **`drawBars()`** (1451), `drawHUD`, **`drawRays()`, `drawFog()`, `drawGlow()`** (1525+), `drawLights` |
| 1574 | attract | title-screen camera drift |
| 1577 | **main loop** | `frame`, `render` |
| 1635 | test hook | `window.__sotouhy` |

## 3. Core systems

### 3.1 Player physics (`step`)
- `P = {x,y,w:20,h:34,vx,vy,ground,face,coyote,buffer,air,dashT,inv,hp,max,mana,manaMax,skill,ward,safe,...}`. Here `x,y` is the top-left of the hitbox in world pixels.
- Gravity is **1900 px/s²**, jump velocity is **−680**, and the terminal fall speed is 950.
- Coyote time of 0.1 s and a jump buffer of 0.13 s. Releasing jump early cuts upward speed (variable jump height).
- Horizontal: accelerate only while |vx| is under the max speed, then clamp. **Do not** add acceleration before the clamp, because that bug made the run speed grow forever.
- Collision is AABB against `L.solids`, resolved X first, then Y.
  - `L.oneway` platforms only collide when you are falling and were above them on the previous frame.
  - Platforms with a `mover` (pulley planks) carry the player through `P.on`.
- **Dodge roll:** `onDash()` sets `P.dashT=0.3`, which gives a speed burst and **invincibility while dashT>0**, then `rollCd`. With the "Tuk-tuk burst" perk it also works in the air once per jump.
- **Falling off.** If `P.y` goes below the street, you lose 20 life (scaled by night) and respawn at `P.safe`.
  - The safe point is updated only while you're grounded and at least 130 px from a building's right edge, so you never respawn right at a ledge.
- **Dishes** (satellite dishes) launch you upward at −1120, or higher with the "Dish tuning" perk. They trigger when `P.vy>=0` and your previous bottom was above the dish.

### 3.2 Seeded level generation (`genLevel`)
- **Rule: everything random inside a level must use `rng()` (via R, RI, pick), never `Math.random()`.**
  - The seed is `run.seed + di*7919 + loop*104729`, set at the start of `genLevel` and `genLayers`.
  - This keeps "Daily city" and "Replay seed" identical for everyone.
  - Purely visual effects (particles, shake) may use `Math.random`.
- A level is a row of **buildings** (`L.blds`), each `{x,top,w,...}`. Between them there are gaps, which the jump physics guarantees you can cross.
  - Gaps get wider with `D.diff` and `loop`.
  - A "special" gap of 190–232 px always comes with a dish placed at `b.x+b.w-62` to launch you over it.
  - Zamalek (`river:true`) adds very wide gaps crossed by **pulley planks**. These are moving one-way platforms with `mover:{x0,x1,...}`.
- **Features** on a roof (hazards, tanks, laundry lines, enemies) are placed only up to `b.x+b.w-135`, so that the take-off run before a jump stays clear.
- The final building holds the **door** (`L.door`). `L.doorZone` (200×260) and an end wall stop you from jumping past it. Touching the door zone calls `deliver()`.
- Giza (`storm:true`): `storm = {x,on}`. A sandstorm wall (the khamaseen) chases you from the left at `160+loop*14` px/s. If it catches you, you take 22 damage and it is pushed back 280 px. Enemies it reaches die.
- On the last district of a run, `L.bossPending` is set. Reaching the last roof calls `spawnBoss()`, which also sets `storm=null` so the storm can't kill the boss.

### 3.3 The level object `L`
Maze levels (0.1.0) also have `maze, exits, kiosks, chests, locks, key, hasKey, lamps, pits, spawn, bounds` (see §3.12).
`solids, oneway, hazards, dishes, coins, dogs, birds, blds, decor, lines, cables, teas, enemies, proj, crates, items, orbs, door, doorZone, len, D, diff, bossPending`

### 3.4 Combat
- `WEAPONS[id] = {name, ar, dmg:[per combo hit], combo, reach, h, wind, act, rec, kb, col, critLast?}`.
  - Each swing has **wind-up → active → recovery** phases, timed in seconds.
  - Pressing attack again during recovery queues the next combo hit.
- `atkBox()` returns the hitbox in front of the player. `updAttack` tests it against enemies once per swing.
- `damageEnemy(e,dmg,kb,crit,label)` handles every hit:
  - It applies the damage multiplier: perk `dmg` (+25% each) and workshop `grip` (+15% each).
  - **Counter:** hitting an enemy while it's in its `wind` (telegraph) state does ×1.6 damage and shows "COUNTER".
  - **Armor:** the boss, and a ghoul in `wind` or `slam`, ignore knockback unless the hit is a crit.
  - It adds hit-stop (a freeze of a few ms), screen shake, floating numbers and rumble.
- `killEnemy` drops **noor orbs** (smoke 2, lantern 3, ghoul 7, boss 25) and counts kills. With the "Ful medames" perk, every 10 kills restores 20 life.
- **Secondaries** (`SECONDS`):
  - The shibshib slipper is a boomerang projectile.
  - The firecracker is an arcing area blast.
  - Both use cooldowns, with `perks.cdMul` lowering them.
- **Crates** break into an item from `pool('w'|'s')`. Walking over an item swaps it with what you carry. The tray, keys and firecracker must be unlocked in the workshop before they appear.

### 3.5 Enemies (afareet), in `updEnemies` / `drawEnemy`
Every enemy is a plain object `{type,x,y,w,h,hp,max,vx,vy,face,state,t,cd,minX,maxX,...}` stored in `L.enemies`.

| type | Behaviour (states) | HP (×hpS) |
|---|---|---|
| `smoke` | patrol → chase → **wind 0.5 s** (shakes, glows) → lunge → rec | 30 |
| `lantern` (possessed fanous) | hovers around `homeY` and fires fireballs (`L.proj`, kind `fire`). A melee swing that touches a fireball swats it out of the air | 24 |
| `kite` (wild kite, 0.5.0) | roofs only. Hovers above and to one side of Nour → **wind 0.55 s** (shudders, red eyes) → dive (430 px/s at where Nour was, 14 damage, up to 0.65 s or until it hits a wall) → `rise` back to `homeY` (an open window to hit it) | 26 |
| `ghoul` (tank) | slow chase → **wind 0.85 s** → slam (shockwave). Armored while winding up or slamming | 90 |
| `boss` (the Great Afreet) | `updBoss`: idle → **wind** → one of dive (crash plus shockwave, then `stunned` 1.4 s, then `rise`), volley (5 fireballs, 7 in phase 2) or summon (2 smoke afareet). Phase 2 starts below 50% HP and is 35% faster. Armored, so it takes no knockback | scaled |

**Boss phase 3 (0.6.0):** below 25% HP, `e.phase=3` adds the `photos` attack. It spawns 9 `photo` projectiles over Nour, each with a negative `t` (a telegraph that draws a shadow at `gy`), which then fall and deal 12 damage.

**Elite traits (0.6.0):** `genMaze` gives every elite `e.trait`. `quick` speeds up its cooldown (×2 instead of ×1.45). `armor` sets `e.armor=3`, so `damageEnemy` blocks plain hits and a crit breaks it. `fiery` spawns 6 `fire` projectiles in `killEnemy`.

**Combos (0.6.0):** `comboHit()` runs on every melee hit. It counts `P.combo` within a 2.4 s window (`P.comboT`) and returns the damage multiplier. `hurt` resets it, and the HUD draws it under the coins.

`hpS` scales HP with district difficulty and loop. Enemies that fall off a roof die instantly, which counts as an "Off the roof" kill.

### 3.6 Run, perks and workshop
- **Stall (0.6.0):** `showKiosk` calls `renderStall()`. `SHOP` entries are `{id,g,name,an,d,dA,cost,step?,ok(),buy()}`, and `buy` may return a name to show. `stallPrice` adds `step` per reroll, +25% per loop, and the haggle discount (`stall.off`). Spending moves money from `run.coins` to `run.spent`, and the score counts both. `money(n)` formats amounts: جنيه and gineih, with 100 = بريزة كبيرة or a big bareeza. To add an item, add a `SHOP` entry with Masri text.
- `run` holds the per-run totals: coins, kills, noor (not yet banked), route, stage, seed and daily.
- **Route:** `run.route=[0, choice, 3]`.
  - Downtown, then the player picks Islamic Cairo (1) or Zamalek (2) on the kiosk screen (`showRoutes`), then Giza (3).
  - `run.stage` is the index into the route.
- **Kiosk** (between districts) heals 25 life, refills mana, and offers 3 random `PERKS` (4 with the workshop "Kiosk regular" upgrade). Each perk has `ok()` (can it be offered) and `apply()`.
- **Noor** is collected as orbs into `run.noor`. It is **banked** into `meta.noor` only when you deliver (`deliver()`). Dying loses the unbanked noor.
- **Workshop** (`META_DEF`) is the permanent upgrade shop. You buy upgrades with banked noor on the title screen, and they are saved in `localStorage['sotouhy.meta']` as `{noor, lv:{id:level}}`. Read a level with `ml(id)`.
- Score: `boss*1500 + coins*10 + delivered*500 + boops*25 + kills*30 + offroof*20 + timeBonus + loop*1000`.

### 3.7 Music (0.4.0 rewrite: the composed "radio")
- **The mix** (`makeGraph(ctx)`, applied with `useGraph`): every instrument plays into `MB`, the current bus. The buses are `drums`, `riq`, `bass`, `pad`, `lead`, `lead2` and `counter`, each with its own gain and stereo pan. They feed `trim` (the style's gain), then `musicBus` (volume × `SET.music`), a low shelf at 180 Hz (−7 dB), a 45 Hz high-pass, a presence lift at 2.8 kHz and the `room` low-pass (muffled indoors and underground). From there it goes through a glue compressor and a limiter. A generated reverb (2.2 s impulse) takes sends from the music and sfx buses. `sfxBus` goes straight into the compressor.
- **Themes** (`THEMES`): hand-written original melodies for `downtown`, `islamic`, `zamalek`, `giza` and `boss`. Each has an `A` and a `B` phrase, written as `[scale degree | null, length in 16ths]` (each phrase sums to 64 sixteenths, which is 4 bars), an 8-note `bass` line, and `mod` (the maqam and shift for the B section). `THEME_OF` maps a district index to its theme.
- **Presets** (`PRESETS`): a style is `{gain, bpm, leads[3], rh[2], kit, pad, hey?, hiss?}`. The styles are `takht`, `shaabi`, `mahraganat`, `cassette`, `mawwal`, `pop90`, `tarab` and `boss`. `RHY` holds the 16-step rhythm strings: `D` doum, `T` tek, `k` ka, `K` kick, `C` clap, `H` hat, `S` snare.
- **Arrangement** (`section(bar)`): a 32-bar cycle. Bars 0–3 are the intro, 4–11 are A (the counter-melody and bass come in at bar 8), 12–19 are B (modulated, with lead 2 and the second rhythm), 20–23 are a darbuka break, and 24–31 are the finale, with the lead doubled an octave up. The three leads rotate every cycle, so the same instrument never carries the tune twice in a row. Every 4th bar ends with a drum fill, and styles with `hey` shout on every 8th.
- **Reactive layers** (`scoreStep`): `Music.intensity` below 0.25 is calm (no drums or bass) and below 0.12 is quiet. `Music.combat` is set in `step()` from nearby enemies (boss 4, elite 2, others 1). It brings in full drums, and above 0.6 the mizmar doubles the lead. `Music.room` (from `updMaze`) sets the room filter.
- **Levels:** `LV` sets each lead instrument's level. They are balanced so each lead alone measures about −30 dB RMS, and each style's `gain` brings every style to about −21 dB. `tests/music.js` checks every style for NaN, clipping, loudness and a low-band share under 32%.
- **Station choice:** `auto` uses `AUTO_STYLE` by district (sha'bi, takht, tarab, mahraganat). Any other station forces its style. `STATIONS`, `STATION_EN`/`STATION_AR` and `DJ` work as before, and the boss always uses the `boss` preset.
- **Tools:** `renderTrack(style, theme, secs, opts)` renders offline to an AudioBuffer, and `auditionLead(name, secs)` renders one instrument alone. Both are on the test hook.
- **0.5.0:** `setSong(d, boss, key)` takes a `key` of `'title'` or `'kiosk'`, which plays `THEMES.title` or `THEMES.kiosk` in its own preset whatever the station. The title theme plays at boot and on the way back to the title screen, and the kiosk tune plays in `showKiosk`. A preset's `minI` sets a floor for intensity (title 0.5, kiosk 0.3), so those tunes keep light drums. The new station `sufi` (Hadra Nights / ليالي الحضرة) uses the `ayyub` rhythm with ney, voice and qanun leads.
- To add a style: add a `PRESETS` entry (and a `RHY` pattern if it needs one), then add it to `STATIONS`, `STATION_EN`, `STATION_AR` and `DJ`. To add a theme: write `A`, `B`, `bass` and `mod`, keeping each phrase at 64 sixteenths.
- All melodies are original. **Keep it that way:** never transcribe existing songs.
- The station is saved in `sotouhy.station`. Change it with N, gamepad L3 or the `#radioBtn`. Mute with M or View/Create.

### 3.8 Input
- **Keyboard:** the `K[code]` map plus edge-triggered handlers on keydown.
- **Touch:** on-screen buttons through `bindTouch`.
- **Gamepad** (`pollPad`, once per frame):
  - It uses `navigator.getGamepads()` and the first connected pad.
  - **Standard mapping:** buttons 0/1/2/3 are bottom/right/left/top. That's A/B/X/Y on Xbox and ✕/○/□/△ on PlayStation.
  - Other buttons: 4 = LB/L1, 5 = RB/R1, 7 = RT/R2, 8 = View/Create, 9 = Start/Options, 10 = L3, and 12–15 are the d-pad.
  - Left stick deadzone is 0.3.
  - If a Sony pad reports a non-standard mapping, a fallback reads the raw layout and the d-pad hat axis.
  - `isSony(id)` decides the button **labels** (`PADLBL`) shown in hints. Xbox ids (xbox, xinput, 045e) are excluded first, so "Xbox Wireless Controller" is never labelled PlayStation.
  - Menus: when an overlay is open, the d-pad or stick moves focus between buttons (`menuMove`), and A/✕ or Start clicks.
  - Rumble uses `vibrationActuator.playEffect('dual-rumble')` where it's supported.
  - Browsers only start audio after a user gesture, so the `#padSound` hint asks for one click or key press if a pad is used first.

### 3.9 Cinematic layer
- **Intro cards:** letterbox bars, the district name in English and Arabic, a subtitle and a warning (`cine.text`).
- **Camera:** `cam.z` zoom (1.22 → 1 on intro, 1.16 on deliver, 1.3 while dying), smooth follow and shake.
- **Lighting:** `drawLights(D)` fills a darkness layer (alpha `D.dark`), then cuts light holes with `destination-out` around windows, lanterns, the player and fire.
- **Grain, vignette, iris transition and speed lines** while rolling. The boss card is drawn by `drawBossCard`.

### 3.10 Story (v8)
- Full story: `docs/STORY.md`. In code, the `/* ============ story ============ */` section holds:
  - `WHO`: speakers.
  - `STORY`: `prologue`, `ending`, `truend`, `epilogue`, kiosk and dispatcher lines, and `death` lines. Each card is `[speaker, English, Arabic]`, and `''` means narration.
  - `PAGES`: the 12 notebook pages, each with `n/nA` name, `t/tA` text and `h/hA` unlock hint.
  - `SHOUTS`: Masri exclamations that pop up on kills.
- **Cutscenes:**
  - `playStory(cards, done)` shows the `#story` overlay (Next / Skip, works with a pad) and calls `done` at the end.
  - The prologue plays on the very first shift (`meta.intro`).
  - The ending plays after the final delivery. The first win gets the full ending; later wins get one epilogue card.
  - The true ending is added once the `name` page is unlocked.
  - 0.4.0: `STORY.dist[di]` plays the first time you reach Islamic Cairo, Zamalek or Giza (`meta.seenD`, in `advance`). `STORY.boss` plays the first time the boss spawns (`meta.bossSeen`), with `state='cut'` so the game waits.
- **Sketched art (0.4.0):** each card may have a 4th field, a scene id from `SCENES`. Without one, the speaker picks a scene (`SC_OF`). `sketch(id)` records strokes (`skL`, `skP`, `skE`, `skB`, `skH`) and watercolour washes (`skW`, `skWB`, `skWE`) in a 360×150 space. `skDraw` draws them on `#stArt` over a paper texture, stroke by stroke over about 1.1 s, with a small line "boil". Light graphics draws the scene at once with no animation. To add a scene, add a function to `SCENES` and name it in a card.
- **Unlocks:** `unlockPage(id)` saves the page in `meta.story`.
  - Hooks live in `deliver`, `die`, the dog boop, `killEnemy` (boss), `startDistrict` (storm) and the loop button.
  - Lifetime counters are `meta.deaths`, `meta.boops`, `meta.noorAll` and `meta.wins`.
- **Where the text appears:**
  - The kiosk shows two radio lines in `#kRadio` (`sayLine`).
  - The results screen shows Am Sayed or Mona in `#oRadio`, plus any new pages.
  - `#notebook` shows the pages, opened with the title screen's "Teta's notebook" button.

### 3.11 Wall jump tuning
- `WALL={same,total,grace,slide,climbVx,crossVx}`.
- Touching a wall while falling and pushing into it starts a slide (`P.sliding`), and Nour stays on the wall with no input.
- **Jumping off the wall:**
  - Holding toward the wall (or nothing) gives a *climb*: a full-height jump with a small kick, so you come back to the same wall higher.
  - Holding away gives a *cross*: a strong kick to the opposite wall.
- **Limits:**
  - `same` jumps per wall, reset when you touch a different wall (`P.wallS`).
  - `total` jumps per airtime, reset on landing.

### 3.11b Moves added in 0.3.0
- **Ledge mantle:** in `step`, after the horizontal collision. If Nour hits a wall in the air while pushing into it (`want===hitW`, `vy>-300`, not attacking or slamming), the code looks for a `#` tile whose top is between `P.y-12` and `P.y+22` with two open tiles above it, on both the wall column and Nour's own column, and no prop in the way. Then it snaps Nour onto it.
- **Fast-fall:** holding down while falling adds 1100/s² and raises the cap to 1250. It doesn't apply while sliding, gliding or slamming.
- **Perfect dodge:** in `hurt()`, the first hit that lands during a roll (`P.dashT>0`, `!P.dodged`) gives +12 mana, `slowmo=0.3` and a floater. Rebar doesn't count. `P.dodged` resets when a roll starts.

### 3.12 The maze (0.1.0): `ROOMS`, `genMaze`, `updMaze`
Since 0.1.0 `startDistrict` builds levels with `genMaze(di,loop)`. The old `genLevel` still runs the title-screen backdrop.
- **Grid:** `TS=30` px tiles, rooms of `TCOL×TROW = 32×18` tiles (`CW=960`, `CH=540`). Size comes from `MAZE[di]` plus one column per loop (max 8). Row 0 is rooftops (`kind:'roof'`), the middle rows are interiors (`'in'`), the last row is underground (`'under'`).
- **Maze:** a seeded randomized DFS spanning tree (horizontal moves preferred), plus 1–3 extra links for loops. `m.adj[i]` lists each cell's neighbours; `m.dist` is the BFS distance from the start.
- **Exits:** Downtown gets two (`to:1` and `to:2`) in far cells; Islamic Cairo and Zamalek get one (`to:3`). In Giza the exit cell is a roof in the last two columns, built from the `arena` template, and the boss spawns when you enter it. `L.door=L.exits[0]` for older code. `deliver(ex)` sets `run.route[1]=ex.to` on stage 0.
- **Leaves:** dead-end cells get chests. One leaf becomes the **vault** (a side shutter or a hatch over its shaft, in `L.locks`), and the key (`L.key`) goes in another leaf. Extra chests appear at about 18%.
- **Kiosks:** cell 0, then farthest-point sampling (1 + N/8 more, at least 3 rooms apart). `k.on` is set when found. `tryTravel()` opens the map in travel mode; `mapGo()` teleports.
- **Stitching (openings):** left/right doorways are rows 12–15 (0–15 on roofs). Up/down use a shaft in cols 13–18: the cell below gets a ladder of `=` platforms at rows 13, 10, 7, 4, 1; the cell above gets `=` hatches on row 16. Closed sides are filled with `#`. Roof cells get invisible blockers above them and a world ceiling.
- **0.5.0 rooms:** `r_kites` (all districts), `r_wedding` (Downtown, Giza), `r_domes` (Islamic Cairo), `r_houseboat` (Zamalek), `i_tentmakers` (Islamic Cairo), `i_library` (Zamalek), `i_bakery` (Downtown, Giza) and `u_aqueduct` (Islamic Cairo, Giza), with new `roomArt` pieces: `kites`, `lights`, `domes`, `houseboat`, `khayamiya`, `books`, `oven` and `arches`. There are 33 templates in all.
- **Template legend:** `#` wall · `.` air · `=` platform (hold ↓ to drop) · `~` springy clothesline · `^` rebar · `p` pit · `P` pulley-plank track · `w` cracked wall · `E` walker afreet · `F` flyer · `c` coin · `t` shai · `d` dog · `b` dish · `T` tank · `h` pigeon hut · `$` chest spot · `K` kiosk spot · `x` crate · `l` lamp. Tags: `river` (pulley planks), `noShaft`. Optional fields: `dist:[...]` limits a room to those district indexes, and `art:'cinema'` (or `billboard`, `minaret`, `scaffold`, `mashrabiya`, `villa`, `metro`, `hammam`) draws a background piece in `roomArt`, mirrored with the room.
- **Jump-fairness rules** (checked by `tests/maze.js`): jump height is about 121 px (4 tiles). A 3-tile step up needs a run-up from the next column, so never put a pit right next to a 3-high wall. Rows 12–15 at the edges and the centre floor (cols 12–19, rows 16–17) must stay free for stitching. Every coin, chest, kiosk and exit must be reachable from the left doorway.
- **Placement:** `fits(cx,floorY,w)` checks the whole footprint (3 tiles high) for open air, solid ground under the centre, and no rebar, dish, crate, tank or hut nearby, and no other placed thing. `spot()` tries solid floors first, then platforms. `markOr()` uses the template's `$`/`K` mark if it fits, otherwise searches. Order: kiosks, exits, chests, vault, key.
- **Elites:** after treasure, the vault and some dead ends (30% + 12% per difficulty step) promote one enemy in the room to `elite` (or spawn a smoke afreet). Elites have 2.4× life and a 1.45× attack cooldown rate, and drop shai, coins and triple orbs (`killEnemy`). Counted in `run.elites`.
- **Runtime:** `updMaze` marks rooms seen (`m.seen`, `run.rooms`), picks up the key, opens locks and chests, finds kiosks and runs Giza wind gusts. `hitCrack` breaks cracked walls (2 hp) and counts `run.secrets`. Walkers find the floor with `groundTop`. `tileAt(x,y)` and `cellOf(x,y)` read the grid.
- **Map and waypoints (0.3.0):** `mKnown(i)` is true for rooms you've seen or that touch a seen room through an opening. `MAP.cur` is the map cursor and `MAP.wp` the waypoint (−1 = none, reset each district). `wpPath()` is a BFS over known rooms; `wpAim()` returns the next opening (side doorway, shaft top, hatch), or the room itself if no known route exists. `drawWpArrow()` draws the guide arrow in the HUD and `drawWpPath()` draws the dotted route. `ROOM_NAMES[tpl]` holds `[English, Masri]`. Add a name there whenever you add a room.
- **Drawing:** `buildCell` renders each room once onto a low-res canvas (rebuilt after sprites load); `drawMaze` blits them. `drawMinimap` and `drawMapScreen` use `mapCanvas`/`mapIcons`. Lighting is darker inside (+0.26) and underground (+0.46), with holes for lamps, kiosks, chests and the key.

**Add a room**
1. Add an entry to `ROOMS` with a unique `id`, a `kind` and 18 strings of 32 characters.
2. Follow the stitching and fairness rules above.
3. Run `npm run test:maze`, then `npm run test:levels`.

## 4. Render order (`render`)
1. Sky, far layer (parallax 0.12), haze, mid layer (0.32), **light rays**, **back fog**.
2. Camera zoom begins: street, buildings (3D boxes), back decor, lines, shuttles, dishes, hazards, door (with its light beam), coins, teas, dogs, crates, items, enemies (lit, with contact shadows), projectiles and skill rings, birds, player (lit), particles, storm.
3. Camera zoom ends: **front fog**, lights (darkness with holes), **additive glow**, **blurred foreground layer** (parallax 1.45), motes, storm tint, vignette, grain, HUD (life and mana bars), fade, cine cards, iris, screen message, pause screen.

## 4a. v6 pixel-art pipeline
- **Low-res world:**
  - `PX=2`. The canvas `lowC` (480×270) with context `lowx` receives the whole world pass.
  - `render()` swaps `ctx` to `lowx` with `setTransform(1/PX)`, so all drawing code still uses 960×540 coordinates.
  - At the end, `render()` draws `lowC` onto the main canvas with `imageSmoothingEnabled=false`. Then the HUD, cine cards and `flushText()` draw at full resolution.
- **Snapping:**
  - `SN(v)` rounds to the pixel grid.
  - The camera is snapped for the frame (and restored after), along with shake, layers, fog and `lit()` bounds.
- **Layers at low resolution:**
  - `genLayers` builds far, mid, fore and fog at half size, using `scale(1/PX)`. `lightC` is half size too.
  - The sky is a per-district canvas with a 4×4 Bayer-dithered gradient.
- **Sprites:**
  - `SPR_DEF` holds each sheet's frame size. `SPR[k]` is the loaded image; `SPRW[k]` is a white silhouette used for hit flashes.
  - `drawSprite(k,f,cx,by,flip,white)` draws frame `f` with its bottom-centre at (`cx`,`by`). One sprite pixel equals `PX` world pixels.
  - **Courier** (`drawCourier`) frames: 0–1 idle, 2–7 run, 8 jump, 9 fall, 10–13 roll, 14–15 attack.
  - **Enemies** (`drawEnemyBody`): see SPRITES.md. Boss phase 2 adds 7 to the frame.
  - **Icons** (`ICON` map) are used by the HUD slots, items, coins and shai.
  - **Props:** crate, tank and windows.
  - Every sprite path falls back to the old vector drawing when its PNG isn't loaded.
- **Text:** `wtext(text, worldX, worldY, font, colour)` queues a world label. `flushText(dt)` draws the queued labels and the damage floaters after the upscale, with an outline.
- **Fonts (0.3.0):** `FM()` returns Comic Neue (English) or Baloo Bhaijaan 2 (Arabic) for text; `FD()` returns Bangers or Lalezar for titles, always at weight 400. The CSS variables `--body`, `--mono` and `--display` use the same fonts, with Comic Sans MS, Tahoma and Pixelify Sans as offline fallbacks.
- **Graphics mode:** `GFX` is `'full'` or `'light'`, stored in `sotouhy.gfx`. Light skips `lit()`, rays, fog and glow.

## 4b. v5 systems

### Life and mana
- `P.hp`/`P.max` start at 100 (+25 per `soles` level).
- `hurt(fromX, cause, dmg)` scales damage by `1+0.15*loop`. It sets `hpFlash` (the white flash) and `hpHold` (how long the pale trail waits before it drains toward `hp`). An active `P.ward` blocks the hit instead.
- `heal(n,x,y,label)` is used by shai, Ful medames and the kiosk.
- Mana:
  - Starts at `P.manaMax` (100, +20 per `well` level).
  - Regenerates 2.5/s, or ×2 with the Karkade perk.
  - Gains +2 per noor orb and +6 per kill.
- Skills (`SKILLS`) spend `cost` and set the cooldown `skillCd`:
  - `nova` damages everything within 160 px and destroys fireballs.
  - `bolts` spawns 3 homing `L.proj` items of kind `bolt`.
  - `ward` sets `P.ward=4` (seconds; each blocked hit removes 1.3).
- Crates can drop a skill item (`kind:'k'`). Walk over it to swap.

### 2.5D rendering
- **Extrusion:**
  - `bk(x,y)` moves a point 7.5% of the way toward a vanishing point at (W/2, H·0.2).
  - `box3d(x,y,w,h,col)` draws the side face that faces the vanishing point, then the top face.
  - Buildings, huts and the final room use it. The gameplay surface is still the front edge (`b.top`), so collisions are unchanged.
- **`lit(fn, sx, sy, w, h, innerW, strength)`:**
  - Temporarily points `ctx` at an offscreen canvas at 2× resolution and runs `fn` there.
  - Adds a horizontal gradient: the side facing the light is warmer, the far side darker. It also darkens toward the feet.
  - Adds a **rim light**: the silhouette is tinted with `D.rim`, then a copy shifted away from the light is subtracted, which leaves a thin edge on the light side.
  - The light side flips depending on whether the sprite is left or right of the district's orb on screen.
- `contactShadow(cx, feetY, w)` finds the ground below with `groundBelow` and draws a flattened soft ellipse that shrinks and fades with height.
- `drawRays` draws 7 swaying wedges from the orb with `screen` blending.
- `drawFog` scrolls the district-tinted fog sheet at two depths.
- `drawGlow` adds `lighter` halos to lanterns, fire, bolts, orbs, items, the door, skill rings and the boss.
- **Performance:** about one offscreen composite per visible character. It runs as fast as v4 in headless tests. If phones struggle, the first things to switch off are `lit()` (call `fn()` directly) and the fog.

### Localisation (English / Egyptian Arabic)
- `lang` (`'en'` or `'ar'`) is saved in `sotouhy.lang`.
- In code, use `tr('English','عربي')` for inline strings, and `nm(o)` / `dsc(o)` for table entries with `an` / `dA` fields.
- **HTML:**
  - Any element with `data-ar` gets its `innerHTML` swapped by `applyLang()`. The original English is cached in `data-en`.
  - `applyLang()` also sets `<html lang dir>` and refreshes the dynamic texts (radio, mute, pad status, best line, shop).
- **Canvas:**
  - The canvas is `dir="ltr"`, so HUD numbers stay put. Arabic strings are still shaped right to left by the browser.
  - Fonts go through `FM()` and `FD()` (see above).
- **CSS:** `:root[lang=ar]` switches the fonts and removes letter-spacing, because spacing breaks Arabic letter joining.
- **Adding text:** never hard-code an English string the player will see. Always add the Masri version too.

## 5. Test hook
`window.__sotouhy` exposes:
`state, P, L, run, perks(), K (keyboard map), spawnBoss(), start(district, loop, seed), step(seconds)`, and for the maze `MAP, openMap(), closeMap(), mapGo(), mapMove(), tryTravel(), wallSpot(), tileAt(), cellOf(), ROOMS, TS, CW, CH`.
- `tests/_load.js` marks the prologue as seen (`meta.intro=1`) so tests start straight in. Pass `{fresh:true}` to get a first-time profile, as `tests/story.js` does.
- `start` skips the menus and intro and puts you straight into `play`. It also sets `run.stage` and `run.route` to match the district.
- `step(s)` advances the simulation by `s` seconds at 1/120 s, without rendering.
- The Playwright scripts in `tests/` use only this hook. **Keep it working** when you refactor.

## 6. Coding conventions
- Plain ES2020 in one `<script>`. No modules, no build step, no frameworks. The game must still run when you double-click the file.
- Short names are used on purpose (`P`, `L`, `D`, `R`, `RI`). Follow the existing style when you add code.
- Keep the section markers `/* ============ name ============ */` so the file stays navigable.
- Store data in tables (`WEAPONS`, `PERKS`, `META_DEF`, `DISTRICTS`), not in if-chains, whenever you can.
- Wrap every `localStorage` access in try/catch (use `store.get/set`), because private windows can throw.
- The artifact version (`src/`) must not contain `<!doctype>`, `<html>` or `<head>`, because claude.ai adds them. `game/index.html` is the same code inside a standard wrapper.
- Originality: no names, art, music or levels from existing games. Inspiration from genres is fine (roguelike runs, combos, a dodge with invincibility, permanent upgrades).

## 7. Recipes

**Add a weapon**
1. Add an entry to `WEAPONS`, e.g. `shovel:{name:'Shovel',ar:'جاروف',dmg:[22,26],combo:2,reach:60,h:40,wind:0.12,act:0.1,rec:0.25,kb:350,col:'#9aa'}`.
2. Add it to `pool('w')`. Gate it behind a `META_DEF` unlock if you like.
3. Draw its icon in `drawWeaponIcon` and its swing look in `drawSwing` (switch on `P.weapon`).

**Add an enemy**
1. Spawn it in `genLevel` next to the smoke, lantern and ghoul spawns (around line 537), with a `type` and the standard fields.
2. Add its behaviour branch in `updEnemies` (around line 844).
3. Give it a **telegraph state called `wind`** so that counters work automatically.
4. Add a drawing branch in `drawEnemy`, and set its orb drop count in `killEnemy`/`damageEnemy`.

**Add a perk:** push an entry to `PERKS` with `id, g (glyph), name, d, tag, ok(), apply()`. Then read `perks.<id>` where it has an effect, and initialise it in `newRun`.

**Add a workshop upgrade:** push to `META_DEF` with `{id,g,name,d,max,cost:[...]}`, then read it with `ml(id)`.

**Add a district**
1. Append it to `DISTRICTS` (copy one and change the colours, maqam, bpm, style and signs).
2. Extend the route logic in `newRun`/`ROUTES`/`advance`.
3. Add any skyline landmarks in `genLayers`.
4. Add it to the loops in `tests/bot_levels.js`.

**Change the music:** edit the scheduler for that style (`schedShaabi`, `schedMahra`, or the takht part of `schedule`). Scales live in `MAQAM`, given in semitones above `ROOT`, with .5 for quarter tones.

## 8. Testing
```bash
npm install && npx playwright install chromium
npm test              # all
npm run test:maze     # room template checker + maze features (keys, vaults, cracks, kiosk travel, map)
npm run test:mech     # mantle, fast-fall, perfect dodge, waypoints, room names
npm run test:levels   # 30 seeded mazes: districts 0-3 × loops 0-1 × 3 seeds + Downtown's 2nd exit, all must "deliver"
npm run test:combat   # fights + radio cycling + boss kill, no JS errors
npm run test:gamepad  # simulated Xbox and DualSense: labels, movement, jumping
npm run test:skills   # life bar, mana spend, nova / bolts / ward
npm run test:arabic   # language toggle, RTL, translated kiosk
# smoke_combat also flips the Graphics toggle both ways
```
- The level bot walks the maze room by room (BFS over `m.adj`), climbs shaft ladders and drops through hatches. It only runs and jumps; it never fights. It plays with 9999 life, so it tests that levels can be **finished**, not that they are easy.
- A `NOT FINISHED` line prints its seed. Replay that level in the console with `__sotouhy.start(d, loop, seed)`.
- Giza (district 3) is in the bot run (boss set to dead) and `smoke_combat.js` tests the boss fight.

Last results (0.3.0): mech OK, maze checks and placement sweep OK, levels 30/30 delivered, boss beaten, gamepads OK, 3 skills OK, Arabic OK, no errors.
