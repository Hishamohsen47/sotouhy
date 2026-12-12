# Changelog

## Quality rebuild and reliability (round 91)
- Corrected English and Egyptian Arabic instructions for the Helwan steam roofs, El-Shobak canal and irrigation pump, Boiler roof and Haystack lookout trials, and Local knowledge achievement. Steam and hay no longer promise removed launch boosts.
- Expanded automated regression coverage for the ticket recovery threshold, Express deadline and fast bonus, skipped Supplies cache, non-finite Continue data, and current landmark guidance.
- Made test-scene teardown explicit, instrumented headless random-play memory and checked that queued nodes are released between scenarios. The gameplay fuzz fixture runs without audio; separate rendered gameplay checks retain audio.
- Established a controlled Downtown performance baseline and checked the existing encounter and delivery previews in both languages. No new gameplay features, balance changes, save-format changes or graphics restrictions.

## Adaptive touch controls (round 90)
- Touch buttons and the left analog stick smoothly fade when Abu Saree overlaps them. Their positions, hit areas and input actions remain unchanged; opacity returns when he moves clear or opens the map.

## Downtown ticket booth (round 89)
- Fathy's landing has a shuttered ticket booth with discarded paper and a ticket roll, drawn as non-colliding scenery.
- A localized, optional approach clue foreshadows the first attack without interrupting navigation. It yields to the combat prompt and does not reappear after the introduction.

## Downtown combat readability (round 88)
- Floating combat text measures the localized text and stays within the horizontal screen bounds, so Fathy's full introduction fits.
- The nearby route arrow pauses during Fathy's warning and recovery, without clearing the map route or chosen waypoint.

## Downtown route clarity (round 87)
- The Supplies door explains that the courier must collect the cache before receiving its flask and finale assistance.
- Nearby ticket warnings and delivery prompts take priority over optional tips and notices; paused notices retain their reading time. Critical notices remain visible.

## Downtown encounter refinement (round 86)
- Fathy announces himself once; his ticket has a striped, time-progressive warning, a local paper snap and a visible recovery window. The smoke afreet leaves 0.85 seconds after a snap, even if Fathy is struck.
- Fathy and the smoke afreet prefer open rooftops with room to learn the controls first. Nearby ordinary enemies are spaced away from the teaching encounter without removing elite, roaming or signature encounters.

## Downtown rebuild prototype
- Fathy's last ticket marks a strip of rooftop before it snaps. Jump clear and close in during recovery. A nearby smoke afreet can join the encounter with staggered attacks.
- Downtown delivery doors preview the existing Express and Supplies benefits.

## Godot 0.8.48
- **Steady rooftops and a safer return (round 84):** Fixed Last Call's signal guardian phase transition, kept fall recovery inside the room where the player fell, removed all prop and dish launch pads, and cleared roof kites and overhead fixed lights.

