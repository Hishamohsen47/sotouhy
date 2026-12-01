# Sotouhy (سطوحي): game design document (0.1.0)

*"Sotouhy" is Egyptian slang for "someone of the rooftops" (from سطح, roof).*

## 0. Story
See `docs/STORY.md`. Abu Saree carries Teta Zeinab's radio to Al-Mansi, the Forgotten One. The night repeats each time Abu Saree falls. There are 12 notebook pages and a true ending.

## 1. Pitch
A night courier sprints across the rooftops of today's Cairo with one package and one deadline. The roofs are full of satellite dishes, water tanks, laundry lines and pigeon towers. Tonight they are also haunted by afareet. It's a cinematic, fast 2D roguelike run, scored by generated sha'bi, mahraganat and takht music.

## 2. Player fantasy
- You are **Abu Saree** (أبو سريع, "the quick one", a courier's street nickname; called Nour in the frozen web 0.6): quick, resourceful, armed with whatever a Cairo roof offers.
- You **move like a parkour runner** and **fight like a tahtib player** (the traditional Egyptian stick martial art).
- **Noor** (the light orbs left behind by afareet you defeat) is literally what you collect. Your name and your currency echo each other.

## 3. Core loop
```
Run a district  ─▶ fight / dodge / collect ─▶ reach the door: DELIVER (bank noor)
     ▲                                               │
     │                         Kiosk: +25 life, full mana, pick 1 of 3 perks, (after Downtown) pick a route
     │                                               │
     └──────────── next district ◀───────────────────┘
After Giza + boss: score screen ▶ "Another night" (harder loop) or Workshop (spend noor on permanent upgrades)
```

## 4. Districts

| # | District | Time | Music (Auto radio) | Twist |
|---|---|---|---|---|
| 0 | Downtown · وسط البلد | 6:40 PM | Radio Zahma (taxi-cassette sha'bi), bayati | Tutorial pace, sunset |
| 1 | Islamic Cairo · القاهرة الإسلامية | 7:55 PM | Mawwal FM, hijaz | Tighter roofs, more afareet, lanterns, minarets |
| 2 | Zamalek · الزمالك | 8:40 PM | Sahrat Tarab, saba | By the Nile: darker, with pulley planks over wide gaps |
| 3 | Giza · الجيزة | 9:20 PM | Mahraganat, nahawand | A khamaseen sandstorm chases you, then the Great Afreet boss |

Route: Downtown → **choose** Islamic Cairo or Zamalek → Giza. Since 0.1.0 the choice is made by which of Downtown's two exit doors you reach.

## 4b. The maze (0.1.0)
Each district is a grid of rooms that you explore, inspired by the structure of exploration roguelikes (hand-made rooms, stitched by seed) but with an original Cairo setting.
- **Vertical slice of the city:** the top row is open rooftops (dishes, tanks, laundry lines, pigeon huts, the Nile pulley planks), the middle rows are inside the buildings (flats, stairwells, workshops, a kiosk room), and the bottom row is the underground (old cisterns, pipes, a basement market, a vault).
- **Why rooms:** a hand-made room guarantees a fair, readable fight space; the seeded stitching keeps every night different.
- **Goals in a district:** reach an exit. Optional: open chests, find Teta's key and open the vault, break cracked walls, find every kiosk.
- **Pacing tools:** kiosks are teleports, so backtracking for the vault is cheap once you've found them. Dead ends always pay out.
- **Giza:** the khamaseen becomes gusts on the open roofs; the boss arena is the last roof.
- **District rooms (0.2.0):** some rooms appear only in their district (Downtown's cinema and billboard, Islamic Cairo's minaret and hammam, Zamalek's villa and Nile bridge, Giza's scaffold), so each district feels different even though the maze is random.
- **Elites (0.2.0):** a gold-outlined معلّم guards the vault and some dead ends. Treasure should cost a fight.

## 5. Moves
- Run, a variable jump, coyote time and a jump buffer.
- Satellite dishes launch you high.
- Bounce off stray dogs.
- **Dodge roll** (invincible, short cooldown).
- Perk moves: double jump, air roll, galabeya glide.

## 5b. Life, mana and Noor skills
- **Life bar** (100 base, +25 per Thicker soles level or Koshary break).
  - Every attack has its own damage, and damage grows 15% each night.
  - A pale trail shows what you just lost.
- **Mana** (100 base) refills slowly, plus 2 per noor orb and 6 per kill.
- **Skills** (one equipped; swap by walking over a skill dropped from a crate):

| Skill | Cost | Effect |
|---|---|---|
| Noor burst · تفجيرة نور | 35 | A ring of light hits every afreet within 160 px and burns away fireballs |
| Swallow sparks · شرار السنونو | 30 | 3 homing sparks |
| Blue eye ward · عين زرقا | 40 | A 4-second shield; each blocked hit uses 1.3 s of it |

## 6. Weapons and items
| Item | Type | Feel |
|---|---|---|
| Tahtib stick (عصاية) | melee, 3-hit combo | balanced; the starting weapon |
| Copper tray (صينية) | melee, 2-hit | slow, heavy, big knockback |
| Ring of keys (مفاتيح) | melee, 4-hit | very fast jabs, the last hit crits |
| Shibshib (شبشب) | throwable | boomerang slipper |
| Firecracker (صواريخ) | throwable | arcing explosion, crowd control |

Crates on the roofs drop weapons and throwables. Walking over a dropped item swaps it with the one you carry.

## 7. Afareet
- **Smoke afreet:** patrols, then shakes and glows before lunging. Hit it while it's telegraphing for a counter.
- **Possessed fanous:** a floating lantern that shoots fireballs. You can swat fireballs with a swing.
- **Tank ghoul:** slow, tough, a ground slam. Armored while winding up, so roll away or interrupt it with a crit.
- **Shisha afreet (v9):** a floating hookah that keeps its distance. Its coal flares red, then it blows 3 slow smoke rings that hang in the air. Swat them, burst them, or go around.
- **The Great Afreet (boss):** waits on the last Giza roof. It dives with a shockwave, fires volleys and summons smoke. Below half HP it enrages (غضبان!) and gets faster.

## 8. Progression
- **During a run:** 13 kiosk perks (Rooftop sneakers, Tuk-tuk burst, Tahtib master, Quick hands, Ful medames, Koshary break, Galabeya glide, Exact change, Dish tuning, Blue eye charm, Karkade, Sugarcane juice, Tip jar, Iron heel, Rooftop cat, and since 0.5.0 Second glass, Locksmith and Hot sauce).
- **Permanent:** 8 Workshop upgrades (Thicker soles, Tahtib training, Spare shibshib, unlocks for the tray, keys and firecracker, Deep breath, Kiosk regular).
- **Risk:** noor is only safe once delivered. Dying loses what you carry.
- **Replay:** loops get harder each night, "Daily city" gives the same seed for everyone, and "Replay seed" lets you retry a run.

## 9. Audio direction
- Everything is generated live; no samples, no copied songs.
- **Takht:** maqsum rhythm, oud and ney.
- **Sha'bi:** wedding-street energy with accordion, tabla and org.
- **Mahraganat:** the modern Cairo street sound, with an 808, claps and an auto-tune lead.
- The music gets more intense in fights and in the storm.
- The radio lets players pick their favourite style.
- **Teta's radio (v8):** four fictional "ghost stations" that went off the air years ago. Only Teta's radio still picks them up:
  - **Radio Zahma · إذاعة الزحمة:** 70s–80s taxi-cassette sha'bi (org lead, baladi, tape hiss).
  - **Mawwal FM · موّال إف إم:** a free mawwal voice that opens into a tabla groove.
  - **Nostalgia 90 · نوستالجيا ٩٠:** 80s–90s jeel pop (malfuf drum machine, synth lead, pads).
  - **Sahrat Tarab · سهرة طرب:** a slow late-night string section with qanun.
  - Each station has a Masri DJ line.
  - The stations are *inspired by eras and moods only*. They name no real artists, play no real songs and copy no melodies.

## 10. Visual direction
**Detailed pixel art (v6):**
- A 480×270 world scaled ×2.
- Sprites have selective outlines (each outline pixel is a darker shade of its neighbour) and 3-tone shading.
- Dithered skies and comic-book fonts (0.3.0): Bangers and Comic Neue in English, Lalezar and Baloo Bhaijaan 2 in Arabic.
- Lighting, fog and depth from v5 sit on top of the pixel grid.

**2.5D (v5):**
- Rooftops are boxes seen slightly from above. Their top and side faces shift with the camera, toward a vanishing point at the top centre of the screen.
- Characters get a rim light from the moon or sun and darker shading on the far side.
- Two fog depths, light rays, a blurred foreground of near rooftops and cables, contact shadows and additive glow.

**Language:**
- Full Egyptian Arabic. In Arabic mode, intro cards show the Arabic name big with English small underneath.
- Layered parallax skylines (minarets, domes, the Cairo Tower, the Pyramids).
- Warm windows against deep blue nights, and Arabic shop signs.
- Cinematic letterbox cards, a lighting layer that gets darker in each district, film grain and vignette.
- Hit-stop and shake for impact.

## 11. Roadmap
See `AI_CONTEXT.md` → Roadmap. The highlights are a wall-jump, new enemies (shisha afreet, pigeon swarm), a new biome (Old Cairo or Alexandria), more weapons, story radio calls, accessibility options and itch.io / Steam packaging.
