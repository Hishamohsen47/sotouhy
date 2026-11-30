# Beginner guide: how to keep building Sotouhy

This guide assumes **zero programming experience**. Follow it step by step.

---

## 1. What you actually have

The whole game is **one text file**: `game/index.html`. It contains three languages:
- **HTML** is the page skeleton: the canvas the game draws on, and the menus.
- **CSS** controls how the menus look.
- **JavaScript** is all the game logic, the graphics and the music.

There are no sound files: the music is composed by code while you play. The pixel art (characters, enemies, icons) is a handful of small PNG images in `game/sprites/`, which you can edit in any paint program. **See [SPRITES.md](SPRITES.md).** The whole game is under 200 KB.

## 2. Tools to install (free)

1. **A browser:** Chrome or Edge, which have the best controller support.
2. **A code editor:** [Visual Studio Code](https://code.visualstudio.com/). It's like Word, but for code.
   - It colours the code, finds text across the file (Ctrl+F) and jumps to a line (Ctrl+G).
3. *(Optional, for the automatic tests)* [Node.js LTS](https://nodejs.org/).

## 3. Your first change, in 5 minutes

Let's make the player start with more life.

1. Unzip the package somewhere, e.g. `Documents/sotouhy`.
2. Open the folder in VS Code (File → Open Folder).
3. Open `game/index.html`, press **Ctrl+F** and search for `P.max=100+`.
4. You'll find `P.max=100+25*ml('soles')`. Change the `100` to `150`.
5. Save (Ctrl+S). Then double-click `game/index.html` (or refresh the browser tab with F5).
6. Start a run: your life bar now shows 150. 🎉

Other easy, safe tweaks to try:

| What | Search for | Change |
|---|---|---|
| Jump height | `jv=-680` | a bigger negative number = higher jumps |
| Gravity | `1900` | lower = floatier |
| Weapon damage | `stick:{` | the numbers inside `dmg:[10,11,18]` |
| Workshop prices | `cost:[` | the numbers |
| District colours | `sky:['#` | any hex colour (use a colour picker website) |
| Shop signs in Arabic | `signs:[` | any Arabic words |
| Music speed | `bpm:` | beats per minute |
| Skill mana cost | `nova:{` | the `cost:35` number |
| An Arabic line | the English text | the second text inside `tr('English','عربي')` |

**Golden rule:** change **one thing**, save, test, then change the next. If something breaks, press **Ctrl+Z** in the editor to undo.

## 4. The two copies of the code

- `game/index.html` is the version you double-click to play. It has a standard web-page wrapper.
- `src/sotouhy.artifact.html` is the same code **without** the first 8 wrapper lines and the last 3 (`</body>`, `</html>` and a blank line). That is the form a claude.ai Artifact expects.

Work in `game/index.html`. Then run `npm run sync` (or `node tools/sync_artifact.js`), which copies the code into `src/sotouhy.artifact.html` without the wrapper. If you prefer to do it by hand, copy everything **between** the wrapper lines (from `<title>Sotouhy</title>` down to just before `</body>`).

## 4c. Drawing your own maze room (no coding needed)
Search `game/index.html` for `const ROOMS=[`. Each room is a little picture made of 18 lines of 32 characters: `#` is wall, `.` is air, `=` is a platform, `c` is a coin, `E` a walking afreet, `$` a chest spot (the full legend is in docs/TECHNICAL.md §3.12).
1. Copy a room of the same kind (`roof`, `in` or `under`), give it a new `id`, and change the picture.
2. Keep rows 12–15 open at the left and right edges (that's where doorways go) and keep the floor under columns 12–19 solid (that's where shafts go).
3. Give it a name in `ROOM_NAMES` (English and Masri), so the map can show it.
4. Run `npm run test:maze`. It tells you if a coin or exit can't be reached. Then `npm run test:levels`.

## 4a. Editing the pixel art
Open `game/sprites/*.png` in Aseprite, Piskel or Photoshop, keep the frame sizes, save, and refresh. Full walkthrough: [SPRITES.md](SPRITES.md).

## 4b. Editing the Arabic version
- Every line the player sees has two versions:
  - In the code: `tr('English text','النص المصري')`.
  - In the menus: a `data-ar="..."` attribute.
- To change the Egyptian Arabic wording, search for the English sentence and edit the Arabic next to it.
- Keep it **عامية مصرية** (how people talk in Cairo), not formal فصحى. That's the game's personality.
- To test it, press the **عربي** button. Press it again to go back to English.

## 5. When something breaks

1. In the browser, press **F12** and click the **Console** tab.
2. Red text is the error. It names the problem and the line number (e.g. `index.html:812`).
3. In VS Code, press Ctrl+G, type the line number and look at what you changed near there.
4. Common causes:
   - a missing `,` or `}`;
   - a misspelled name (JavaScript is case-sensitive: `P.max` ≠ `p.max`);
   - quotes that don't match.
5. Still stuck? Copy the red error and the lines around it and paste them to an AI (section 6).

## 6. Continue with another AI (Claude on another account, ChatGPT, Gemini…)

**The easy way now:** give the AI the repo link, https://github.com/Hishamohsen47/sotouhy. Coding agents (Claude Code, Codex, Cursor, Copilot, Gemini CLI) read `AGENTS.md` or `CLAUDE.md` on their own and follow the rules. They can open a pull request, which you review and merge on GitHub.

**For a chat AI with no repo access**, use the paste-in method below.

1. Open `AI_CONTEXT.md`, select all and copy it.
2. Start a new chat with the AI and paste it as your **first message**.
3. Then **attach or paste `game/index.html`** (or `src/sotouhy.artifact.html`).
   - The file is about 120 KB. Claude and Gemini accept it as an attachment.
   - In ChatGPT, attach it as a file rather than pasting it.
4. Ask for **one feature at a time**, for example:
   > "Add a new enemy: a possessed shisha that floats and blows smoke rings. Follow the enemy recipe in the docs. Give me the changes as search-and-replace blocks."
5. **Ask for search-and-replace edits**, not a whole new file. Rewriting the whole file is where AIs make mistakes or "forget" features.
6. Apply the edits, test (section 3), and if it works, **keep a backup copy** (e.g. `index_v5_shisha.html`).
7. Every few features, give the AI the latest file again so it isn't working from an old version.

**Tip for Claude.ai:** you can ask Claude to publish the game as an **Artifact**. That gives you a link to play it in the browser and share it.

## 7. Run the automatic tests (optional but powerful)

The tests use a robot that plays the game for you and checks nothing is broken.
```bash
cd path/to/sotouhy
npm install
npx playwright install chromium
npm test
```
- Every level line should say `deliver`, and every script should end with `no errors`.
- If you (or an AI) changed level generation, this is the fastest way to know every level can still be finished.

## 8. Share or publish the game

- **Send it to a friend:** zip the whole `game` folder (index.html **and** sprites) and send it. They unzip it and double-click `index.html`.
- **Free web hosting with your own link:**
  1. Go to [itch.io](https://itch.io), create a new project and pick "HTML".
  2. Zip the `game` folder and upload it. Tick "This file will be played in the browser".
  3. Set the viewport to 960×540.
- **It's already on GitHub Pages:** https://hishamohsen47.github.io/sotouhy/. Every push to `main` updates that link within a minute or two.
- Another free option is Netlify Drop (drag the `game` folder onto [app.netlify.com/drop](https://app.netlify.com/drop)).
- **Phone:** it already has touch controls. Open the hosted link on your phone.

## 9. Ideas for your own fork

- **Portfolio:** a finished, published browser game shows you can learn new tools and ship something. Put the link on your CV.
- **Your brand:** add a cosmetic backpack for Nour or a rooftop billboard with your own shop's name. It works as in-world advertising.
- **Data analytics:** the game already tracks kills, time per district and noor. Ask an AI to export run stats as CSV, then analyse which district kills players most in Power BI, Tableau or R.
- **Photography:** use your own photos of Cairo rooftops as reference when you ask the AI for new decor or districts.
