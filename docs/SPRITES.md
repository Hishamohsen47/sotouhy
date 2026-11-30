# Editing the pixel art (sprites)

All the characters, enemies, icons and some props are ordinary **PNG images** in `game/sprites/`.
Open one in a pixel editor, change it, save it, refresh the game, and your art is in. You don't touch any code.

## 1. Pick an editor (any of these works)

| Editor | Price | Notes |
|---|---|---|
| **[Aseprite](https://www.aseprite.org/)** | ~$20 (or free if you compile it) | The standard for pixel art. Has grids, animation preview and onion skin |
| **[Piskel](https://www.piskelapp.com/)** | Free, runs in the browser | Easiest place to start |
| **[LibreSprite](https://libresprite.github.io/)** | Free | A free fork of an older Aseprite |
| **Photoshop** | You already have it | Works well with the settings in section 4 |

## 2. How a sheet is laid out

Each PNG is **one row of frames**, all the same size, left to right. Frame 0 is the leftmost one.
**Keep the frame size and the number of frames the same**, because the game cuts the sheet into those exact squares.

| File | Frame size (w×h) | Frames, in order |
|---|---|---|
| `courier.png` | 18×24 | 0–1 idle · 2–7 run · 8 jump (going up) · 9 fall · 10–13 roll · 14 attack wind-up · 15 attack swing |
| `smoke.png` | 18×26 | 0–3 idle float · 4–5 warning (red, about to lunge) · 6 lunge |
| `lantern.png` | 14×20 | 0–1 flicker · 2 warning (about to shoot) |
| `ghoul.png` | 26×30 | 0–3 walk · 4 warning (arms up) · 5 slam |
| `boss.png` | 44×56 | phase 1: 0–3 idle · 4 warning · 5 dive · 6 stunned · then **phase 2 (enraged)** uses the same 7 poses as frames 7–13 |
| `shisha.png` | 18×28 | 0–3 float · 4 warning (coal flares red) · 5 blow |
| `icons.png` | 14×14 | 0 stick · 1 tray · 2 keys · 3 shibshib · 4 firecracker · 5 Noor burst · 6 sparks · 7 blue-eye ward · 8 coin · 9 noor orb · 10 shai glass · 11 broom · 12 frying pan |
| `crate.png` | 16×14 | 0 crate |
| `tank.png` | 24×30 | 0 rooftop water tank |
| `windows.png` | 8×11 | 0 dark · 1 warm light · 2 TV blue · 3 shutters |

Rules the game expects:
- **Characters face right.** The game mirrors them when they walk left.
- **The bottom-centre of the frame is where the feet stand.** Keep feet on the last 1–2 rows and centred.
- Use **transparent** pixels for the background, not white.
- `sheets.json` lists the same sizes. It's for you; the game itself reads sizes from `SPR_DEF` in the code.

## 3. Step by step: recolour Nour's jacket

1. Open `game/sprites/courier.png` in your editor.
2. Zoom in a lot (800% or more) and turn the grid on at **18×24** so you can see each frame.
3. Use the **bucket fill with "contiguous" off** (Aseprite: *Edit → Replace Color*; Photoshop: *Select → Color Range*). Swap the orange `#e8643a` for another colour, e.g. green `#3aa860`. Also swap its shade `#b0442a` and highlight `#ff9a5e`.
4. Save as PNG with the **same name**.
5. Refresh the game in the browser (F5). Nour has a new jacket in every frame.

## 4. Settings so it stays crisp

- **Aseprite / Piskel:** nothing to set. Export or save as `.png` at 100% scale (do **not** export at 2x or 4x).
- **Photoshop:**
  1. Open the PNG, then use *Image → Image Size* only if you are adding frames, with resample set to **Nearest Neighbor (hard edges)**.
  2. Draw with the **Pencil** tool (not the Brush), at size 1 px.
  3. Turn off anti-aliasing on the eraser and selections.
  4. Save with *File → Export → Export As → PNG*, transparency on, at 100%.
- The game draws each sprite pixel as a 2×2 block in a 960×540 view, so one PNG pixel is clearly visible.

## 5. Making a bigger change

- **More detail, same size:** just draw. The frame boxes must stay 18×24 and so on.
- **A different size or more frames:** you also need to change one line of code. Search `index.html` for `SPR_DEF` and update the `w`/`h` for that sheet. More frames also means updating the frame numbers in `drawCourier` or `drawEnemyBody`. Ask an AI with `AI_CONTEXT.md` to do this part if you're unsure.
- **Animation feel:** the run uses 6 frames. To make it smoother, ask an AI to change it to 8, then draw 8.

## 6. If a sprite is missing or broken

If a PNG can't be loaded (wrong name, deleted, or you opened `index.html` without its `sprites` folder), the game **doesn't crash**. It falls back to its older built-in vector drawing for that thing. So if a character suddenly looks different, check the file name and that it sits in `game/sprites/`.

## 7. Starting again

`tools/make_sprites.py` is the script that drew the default art. Running `python tools/make_sprites.py` regenerates every PNG, and it **overwrites your edits**. Copy your edited sprites somewhere safe first.

## 8. Ideas

- Give Nour a branded backpack instead of the teal delivery box. It's frames 0–15, the box on the left of the body.
- Draw a Ramadan-lantern variant of `lantern.png` in a different colour for Islamic Cairo.
- Paint your own window set from photos of real Cairo buildings. Reduce a photo to 8×11 and clean it up by hand.