## Godot 0.8.47
- **The third knock (round 83):** Choose Sinai's high ridge or the wadi path past Suleiman, with route guidance and a new harbour memory after delivery.
- **District enemy stories and tell animations (round 82):** Naima, Nabawiya and Suleiman add bilingual sketchbook stories. Their scales, fish tray and Wadi staff animate their attack beats, and their projectiles match their tools.
- **District journal (round 81):** Review all 14 districts as unvisited, in progress or complete, see saved objective counts and the Noor reward, and mark a known current objective on the map from Pause.
- **Am Sayed's kiosks (round 80):** Every rooftop kiosk uses Downtown's fabric sign, glass hatch, and closed shutter.
- **District progression (round 80):** District goals, discoveries and collectibles persist per campaign profile. The bilingual HUD shows the next goal, and completing a district banks 10 workshop Noor once. New scenery brings Cairo's arcades, Giza's lit pyramids, the Alexandria shore, 6 October's industrial yards and the GUC-inspired campus into the routes.
- **Districts from photographs (round 79):** New playable landmarks in Downtown, Helwan and El-Shobak, reworked lower and upper routes through Sinai and Aswan, and five illustrated pins in the route journal.
- **Folklore and steel (round 78):** Throwing weapons share the two main weapon slots. Refined the Kazlak, Saforya and Maqroota, replaced four roaming afareet with Egyptian folklore figures, and redrew district foreground surfaces.
- **Loadouts and roaming afareet (round 77):** Three save slots with completion percentages, two weapon slots, two skill slots, and four new roaming afareet with animated pencil portraits.
- **Crossroads (round 76):** District-specific plans add side rooms, stair patterns and rooftop shortcuts. Choose Alexandria, Sinai or Aswan after clearing Cairo. The rescue prologue visits three locations with two animated cutscenes. Newer guide portraits move, offensive skills and throws hit hostile wildlife, and rooftop decorations have physical supports.
- **Faster rooftops (round 75):** Limit dynamic rooftop rendering to the camera area and prepare the title behind the opening poster.
- **Faces after dark (round 74):** Fourteen street-inspired district enemies with new silhouettes, visible attack preparations and illustrated notebook entries. The game opens on the Sotouhy poster before revealing the main menu.
- **The first dispatch (round 73):** A playable rescue briefing with Teta Zeinab, Am Sayed, and Mona. Restored striped kiosks, moved Ramadan strings to the top, closed decorative maze gaps, and expanded the illustrated enemy guide.
- **Cleaner rooms (round 72):** Actual desktop render targets preserve the camera framing. Removed foreground silhouettes, raised lamps and simplified kiosks. New maze paths cross wide halls, low corridors and wall-jump shafts. Dogs signal attacks with a recorded bark and tea pickups use a recorded sip.
- **Far doors and foreground (round 71):** Deep maze routes replace the discovery quota for new runs. Five desktop screen sizes, new district enemy silhouettes, wildlife combat cues, stronger melee poses, and foreground landmarks.
- **Exploration and controls (round 70):** Map exits require 75% discovery in new regular mazes. Rooftop arenas stay active outside the rug. Two outfits, two ranged tools, clearer weapon effects, a native 1440p option, keyboard bindings and preserved menu scroll position.
- **Web startup (round 69):** GitHub Pages loads music on demand, shows a clearer loading screen, and checks the startup pack size before publishing.
- **Five finale fights (round 68):** Regional bosses, a new Last Call boss, tougher Al-Mansi, flask refills on delivery, individual district silhouettes and new afreet silhouettes.
- **Night Afareet (round 67):** Darker menus, explicit flask controls, wildlife loot, weapon trails and impacts, and a district afreet with a distinct attack in each of the 14 maps.
- **Courier shift (round 66):** The title menu has a bilingual patch notes tab. Downtown doors select express or supply contracts. Middle districts share the contract system, and completed contracts carry into the kiosk, finale, receipt, and route journal.
- **Downtown route rewards (round 65):** The first delivery door previews its reward. The rooftop exit pays 15 coins, and the lower exit refills one health flask up to the carrying limit.
- **Flasks and mana (round 64):** Three health flasks per run, one mana per gameplay second, more frequent coins from enemies, and occasional mana-bearing Noor orbs.
- **Campaign seeds and combat fixes (round 63):** New regular runs use planned branches across the normal districts, plus seeded variations in the authored finales. Kanzaya is a throwable, roof animals can take hits, the phantom vehicle reads as a tuk-tuk, and lower-floor cistern recovery stays downstairs.
- **Lantern maze prototype (round 62):** Regular Islamic Cairo runs now build a seeded rooftop route and an alley route around an early fork, a kiosk junction, a shortcut and a treasure cul-de-sac. The map reveals connections as you explore.
- **Startup audio and ability picker (round 61):** The title loads its backdrop silently before starting the menu theme. Between deliveries, the free abilities get their own screen and Am Sayed’s shop opens separately.
- **Whole-game polish (round 60):** Smoother pause transitions, safer Continue handling, consistent door names, hit feedback that follows camera zoom, more readable underground rooms, and an effects volume control that updates sounds already playing.
- **Control cleanup (round 59):** Map and interaction buttons no longer trigger a jump, attack, throw, roll or drop-through as the game resumes. Touch movement clears immediately on map, pause and title transitions, and the stick only redraws when it changes.
- **Home menu and touch controls (round 58):** A separate Play menu holds Continue, New Run, Daily and Practice. Touch players get a left analog stick, a dedicated Down button, and spaced action controls. Home and Settings offer a fullscreen toggle.
- **Developer workflow (round 57):** One-command checks with separate quick, campaign and random-play jobs, isolated playtest presets for Ardi, the Sinai oasis and old receipts, and an updated Godot-first handoff.
- **سطوحي and ارضي (round 56):** The protagonist is Sotouhy (سطوحي), and his underground opposite Ardi (ارضي) can emerge in optional later-night encounters. A coin icon replaces the money wording, and gameplay prompts and notices sit in the lower HUD.
- **Whole-campaign pass (round 55):** A calmer first delivery and later-night Downtown shortcuts, seeded landmark stops across Cairo and its gateways, clearer Giza dive warnings and tower relay guidance, and new high or low route choices in the regional finales.
- **Route journal (round 54):** Discovered doors show their destination on the district map and in the interaction prompt. The journal marks discoveries and completions on Egypt and Greater Cairo maps, keeps ending cards for replay, and lets a completed regional route guarantee its Cairo gateway on the next regular night.
- **Egyptian landscapes and receipt fix (round 53):** Ride Mediterranean swells and relight Alexandria's harbour lantern, cross Sinai's ridge or wadi and rest at the oasis, or sail the Nile and climb Aswan's temple terraces. Later-night receipts handle saves with old split times, and Teta's pigeon no longer submits a degenerate wing polygon.
- **Intercity routes (round 52):** Fifth Settlement and 6th of October City join the later-night Downtown fork. Signed departures from Cairo lead to Alexandria, South Sinai, and Aswan with their own skylines, moving platforms, deliveries, and endings. The campaign map now includes an Egypt overview and a Greater Cairo inset.
- **Last Call tower (round 51):** The second finale door leads to a vertical broadcast tower with moving platforms, three interactive relays, and a haunted dish on the antenna deck. Tune in to إذاعة العفاريت and finish the delivery to unlock the broadcast ending.
- **Door choices and feedback (round 50):** Delivery doors require Down. Later-night middle maps can branch toward the Giza ending or the اخر ندا broadcast epilogue. Helwan and El-Shobak have more compact layouts, music fades cleanly when muted, and melee trails follow the swing.
- **Cairo routes (round 49):** سطح الغية and السقالة join the district rotation with moving platforms. Later nights add the optional العنتيل trial. اخر ندا adds a broadcast epilogue, and إذاعة العفاريت has a new original tune.
- **Opening and late shift (round 48):** A replayable bilingual opening, credits for Hisham Mohsen, Claude, and ChatGPT, an original main-menu theme, and an optional post-clear Blackout Shift with a score bonus.
- **Game feel and weapon practice (round 47):** Faster grounded turns and stops, more deliberate aerial movement, eased weapon swings and recoil, a practice room with selectable loadouts, and a refreshed title menu with a new English interface font.
- **Rooftop mastery (round 46):** District trials offer an optional timed or no-damage goal. Mastery earns 20 extra noor and 350 points, with status in the trial HUD and a separate line on the run receipt.
- **Rooftop trial navigation and retries (round 45):** Trial rooms can be selected for a waypoint before you visit them. Returning to the rug after a forfeit gives you one retry per visit. The HUD tells you when the waves are cleared and an objective remains.
- **Moon Mirror Roof and combat art (round 44):** Jump through three moon marks while clearing two waves in a new Giza trial. Finishing earns a crafted weapon and Teta's notebook story about Aunt Hoda. Abu Saree leans into movement with a trailing scarf, several afareet have new motion effects, and critical hits and Noor weapon trails are more distinct.
- **District map refresh (round 43):** The full map and minimap have new panels, a steady current-room outline, and distinct marker shapes for delivery doors, chests, and unclaimed trial prizes. The full map includes an English and Masri key.
- **Combat visuals (round 42):** El-Ghaffir has a separate warning for each attack and a highlighted sweep lane. Swings have layered trails, Noor shots stop visually at the same wall as their damage, and Reduced Flashing keeps warning rings still.
- **City visual overhaul (round 41):** All seven districts gain distinct sunset or night accents, drifting parallax clouds, and deeper skyline façades. Giza's pyramids have shaded faces, Zamalek's bridge lights reflect in the Nile, and rooftop windows vary by district. District and delivery cards have a new layout, and delivery doors and lit trial landmarks are easier to spot.
- **Lantern roof (round 40):** Light a lantern at each end of an Islamic Cairo rooftop and clear two waves of afareet. The optional trial earns a crafted weapon and a page about Teta's neighborhood baker.
- **Controls and Continue (round 39):** The touch map has four-way cursor controls and shows only the buttons needed for the current map mode. Continue now says whether the run resumes at a district entrance or Am Sayed's kiosk.
- **Navigation and trial polish (round 38):** Both maps follow the same waypoint, unclaimed trial rewards stay marked, and trial enemies stop pursuing couriers who forfeit.
- **The Nile relay (round 37):** Tune Leila’s rooftop relay in Zamalek while fighting two waves of afareet. Completing the optional trial earns a crafted weapon and a notebook page. The trial HUD shows the current wave and objective progress.
- **First delivery (round 36):** New couriers see a gold route on the map and a guide arrow through Downtown, with an English or Masri objective. Manual waypoints take priority. Turning off Tips hides the guide.
- First-delivery tips prioritize basic survival and navigation. Advanced attacks are introduced after the first delivery, and tips wait until the current HUD message has finished.
- **A light for the late shift:** After restoring Salma's signal, visit Am Sayed after Downtown on a later night to hear Leila's new broadcast. The scene adds a notebook page, a story about Am Sayed's kiosk light, and a quieter reprise of Between Roofs on Auto radio.
- **District trials (round 35):** Maadi's poolside ambush, Helwan's boiler roof, and El-Shobak's haystack lookout each have two local enemy waves and a landmark challenge. Route signs and the map identify them. Completing one earns a district-specific craft mark, and an unclaimed prize survives Continue. Steam bursts now hit each afreet once per burst.
- **Combat clarity (round 34):** متعدد is a heavy machine gun with a wind-up, sustained Noor fire and a cooldown. آلي fires quick bursts while moving, and مقروطة has a wide blast strongest up close. Walls stop Noor fire. New symbols distinguish drops and pickup types, and attack warnings stay steady with Reduced Flashing.
- **Between Roofs (round 33):** Meet Salma in the middle district, tune two rooftop radio relays and return to restore her signal. There is a new sketchbook portrait, bilingual dialogue and a bonus notebook page, plus an original Bayati track on Teta's radio. The bilingual guide now has illustrated gear and progression catalogs. Open surface gaps lead directly to the lower room with no fall damage or stairs, while underground cisterns remain hazards.
- **Street landings and weapon art (round 32):** Surface gaps let Abu Saree fall to a lower roof or the street without damage. Press jump on the street to take the stairs back to the last safe rooftop. New gear has outlined pixel icons on Workshop cards, pickups and the HUD, with animated attack poses in hand.
- **Rooftop gear (round 31):** Teta's Workshop has ten new weapons and three throwables with individual sprites and English and Masri descriptions. Unlock them with Noor to find them in crates. The Workshop groups the new gear by slot, and explored rooms now show local rooftop landmarks on the map.
- **Map waypoints:** on the map, the arrows move a cursor over the rooms you know and jump sets a waypoint (throw clears it). A dashed route shows on the map, a guide arrow by Abu Saree points at the next doorway with the number of rooms left, and "Waypoint reached" shows when you get there. Ported from the web.
- **Teta's radio:** 8 more stations (Radio Zahma, Mawwal FM, Nostalgia 90, Sahrat Tarab, Sha'bi, Mahraganat, Takht, Hadra Nights), each with its own tune, rendered from the web synth. Switch with N or L3 while playing, or in Settings. The station is saved. "Auto" keeps each district's theme and its fight version.
- **Sound (Godot only):** the music is muffled indoors and more so underground, like the web, and the cellars and basements echo.
- **Game feel (Godot only):** hit sparks and a white pop on every hit (softer with Reduced flashing), and dust when Abu Saree lands.
- **Rim light:** the edge of Abu Saree and the afareet that faces the district's sun or moon takes its colour, like the web.
- **Remappable controls (Godot only):** Settings → Controls lets you change the keyboard key for every action, with a reset. The hints and HUD slots show your keys.
- The editor-only "new run" testing key moves from N to F2, because N is the radio now.
- **Your stats (Godot only):** a new page on the title screen with charts from your run log: totals, your score over the last 30 runs (finished nights in gold), how you fell and where you fell. The CSV export is there too.
- **Achievements (Godot only):** 16 achievements in English and Masri, with a pop-up when you earn one, listed on the stats page. Their ids are stable, so they can become Steam achievements later.
- **Am Sayed's stall:** two new items, a ful sandwich (fills your mana) and a blue eye bead (saves you once). There's also a new workshop upgrade, Am Sayed's friend, which makes everything at the stall 10% cheaper per level (2 levels).
- **New afareet (Godot only):** the spark afreet (عفريت الكهربا), a knot of loose power cables that sends a spark along the floor (jump over it), from the second district on; and the laundry wraith (عفريت الغسيل), a haunted bedsheet over the roofs that waits above you and drops. If it catches you, you're wrapped up and slower for a moment.
- **Mid-boss (Godot only):** El-Ghaffir, the sleepless watchman (الغفير اللي مابينامش), guards the delivery door in the second district. He sweeps with his stick, stomps (two sparks run along the floor), whistles up laundry wraiths and gets faster at half life. The door stays shut until he's beaten. There's a new achievement for it.
- **El-Ghaffir's story (Godot only):** story cards the first time you meet him and the first time you beat him, with new sketches, and a bonus notebook page from Teta about Am Ragab, the watchman. Bonus pages aren't needed for Teta's last page, so the true ending works as before.
- **District events (Godot only):** from the second district on, some nights bring an event, and Mona warns you on the radio. In a **power cut** everything is darker, the lamps and lit huts are off and Abu Saree's phone light reaches further. At a **wedding** the guests throw money, so every afreet you beat drops coins and confetti.
- **Attack warnings (Godot only):** a ! pops up over an afreet that's winding up an attack. It's on by default, and you can turn it off in Settings.
- **Low life and hits (Godot only):** the screen edge beats red like a heart when your life is under 30%, and flashes red when you're hit (softer with Reduced flashing).
- **Pause screen:** shows how the run is going (night, district, time, money, afareet, rooms) and the perks you have.
- **Show FPS** setting, and faster drawing in big fights: off-screen afareet and dogs aren't drawn, and particles are capped.
- **New sounds (Godot only):** a crackling zap for the spark afreet, a cloth flap for the laundry wraith, El-Ghaffir's whistle, and a wedding jingle with a darbuka. El-Ghaffir has his own fight music, the boss style playing the Islamic Cairo tune in maqam saba. All are made with the same synth as the 0.4 music (`tools/render_audio.js`).
- **Brass kettle (Godot only):** a new weapon, Teta's old kettle. Its hits leave an afreet burning for 2 seconds (3 damage every 0.4 s). Unlock it in the workshop (65 noor), then it appears in crates.
- **New kiosk perks (Godot only):** Teta's pigeon (a pigeon flies with you and pecks the nearest afreet), Patience (a perfect dodge heals 6) and Extra sugar (shai heals twice as much).
- **Colour-blind friendly setting (Godot only):** the life bar, the low-life edge and enemy health bars switch to orange and yellow colours that stay clear with red-green colour blindness, and an afreet about to attack gets a white ring as well as the !.
- **Fixes and polish (round 9):** El-Ghaffir now waits in the middle district of either route (Zamalek runs never met him before), and he no longer walks over gaps. A laundry wraith only wraps you on a real hit, not one your ward blocked. Teta's pigeon's pecks no longer shake the screen. Beating El-Ghaffir is worth 400 points, with its own line on the receipt. The pause summary sits above the buttons. Balance: laundry wraiths were rare (about 1 per district), now about 2, with some in hallways too. Giza had weddings almost twice as often as other districts, now the same odds. A new random-play test covers every district and event on many seeds and runs in CI.
- **First-time tips (Godot only):** short tips teach the moves the first time they matter: counters when an afreet winds up, rolling after your first hit, wall jumps, the heavy hit, the map and waypoints, Noor skills, the slam, and the two new afareet. Each tip shows once, using your own keys. You can turn them off in Settings.
- **Daily twist (Godot only):** the daily city now has a rule of the day, shown on the title screen: Wedding night, Blackout, Glass courier (everyone hits twice as hard), Teta's flock (start with the pigeon) or Payday (coins count double). Everyone gets the same twist on the same date.
- **El-Ghaffir, night 2 and later (Godot only):** he also throws his lantern in an arc, and it leaves a pool of fire on the floor for about 3 seconds.
- **Elite new afareet:** spark afareet and laundry wraiths can now be elites (gold, tougher, with a trait).
- **Pad buttons can be changed (Godot only):** Settings → Controls now changes the controller button as well as the key for each action, with Xbox or PlayStation names. Reset brings back both.
- The boss bar shows the name of whoever you're fighting, and messages move up out of its way.
- **A second full boss: En-Nadaha (النداهة, Godot only).** On night 2, 4 and so on, the last roof in Giza belongs to En-Nadaha, the voice by the river from Egyptian folklore, instead of the Great Afreet. She floats and keeps her distance, and has three attacks: she calls your name and pulls you in (roll to break free), sends a wave of river mist along the roof both ways (jump it), and makes rings on the roof under you that become columns of water. At half life she's faster and calls harder. She has her own fight music (the boss style playing the Zamalek tune in maqam nahawand), story cards with new sketches the first time you meet and beat her, a bonus notebook page from Teta, an afareet guide entry, Masri death text, a score line (1500) and an achievement, Never answer (26 achievements now).
- **New throwable: the football (كورة, Godot only):** unlock it in the workshop (55 noor) and it can turn up in crates. Kick it and it bounces off floors and walls, hitting each afreet in its path (18 damage). On match night it's ready twice as fast. New achievement, Golazo, for hitting 3 afareet with one kick (25 achievements now).
- **Photo mode (Godot only):** pause, then Photo mode. The world freezes and the HUD hides. Move the camera with the arrows (or stick), zoom with roll, change the look with attack (warm film, cool night, black and white, faded, with a little film grain), toggle the vignette with throw and a rule-of-thirds grid with the map key, and press jump to save a PNG. Photos go to the game's `photos` folder (the path shows on screen); in the web build the browser downloads them. New achievement, Rooftop photographer (24 now).
- **Brighter fireworks** on match night: each spark has a soft glow so it reads against the night sky.
- **Match night (Godot only):** a new district event. Egypt is playing and the whole district is watching. About every 30 to 45 seconds Egypt scores: fireworks go up, "GOOOAL!" (جوووون!) pops up, the afareet freeze for a moment to watch (bosses don't), and Abu Saree runs faster for 3 seconds. Mona warns you on the radio, and the Hat-trick achievement is for seeing 3 goals in one district (23 achievements now).
- **Damage taken (assist, Godot only):** Settings → Damage taken sets how much damage you take from afareet, falls and traps: 100%, 75% or 50%. Your score stays the same.
- **Continue a run (Godot only):** the game saves your run at the start of each district and at Am Sayed's kiosk. If you close the game, the browser tab or the phone app, the title screen shows "Continue" and takes you back to the start of that district (or the kiosk) with the life, money, weapons and perks you had. The pause menu's button says "Save and go to the title". Losing or finishing the run deletes the save, and starting a new run replaces it.
- **New afreet: the satellite dish afreet (عفريت الدش, Godot only):** a possessed dish on the roofs of Zamalek and Giza, and everywhere from night 2. It turns slowly, shows a red aiming line, then fires a beam at chest height. Jump it, roll through it, or get behind the dish. It has a first-time tip, an afareet guide entry and an achievement, Bad reception (beat 10). 22 achievements now.
- **Afareet guide (Godot only):** the stats page lists every kind of afreet with how many you've beaten and a tip on how to fight it. The ones you haven't met yet show as ???.
- **4 new achievements (21 now):** Fuse box (20 spark afareet), Laundry day (15 laundry wraiths), Boiling point (30 afareet beaten while burning from the kettle) and Whatever the city throws (finish a daily city night).
- **Fix:** the new ways to die (spark afreet, laundry wraith, El-Ghaffir, paper kite, the Great Afreet's photographs) now show in Masri on the receipt and the stats page in Arabic, not in English.
- **Fix:** breaking the first cracked wall in a district now counts as a secret on the receipt and in the score, as it does on the web.
- **The hero is now Abu Saree (أبو سريع, "the quick one"):** the courier's name changed from Nour in every story card, Mona's and Am Sayed's lines, En-Nadaha's call, and the docs (Godot only; the frozen web 0.6 keeps Nour). The noor currency (light) keeps its name.
- **Teta's challenges (تحديات تيتا):** opt-in rules on the title screen for normal runs: Tough afareet (+50% life, bosses too), Hard hitters (+30% damage), No tea breaks (the kiosk doesn't heal), Blackout (a power cut in every district) and Rush hour (afareet 20% faster). Each one adds 20% to the score, with a line on the receipt and a `heat` column in the run log CSV. The daily city ignores them. New achievement (27 now): Teta would be proud, for winning a night with 3 or more on.
- **Abu Rigl Maslukha (أبو رجل مسلوخة), a new afreet from Egyptian folklore:** the bogeyman Teta used to warn about. A tall figure in a galabeya with one bandaged leg who crouches (the warning), leaps at you and stomps where you stood, then stops to catch his breath. He never jumps off his own roof. From the second district on, with an afareet guide entry, a tip, a Masri death cause, a notebook page and an achievement (Not scared any more: beat him 5 times).
- **New weapon, Teta's fanous (فانوس تيتا):** her old Ramadan lantern, unlocked in the workshop (80 noor) and found in crates. The last hit of a combo dazzles the afareet for 1.2 s (bosses shrug it off), and it lights up a much wider circle around you in the dark and in power cuts.
- **New district event, Ramadan night (ليلة رمضان):** garlands of fawanees over the roofs and the lamps turned into coloured lanterns. Every 55 s the iftar cannon booms and every afreet near you is dazzled for 2.5 s. It has its own music, the sufi style playing Am Sayed's tune in maqam bayati with a fight stem, plus a new cannon sound. New achievement: Ramadan kareem (hear the cannon 3 times in one district).
- **Story: how Abu Saree got his name.** After your first delivery, Am Sayed tells the story: aged six, sent for bread, back before Teta's tea went cold, with the change and a pigeon. There are 3 new pencil drawings (the bread run, Abu Rigl's leap, a Ramadan night) and 3 new bonus notebook pages (Abu Saree, Abu Rigl Maslukha, Ramadan lanterns). 30 achievements now.
- **New Noor skill, Teta's flock (حمام تيتا):** a wave of pigeons sweeps the roof ahead of you, hitting every afreet in its path (45 mana). It drops as a skill pickup like the others.
- **New afreet, the haunted pigeon tower (برج حمام ملبوس):** a wooden rooftop coop on stilts that never moves. It coos (the warning), then sends 2 pigeons (3 for elites) that climb and dive along a straight line picked at that moment. Step aside, then break it. Knockback doesn't move it. From the second district on, with a guide entry, a tip, a Masri death cause and an achievement (Coop cleaner: break 10).
- **Mona's side orders (أوردرات جانبية):** most districts now have an optional parcel, always marked on the map as an orange square. Take it to the Am Sayed kiosk that Mona names, which then gets the marker, for +25 money, +12 noor and +300 score. There's a receipt line, a `sides` column in the run log CSV, and an achievement (Extra mile: deliver 5). 32 achievements now.
- **New district event, a winter rain night (ليلة مطرة):** rain streaks over everything (fewer with Light graphics) and wet, slippery roofs, so you slide further when you stop. Lightning flashes now and then with a new thunder sound (much softer with Reduced flashing), and the lanterns' fireballs fizzle out early. Not in the khamaseen district. New achievement: Wet to the bone (5 lightning strikes in one district).
- **New throwable, the clay water pot (قلّة):** unlocked in the workshop (50 noor) and found in crates. It flies in an arc and splashes: 14 damage nearby, it soaks the afareet so everything they do takes twice as long for 3 s, puts out burning, and douses fireballs and El-Ghaffir's lanterns.
- **Two new kiosk perks:** Rooftop runner (12% faster) and Khamsa (خمسة وخميسة: one hit in six just doesn't land). 33 achievements now.
- **Fix: controllers now work in every menu.** The D-pad and stick already moved the menu cursor, but the A and B buttons (✕ and ○ on PlayStation) were never wired to "confirm" and "back" outside a run. Now A chooses and B goes back on the title, settings, kiosk, workshop and every other page, and a hint at the bottom of each menu shows this whenever a controller is connected.
- **Air dash:** Abu Saree can dash once in mid-air on every jump (a stretch and a coloured trail show it). The Tuk-tuk burst kiosk perk now gives a second air dash. Landing or bouncing off a slam gives them back.
- **Dash strike (زقّة ضاربة):** press attack during a dash (ground or air) for a lunge that does 1.5× damage, counts as a critical and shows a gold ring.
- **Dash afterimages:** every dash leaves fading copies of Abu Saree behind: cyan on the ground, gold in the air, warm white for the dash strike.
- **A living sky:** pigeon flocks wheel past high over the skyline, stars shoot on clear nights and a plane blinks its way across now and then (no birds or shooting stars in the rain).
- **Graffiti walls (جرافيتي):** each maze district has two blank wall patches with a spray can in front of them. Dash through one and Abu Saree sprays a colourful Masri slogan on it ("أبو سريع عدّى من هنا", "القاهرة ما بتنامش" and 8 more), with paint drips and his lightning mark, a new spray-can sound, +6 noor and +100 score. A new achievement, Rooftop artist, is for 12 tags (34 achievements now). A first-time tip explains the air dash.
- **Hexed parcels (طرد معمول له عمل):** from the second district on, about half the districts hide a dark parcel with an eye seal and violet smoke. Press Down on it for a big tip (60 money, 25 noor, full mana), but you are hexed: until you defeat 8 more afareet (10 on later nights), any hit that lands takes all your life (the blue eye charm still saves you once). Violet wisps circle Abu Saree, an eye glows over his head, the screen edges turn violet and the HUD counts down. Lifting the hex gives +15 noor. New sound, new death cause, new achievement "Hex breaker".
- **Kill streaks (سلسلة):** defeat afareet within 3 seconds of each other to chain a streak, shown under your slots with a bar that runs down. ×3 gives a few coins, ×6 gives 8 noor and mana, and ×10 (and every 5 after) brings a zaghrouta from the balconies that heals 10, with its own sound. Getting hit breaks it. New achievement "Balcony cheers" (36 achievements now).
- **Spirit columns:** every afreet you defeat sends up a thin column of light with rising embers, coloured by the afreet.
- **Craft marks on weapons (صنعة):** about 60% of the weapons you find on the roofs carry a mark from the workshop that made them, shown by a coloured glow on the floor and a gem on your weapon slot. The swing shows the mark's colour too. Marks: Hot (hits set afareet burning), Sharp (every third hit is a critical), Heavy (10% more damage and much more knockback), Lucky (more money drops) and Thirsty (every hit fills a little mana). The mark goes with the weapon when you swap, so you can choose a build. Weapons from Am Sayed's stall always carry one. A saved run keeps your mark and any hex.
- **Contact shadows:** Abu Saree and the afareet standing on the roof now cast soft shadows. In the air, Abu Saree's shadow stays on the floor below him and shrinks with height, so landings are easier to judge.
- **Express chests (صندوق إكسبريس):** in each maze district, the small chest farthest from the start sits behind one of Am Sayed's shop shutters. The shutter creeps down as its timer runs out (35 to 95 seconds, more the farther it is) and padlocks when it hits zero. Reach it in time for +30 money, +15 noor and full mana on top of what's inside. It always shows on the map as a pulsing gold dot, and the HUD shows the time left. New achievement "Before the shutter" (5 express chests).
- **Rooftop cats (قطط السطوح):** up to 3 cats sit on the roofs of each district, swaying their tails. Stand still next to one for a moment to pet it: it purrs, hearts float up and you get +3 life (once per cat). Run, dash or fight near them and they bolt. New purr sound and achievement "Friend of the roof cats" (10 cats, 38 achievements now).
- **Footwork effects:** little puffs of roof dust kick up behind Abu Saree's heels when he runs, and grit scrapes off the wall while he slides down it (fewer with Light graphics).
- **Rooftop arenas (حلبة السطح):** about half the districts have a red rug laid out on a flat roof between two lamp posts, with a gold arrow over it. Press Down on the rug and 3 waves of afareet (2, 3 and 4, one more each on later nights, with a ghoul leading the last wave from district 2 on) step out of swirling smoke portals. The lamps turn red and light rises at the edges while the fight is on. Beat every wave without leaving the posts for 40 money, 20 noor and a weapon with a craft mark. Walk out and the prize is gone. New achievement "Rooftop champion" (3 arenas, 39 achievements now).
- **Gas cylinders (أنبوبة بوتاجاز):** 1 to 3 blue cooking-gas cylinders stand on the roofs of each district. Hit one, or let a lantern afreet's fire touch it, and it shakes, hisses and blinks red for about a second, then blows up: 40 damage (more on later nights) to every afreet within reach with big knockback, crates broken, and any cylinder close by set off in a chain. Stand too close (unless you're dashing) and it hurts you too. Fire, smoke, flying scraps, a shockwave and a heavy shake. New death cause and achievement "Butagaz!" (3 afareet in one blast, 40 achievements now).
- **Phantom tuk-tuk (توكتوك العفاريت):** a new afreet on longer roofs from district 2. It flashes a green headlight down its lane and honks, then charges along the floor (hits don't stop it). It stalls at the end of the run, which is your chance to hit it. Beating 5 earns "Traffic police" (41 achievements now). It has a story page, a tip, a guide entry and a new horn sound.
- **Two new kiosk perks:** Short fuse (gas blasts reach further and never hurt you) and Wedding drummer (kill streaks last longer).
- **Teta's sketchbook and guide (كراسة رسم تيتا):** from the title screen ("Sketchbook and guide") or the pause menu ("Guide"). Three tabs: People (pencil sketches and notes on Abu Saree, Teta, Am Sayed, Mona, the cats, Al-Mansi and the Hakawati), Afareet (every afreet you've met, with how many you've beaten) and How to play (10 sections that show your own keys). Anyone you haven't met stays "???".
- **Richer receipt:** the end-of-run receipt adds arenas won (×250), express chests (×100) and your best kill streak.
- **Three new districts (Godot only): Maadi, Helwan and El-Shobak El-Gharbi.** Each has its own skyline, building colours, maze shape, afareet, story cards, a call from Mona and music with a fight version:
  - **Maadi (المعادي), upscale:** villas with tiled roofs, glowing rooftop pools, palms, big round trees and towers on the Corniche. A haunted satellite dish on every villa. Smooth 90s pop in maqam ajam. Wide maze.
  - **Helwan (حلوان), sha'bi:** red-brick blocks with rebar sticking out of the top, washing lines, factory sheds, cement silos and chimneys breathing smoke under an orange sky. Lots of tuk-tuks and sparking cables. Sha'bi in maqam hijaz. Tall maze.
  - **El-Shobak El-Gharbi (الشوبك الغربي), countryside:** palm groves, a canal catching the moon, low mud-brick houses, pigeon towers and haystacks under a sky full of stars. Pigeon towers and Abu Rigl. A country mawwal in maqam rast. Low, long maze.
- **A fork out of Downtown:** each night, Downtown's two delivery doors lead to two of the five middle districts (Islamic Cairo, Zamalek, Maadi, Helwan, El-Shobak), picked from the seed. A sign over each door names where it goes. Mona's line at the kiosk now tells you to read the signs.
- **New achievement "Beyond Cairo"** for delivering in all three new districts (42 achievements now).
- **Something to play with in each new district:**
  - **Helwan steam vents (بخار المصانع):** rusty grates on the roofs puff steam every few seconds. They glow and shake just before. Stand on one when it blows and it throws you high, which also gives your air dash back. Afareet caught in it get scalded and knocked up.
  - **Maadi rooftop pools (حمام السباحة):** stand in the water to heal slowly, 1 life at a time, up to 15 per pool. Splash and ripples.
  - **El-Shobak haystacks (كومة القش):** land on one to bounce higher than a spring, with straw flying. Hit it once and it spills coins.
  - New sounds (steam, splash), a tip, the guide's "Nights and districts" section rewritten (it still said four districts), and the achievement "Local knowledge" for using all three (43 achievements now).
- **Play online, always up to date:** https://hishamohsen47.github.io/sotouhy/ now runs the Godot version. A new GitHub Actions workflow (`.github/workflows/pages.yml`) exports the web build and publishes it on every merge to `main`. The old web 0.6 stays online at `/classic/` as an archive. The 0.6 and 0.7.0 itch.io builds are kept only for the record.
## Godot 0.7.0 (2026-11-30): the first Godot release
The game now runs on Godot 4.7.2 (`godot/`), with downloadable Windows and Linux builds and a web build for itch.io. It plays like the web 0.6.0: the same seeded mazes (identical per seed), combat, enemies, boss, kiosk and stall, perks, workshop, story, notebook, music and both languages.
- **New in the Godot version:**
  - The city behind the roofs is drawn in real parallax layers.
  - Darkness indoors and underground, with real lights.
  - A camera that pushes in for the district card and pans to the door on delivery.
  - Touch buttons on touch screens, Android back button = pause, and phone vibration.
  - An app icon, and the version on the title screen.
- **Drawn like the web now:** roof dogs (legs, ears, curled tail, dizzy stars when booped) and tea glasses.
- **Reduced flashing** now softens hit flashes and swaps Nour's blink for see-through.
- **Release builds:** the testing shortcuts (N, R, B, 1–4) are off, and there's no Quit button in the browser.
- **Not yet in the Godot version:** the radio station switcher (each district has its own theme), map waypoints and remappable controls.
- **itch.io package:** store text in English and Masri, the cover, screenshots and beginner upload steps (`docs/itch/`).

## 0.6.0 (2026-11-30): combos, elite traits, a third boss phase
- **Am Sayed's stall (فرشة عم سيد):** the money you pick up now buys things at every kiosk, before you take your free perk:
  - glass of shai: heal 35
  - plate of koshary: +15 max life and a full heal
  - from under the counter: swap to another unlocked weapon
  - show me something else: reroll the perks, pricier every time
  - one more favour: a random extra perk
  - **Haggle (فاصِل):** one try per kiosk for 20% off. Am Sayed answers in Masri whether it works or not.
  - Prices rise 25% each night. Money you spend still counts toward the score (`run.spent`).
- **Egyptian money names:** the gineih (جنيه) is the coin and loose change is fadda (فضة). 100 gineih are shown as a big bareeza (بريزة كبيرة), for example «بريزة كبيرة و37 جنيه». They appear in the HUD, at the kiosk, on chest pickups and on the receipt (`money(n)`).
- **Combos:** hits that land within 2.4 s of each other chain into a combo, shown under the coins. From the 4th hit, each one adds 4% damage, up to +40%. Every 10 hits gets a Masri shout and 10 mana. Getting hit breaks the combo. The best combo is saved in `run.bestCombo`.
- **Elite traits:** every elite (معلّم) now has one of three traits:
  - **Quick** attacks much more often.
  - **Armoured** has a blue outline and blocks the first 3 plain hits. A heavy swing, a counter or any critical hit breaks the armour.
  - **Fiery** has a red outline and bursts into 6 fireballs when it dies.
- **Al-Mansi's third phase:** below a quarter of its life, Al-Mansi shouts "افتكروني!" (Remember me!) and adds a **photograph storm**. Old photographs rain down, and their shadows on the roof show where each one will land. The boss bar turns gold.
- **Juice:**
  - Hits throw sparks in the direction of the knockback (off in Light graphics).
  - Pigeons sit on the pigeon huts and take off when you run past.
- **More Masri:** 6 new Am Sayed kiosk lines (with tips about counters, combos, armour and fiery elites), 3 new results-screen lines, and new kill shouts.
- **Bug hunt:** a bot sweep of 240 generated levels (3 nights × 4 districts × 16 seeds, plus Downtown's second exit) found no unfinishable level.
- **Tests:** new `stall.js` covers money names, buying, too little money, reroll prices and haggling. New `combat6.js` covers combos, the three elite traits, the boss's third phase and its photographs, and the pigeons.


## 0.5.0 (2026-11-30): new rooms, the wild kite, the umbrella and new tunes
- **8 new hand-made rooms (33 in all),** each with its own background art:
  - **Kite roof** (every district).
  - **Wedding roof** with string lights and chairs (Downtown, Giza).
  - **Dome roof** (Islamic Cairo).
  - **Houseboat roof** with a springy clothesline over the Nile (Zamalek).
  - **Tentmakers' hall** hung with khayamiya panels (Islamic Cairo).
  - **Old library** with tall bookshelves (Zamalek).
  - **Bakery** with a glowing oven (Downtown, Giza).
  - **Old aqueduct** with stone arches (Islamic Cairo, Giza).
- **New enemy: the wild kite (طيارة ورق ملبوسة).** It appears on roofs only. It drifts above you, shudders, then dives at where you were standing. After the dive it is open to a hit while it climbs back up.
- **New weapon: the umbrella (شمسية).** It hits like a stick, and while you hold it, holding jump in the air floats you down. Unlock it in the workshop and it appears in crates.
- **3 new kiosk perks:**
  - **Second glass:** kiosks heal you fully.
  - **Locksmith:** vaults open without the key.
  - **Hot sauce:** afareet next to you take 20 damage when you get hit.
- **2 new workshop upgrades:**
  - **Unlock: Umbrella.**
  - **Am Sayed's network:** every kiosk is found from the start of each district.
- **New music:** a title theme (the Sotouhy motif) and a slow tea-break tune at the kiosk. A new radio station, **Hadra Nights** (ليالي الحضرة), has a turning ayyub rhythm, ney and voice. Everything follows the 0.4 mix: a gentle low end, sections that change, and rotating lead instruments.
- **Tests:** new `content.js` covers the kite dive, the umbrella float, the new perks and upgrades, and the title and kiosk themes. `music.js` also checks the new styles. The test hook adds `showKiosk, meta, WEAPONS`.


## 0.4.0 (2026-11-30): new music, sketched cutscenes
- **Music, rebuilt from scratch:**
  - **Original melodies** for every district and the boss (`THEMES`). Each tune has an A part and a B part, and B changes key.
  - **Arrangements that change:** a 32-bar cycle with an intro, A, B, a darbuka break and a finale. Instruments come in and out, the lead instrument changes every cycle, and there are drum fills every 4 bars.
  - **New and remade instruments:** mizmar, riq, a proper darbuka (doum, tek, ka), a plucked bass oud and a qanun tremolo. Each one has its own place in the stereo field.
  - **Real mixing:** separate buses, a generated reverb, EQ that keeps the bass under control, a compressor and a limiter. Every style is balanced to the same loudness.
  - **Reacts to the game:** drums build up when afareet are near, the mizmar joins big fights, and music sounds muffled indoors and underground. Calm stretches drop the drums.
  - All 8 radio styles (sha'bi, takht, mahraganat, Radio Zahma, Mawwal FM, Nostalgia 90, Sahrat Tarab and the boss) were rebuilt on the new engine.
- **Sound effects:** layered hits, whooshes for jumps, dashes and swings, bell-like coins and orbs, deeper booms, and a little random pitch so repeated sounds don't sound copied.
- **Story and cutscenes:**
  - Every story card now has a **hand-sketched drawing** (ink on paper, drawn in stroke by stroke). There are 15 scenes in all.
  - **New district cutscenes** play the first time you reach Islamic Cairo, Zamalek and Giza. In them, Teta's voice breaks through the radio with pieces of Al-Mansi's story.
  - **New boss intro:** Al-Mansi speaks before the fight.
  - **The ending** gains a reveal: Am Sayed sent the box, because Teta left it with him twenty years ago.
  - All new text is in English and Masri.
- **Tests:** new `music.js`, which renders every style and checks for NaN, clipping, loudness, the bass share, every sfx and every story card. `story.js` checks the boss intro. The test hook adds `sfx, playStory, STORY, renderTrack, auditionLead, PRESETS, THEMES`.


## 0.3.0 (2026-11-30): moves, map and fonts
No new rooms in this version; it's about how the game plays and reads.
- **Movement and combat:**
  - **Ledge mantle:** jump at a wall whose top is at Nour's head or chest height and keep pushing toward it, and Nour pulls up onto it. 3-tile steps are much less fiddly.
  - **Fast-fall:** hold ↓ in the air to fall faster (up to 1250 instead of 950).
  - **Perfect dodge:** rolling through an attack or a fireball now refills 12 mana, slows time for a beat and says "Perfect dodge!" (زوغة حلوة!). Counted in `run.dodges`.
- **Map and navigation:**
  - Rooms next to an explored room, through an open doorway, show on the map and minimap as unexplored with a "?".
  - **Waypoints:** on the map, the arrows move a cursor between known rooms, and Space or a click sets a waypoint (C clears it). A guide arrow beside Nour points at the next doorway, shaft ladder or hatch, with a room count. The minimap and map draw the route as a dotted line. The waypoint clears when you arrive.
  - **Room names** (all 25 rooms, English and Masri) under the map cursor and above the minimap.
  - Living elites are marked on the map, and opened chests stay as grey dots. The legend lists elites and the waypoint.
- **Fonts:** a comic-book look. English uses Bangers for titles and Comic Neue for text; Arabic uses Lalezar for titles and Baloo Bhaijaan 2 for text. Offline, it falls back to Comic Sans MS or Tahoma.
- **Text:** the title screen and Giza's warning now describe the maze and the khamaseen gusts instead of the old sandstorm chase.
- **Tests:** new `mech.js`. The test hook adds `setWaypoint, wpPath, wpAim, mKnown, roomName`.


## 0.2.0 (2026-11-30): deeper mazes
- **9 new hand-made rooms, 25 in all.** Most belong to one or two districts (new `dist` field) and have their own background art (new `art` field, drawn by `roomArt`):
  - Downtown: a billboard roof and an old cinema with a screen and curtains.
  - Islamic Cairo: a minaret roof, and a mashrabiya courtyard (also in Giza).
  - Zamalek: a Nile bridge with two plank rides, and a villa with a chandelier.
  - Giza: an unfinished red-brick scaffold roof.
  - Underground: a metro tunnel (Downtown, Zamalek) and an old hammam with a star-lit dome (Islamic Cairo, Giza).
- **Elite afareet (معلّم):** the vault always has one, and other dead ends sometimes do. They have a gold outline and 2.4× life, attack about 45% faster, and drop shai, 4 coins and triple noor.
- **Exploration counts:** the receipt shows rooms explored, plus score lines for chests (×40), secrets (×100) and elites (×150). The CSV export gains `rooms, chests, secrets, elites` columns.
- **Fixes from a sweep of 720 generated mazes:**
  - Kiosks and exit doors could sink into a wall at a closed doorway, or stand on rebar or a satellite dish (one launched you off the kiosk).
  - Chests could be stacked on top of kiosks.
  - Big tank ghouls could spawn half inside a wall.
  - An exit door could end up on a high platform when its usual spot was taken; doors now use solid floor anywhere in the room first.
  - Placement now checks the whole footprint, keeps clear of hazards, props and anything already placed, prefers solid floors, and places kiosks and exits before treasure.
- **Story:** Mona's and Am Sayed's Giza lines now talk about the khamaseen gusts on the open roofs, not a chase.
- **Tests:** `maze.js` gains a placement sweep (96 mazes), elite and district-room checks. The test hook exposes `damageEnemy`.


## 0.1.0 (2026-11-30): the maze update
The version number restarts at 0.1.0: this is the first build with real exploration, so it counts as the first "proper" version of the game.
- **Seeded mazes of hand-made rooms.** Every district is now a grid of rooms (5×3 in Downtown, 6×3 later, one column wider on each loop, up to 8). Each room is a 32×18-tile template drawn by hand, picked by seed and stitched together.
  - **Three layers:** open rooftops on top (`r_*`), flats, stairwells and workshops inside the buildings (`i_*`), basements and old cisterns underneath (`u_*`). 16 templates in all, including a river roof with pulley planks and the Giza boss arena.
  - **Paths:** a seeded maze (a spanning tree) plus 1–3 extra links, so there are loops, branches and real dead ends. Doorways go left and right, shaft ladders go up, platform hatches drop you down (hold ↓).
- **Secrets and treasure:** dead ends hold chests. One becomes a **vault**, closed by a shutter or a hatch, and **Teta's roof key** sits in another dead end. Cracked walls (2 hits) hide coins and chests.
- **Multiple exits:** Downtown has two delivery doors, to Islamic Cairo and to Zamalek. The one you use sets your route.
- **Kiosk teleports:** kiosks are spread across the maze. Each one you find is a travel point: ↓ at a kiosk, or pick one on the map.
- **Minimap and map screen:** the minimap (top right) fills in as you explore and shows kiosks, chests, the key, the vault and exits. **Tab** (pad: View) opens the full map. Click or tap the minimap to open it too.
- **Lighting:** rooms inside are darker and the cisterns darker still, lit by hanging lamps, kiosks and chests.
- **Giza:** the khamaseen chase is replaced by wind gusts on the open roofs. Al-Mansi spawns when you reach the arena roof.
- **New death cause:** "Fell into an old cistern" (وقعت في صهريج قديم).
- **Fairness:** every template is checked for reachable exits and items with jump-arc rules (`tests/maze.js`), and the level bot now navigates the maze room by room. All 30 bot runs deliver, and a sweep of more than 5,000 seeds found no unfinishable level.
- **Tests:** new `maze.js`; `bot_levels.js` rewritten for mazes; `feel.js` and `v9.js` updated.


## v9.0 (2026-11-30): bigger in every direction
- **New enemy, the shisha afreet** (عفريت الشيشة):
  - A floating hookah spirit in Islamic Cairo, Zamalek and Giza that keeps its distance.
  - It telegraphs (its coal flares red), then blows 3 slow smoke rings that hang in the air and block the way.
  - Swat the rings with any attack, or clear them with Noor burst.
- **New weapons, unlocked in the Workshop:**
  - **Broom** (مقشة): the longest reach.
  - **Frying pan** (طاسة): hitting a fireball sends it back as a blue "return to sender" shot.
- **Down-slam:** press down + attack in the air. Nour drops fast and bounces off an afreet (a pogo), or makes a small shockwave on landing.
- **Progression:**
  - New kiosk perks: Iron heel (double slam damage, wider shockwave) and Rooftop cat (an extra wall jump per wall, slower slide).
  - New workshop upgrades: Unlock Broom, Unlock Frying pan, Shai thermos (+15 life at the start of each district, 2 levels).
- **Story:** Mona radios in at the start of every district.
- **Look:** pigeon towers (غيّة) on some roofs, and Ramadan zeena flag strings over the gaps in Downtown and Islamic Cairo. New pixel icons and a shisha sprite sheet (`shisha.png`, 6 frames).
- **Stats:**
  - Every run is logged (date, seed, night, route, deliveries, kills, noor, score, time, result, where you fell).
  - **Export stats (CSV)** on the results screen downloads `sotouhy-runs.csv`, ready for Excel, Power BI, Tableau or R.
- **Accessibility:**
  - New *Game speed (assist)* setting (100/85/70%).
  - If the game runs below about 36 fps, it suggests the Light graphics mode once.
- **Fixes:** a clipboard permission error no longer appears when exporting.
- New test: `v9.js`.

## v8.0 (2026-11-30): the story, Teta's radio, and a better look
- **Story** (`docs/STORY.md`). Nour carries Teta Zeinab's old radio across the roofs to Al-Mansi, "the Forgotten One".
  - The night repeats every time Nour falls, which is the roguelike loop told inside the story.
  - **Prologue cutscene** on the first shift (Next/Skip, keyboard, pad or touch).
  - **Kiosk radio lines:** Am Sayed (who somehow runs every kiosk) and Mona the dispatcher.
  - **Ending cutscene** after the boss, short epilogues on later wins, and a **true ending**.
  - **Teta's notebook:** 12 pages unlocked across runs, readable from the title screen.
  - The results screen has a line from Am Sayed or Mona, plus any pages you just unlocked.
- **Teta's radio:** four new original stations, each with a Masri DJ:
  - Radio Zahma (70s–80s taxi-cassette sha'bi)
  - Mawwal FM (a free mawwal that opens into a groove)
  - Nostalgia 90 (jeel pop)
  - Sahrat Tarab (late-night strings and qanun)
  - Auto mode now uses them per district.
- **Wall jump reworked:**
  - Jump while holding toward the wall to climb it (3 per wall), or away from it for a strong leap to the opposite wall (the count resets on a new wall).
  - The slide is slower, Nour stays on the wall without input, and the timing window is wider.
- **Look:**
  - New district palettes: khedival ochre Downtown, limestone and mashrabiya in Islamic Cairo, art-deco greens in Zamalek, and Giza's unfinished red-brick blocks with concrete frames.
  - Facade detail: AC units with drips, satellite dishes and balcony laundry.
- **Fonts:** Jersey 10 for English titles and Rakkas (Egyptian poster style) for Arabic titles, alongside Pixelify Sans and Handjet.
- **More Masri:**
  - 40 shop signs.
  - Kill shouts (عاش! جامد! يا معلّم!).
  - The boss now has a name, المنسي.
  - Corrected "hold" wording in the controls.
- **Bug fixes:**
  - You could walk off the back of the first roof and fall.
  - The settings menu could open during cutscenes.
  - The end wall is taller, so the wall jump can't skip it.
- New tests: `story.js`, `radio.js` and `fuzz.js` (random input in every district, both languages and both graphics modes).

## v7.0 (2026-11-30): feel pass, settings, open source
- **Charged heavy attack.** Hold attack (J, □ or X, or the touch button). Nour glows gold after 0.42 s; let go to swing.
  - The heavy swing does twice the weapon's best hit, has a longer reach and knockback, lunges forward, and breaks the tank ghoul's armour.
- **Wall slide and wall jump.** Push into a wall while falling to slide down it slowly, then jump to kick off it.
  - You get two wall jumps per jump, so you can save a near miss but can't climb out of the street.
- **Settings menu (⚙, or O).** Music volume, sound effects volume, screen shake (100/50/0%), reduced flashing, controller rumble and graphics.
  - It works with the mouse, the keyboard and controllers (Y/△ while paused, B/○ to go back), and is saved in `sotouhy.settings`.
  - Reduced flashing softens the white hit flashes and stops the blink while you're invincible.
- **Open source on GitHub** under the MIT license, playable on GitHub Pages.
  - New `AGENTS.md` and `CLAUDE.md`, so any AI agent can pick up the rules.
  - New `tools/sync_artifact.js` (`npm run sync`).
- New test: `feel.js`.

## v6.0 (2026-11-30): detailed pixel art
- **Pixel-art renderer.** The world is drawn at 480×270 and scaled ×2 with hard pixels.
  - Background layers, fog, lights and the lighting pass are all built at that resolution.
  - The sky is a dithered gradient, and the camera and shake snap to the pixel grid.
- **Editable sprite sheets** in `game/sprites/`: the courier (16 frames), smoke afreet, fanous, tank ghoul, the Great Afreet (2 phases), 11 icons, crate, water tank and windows.
  - They're plain PNGs, so you can edit them in Aseprite, Piskel or Photoshop. `docs/SPRITES.md` explains how.
  - If a PNG is missing, the game falls back to its vector art.
- **Pixel fonts:** Pixelify Sans for English and Handjet for Arabic, on the menus and the HUD.
- **Pixel-style UI:** square panels, hard drop shadows, a chunky life bar and mana bar. Damage numbers and labels are drawn sharp on top of the pixel view.
- **Graphics: Full / Light** toggle for slower devices.
- `tools/make_sprites.py` generates the default art.

## v5.0 (2026-11-30): Masri, 2.5D, life and mana
- **Full Egyptian Arabic (عامية مصرية) version.** A language toggle (title screen and bottom bar) switches every menu, HUD line, perk, item, death cause and intro card. The layout goes right to left, the font is Cairo, and the choice is saved.
- **2.5D look, inspired by the genre (all art original):**
  - Rooftops and huts are drawn as boxes with a top face and a side face that turn with the camera.
  - Characters get volume shading and a rim light from each district's moon or sun.
  - Contact shadows under everyone.
  - Moon and sun rays, drifting fog in two depths, a blurred foreground layer (depth of field), additive glow on lights, and a light beam over the delivery door.
- **Life bar** replaces hearts. It has a damage trail, a white flash on hit, 25-point ticks and a low-life pulse. Each attack type now does its own damage, which scales with the night.
- **Mana bar and Noor skills:** Noor burst (area blast), Swallow sparks (3 homing bolts), Blue eye ward (4 s shield).
  - Mana refills over time, from noor orbs and from kills.
  - Skills also drop from crates.
- New kiosk perks: Karkade (faster mana) and Sugarcane juice (+30 max mana). New workshop upgrade: Deep breath (+20 max mana per level).
- Gamepad: RB/R1 and LT/L2 now trigger the skill; roll is on B/○ and RT/R2.
- New tests: `skills.js` and `arabic.js`.

## v4.1 (2026-11-30): handoff release
- Fixed: Xbox "Wireless Controller" pads were labelled as PlayStation. `isSony()` now excludes Xbox ids first.
- Added the handoff package: README, AI_CONTEXT, docs (technical, design, beginner guide) and the Playwright test suite with fixed seeds.

## v4: Sha'bi nights
- **PlayStation controllers** (DualShock 4 / DualSense): ✕○□△ glyphs in every hint, a fallback for the raw Sony mapping (d-pad hat axis), and rumble.
- **New music:** two original generated styles join takht.
  - *Sha'bi*: accordion, tabla rolls, organ stabs, saw bass, "hey!" shouts.
  - *Mahraganat*: 808 kick, claps, hats, an auto-tune-style stepped lead.
- **Radio stations:** Auto / Sha'bi / Mahraganat / Takht. Switch with N, L3 or the title-screen button; the choice is saved.
- **Boss: the Great Afreet** on the last Giza roof. It has 2 phases (dive with shockwave, fireball volley, smoke summons), a boss card and a slow-motion kill.

## v3: سطوحي (Sotouhy). Roguelite combat (inspired by the genre; all content original)
- Renamed from Sateh to Sotouhy.
- Melee weapons with combos: tahtib stick, copper tray, ring of keys. Throwables: the shibshib and the firecracker.
- Dodge roll with i-frames, hit-stop, counters on telegraphs, armor.
- Afareet: smoke afreet, possessed fanous, tank ghoul.
- Weapon crates, noor orbs banked on delivery, and a persistent Workshop. Route choice (Islamic Cairo or Zamalek), loops, daily city.

## v2: Upgrade + Xbox controllers
- XInput / Xbox controller support (standard mapping, menu navigation, rumble).
- Kiosk perks between districts, pulley planks in Zamalek, the sandstorm chase in Giza, cinematic lighting, grain and camera zoom.

## v1: Sateh (سطح)
- First version: a courier parkour platformer across 4 Cairo districts.
- Procedural seeded rooftops, satellite-dish launches, coins, street dogs and pigeons, tea pickups.
- Generated takht music in Egyptian maqamat, and letterbox intro cards.
