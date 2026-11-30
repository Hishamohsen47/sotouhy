# How to put Sotouhy 0.7.0 (the Godot version) on itch.io

Step by step for a first upload. It takes about 20 minutes.

## What's in the release folder
| File | What it is | Where it goes on itch.io |
|---|---|---|
| `sotouhy-0.7.0-web.zip` | The game for the browser (`index.html` at the top level of the zip) | Uploads, ticked **This file will be played in the browser** |
| `sotouhy-0.7.0-windows.zip` | `Sotouhy.exe` (the whole game in one file) plus a README | Uploads, platform **Windows** |
| `sotouhy-0.7.0-linux.zip` | `Sotouhy.x86_64` plus a README (also runs on the Steam Deck) | Uploads, platform **Linux** |
| `cover-630x500.png` | The cover image (`cover-1260x1000.png` is a sharper copy; either works) | Cover image |
| `screenshots/` | 6 screenshots at 1920×1080 | Screenshots |
| `STORE_PAGE.md` | Title, tagline, tags and the description in English and Masri | The text boxes |
| `sotouhy-0.7.0-source.zip` | The full project source and handover docs | **Don't upload it.** Keep it as a backup. GitHub already has everything |

**Don't unzip the game zips.** Upload them exactly as they are.

## 1. Make the page
1. Sign in at itch.io. If you don't have an account yet, making one is free.
2. Click your profile picture (top right), then **Upload new project**.
3. **Title:** `Sotouhy (سطوحي)`. The project URL fills itself in, for example `yourname.itch.io/sotouhy`.
4. **Short description or tagline:** paste the English tagline from STORE_PAGE.md.
5. **Classification:** Games.
6. **Kind of project:** **HTML**. This makes the web build playable on the page. The Windows and Linux zips still appear as downloads under it.
7. **Release status:** In development.
8. **Pricing:** choose **No payments**, or **$0 or donate** if you want tips. Getting paid on itch.io needs a payout account (PayPal or Payoneer) and a tax form. You can switch to a paid price later.

## 2. Upload the three game files
Under **Uploads**, click **Upload files** once for each zip.
1. `sotouhy-0.7.0-web.zip`: when the upload finishes, tick **This file will be played in the browser**.
2. `sotouhy-0.7.0-windows.zip`: tick the **Windows** icon under the file.
3. `sotouhy-0.7.0-linux.zip`: tick the **Linux** icon.
4. Optional: click the pencil next to each file to give it a display name, for example "Sotouhy 0.7.0 for Windows".

## 3. Embed options (how the browser version sits on the page)
1. **Viewport dimensions:** **960 × 540**.
2. Tick **Fullscreen button**.
3. **SharedArrayBuffer support:** leave it **off**. This build doesn't need it, because threads are turned off on purpose so it runs everywhere.
4. **Mobile friendly:** leave it **off** for now. The game has touch buttons, but nobody has tried the browser version on a phone yet. Turn it on after you've tested it on yours.
5. Leave **Automatically start on page load** off. Players click "Run game", which also lets the browser start the sound.
6. Leave **Enable scrollbars** off.

## 4. Store page text and art
1. **Description:** paste the English description from STORE_PAGE.md, then a line, then the Masri one. If the controls tables look messy in the itch editor, paste them as a plain list.
2. **Genre:** Action. **Tags:** add the 10 tags from STORE_PAGE.md.
3. **Made with:** Godot. **Inputs:** Keyboard, Xbox controller, PlayStation controller. **Languages:** English, Arabic. **Accessibility:** Subtitles.
4. **Cover image:** upload `cover-630x500.png`.
5. **Screenshots:** upload all 6. Drag `01-downtown-sunset` to the front.
6. **Community:** turn on **Comments** so players can tell you what they think.

## 5. Check it, then publish
1. Leave **Visibility** on **Draft** and click **Save & view page**.
2. Click **Run game**. The first load downloads about 22 MB, so give it a few seconds. You should see the title screen with "v0.7.0" at the bottom. Start a run, press fullscreen, and try a controller if you have one.
3. Download the Windows zip from your own page, unzip it and run `Sotouhy.exe` once.
4. If everything works, go back to **Edit game**, set Visibility to **Public**, and save.

## If something goes wrong
- **Grey or black box instead of the game:** make sure you ticked "played in the browser" on the **web** zip, not on the Windows one.
- **"Windows protected your PC":** this is normal for a game that isn't code-signed. Click **More info**, then **Run anyway**. The store text tells players the same thing.
- **No sound in the browser:** click inside the game once. Browsers block sound until the player clicks.
- **The Linux file won't start:** in a terminal, run `chmod +x Sotouhy.x86_64`.
- **Saves:** on Windows they live in `%APPDATA%\Godot\app_userdata\Sotouhy`. In the browser they live in that browser's storage for itch.io.

## Making the next version (0.7.1, 0.8.0 and so on)
1. Raise the version in three places: `godot/project.godot` (`config/version`) and, in `godot/export_presets.cfg`, the Windows `file_version`/`product_version` and the Android `version/name` and `version/code` (code goes up by 1 each release).
2. In Godot, go to Project → Export and export Windows, Linux and Web into `build/`. The steps are in `docs/GODOT_PORT.md` §9.
3. Zip them the same way and name them with the new version.
4. On itch.io, open **Edit game**, upload the new zips (tick the same boxes) and delete the old ones, or use **butler** if you want this to be automatic later.
5. Add a short **devlog** post on itch.io with what changed. Players who follow the game get notified.
