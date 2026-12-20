# Cabin Keeper

A cozy first-person winter-inn game: Three.js (r160) in one HTML file, packaged as an Electron app for Windows and macOS.

## Where things are
- `cabin-keeper/cabin-keeper.html`: the whole game (scene, systems, UI, audio). Large file: search it, don't read it whole.
- `cabin-keeper/assets/*.json`: 3D models as glTF JSON (cabin, items, furniture, people, cat), plus `music/` and `sfx/`.
- `cabin-keeper/blender/`: Blender build scripts (`build_cabin.py`, `build_items.py`, `build_furniture.py`, `build_models.py`) and `glb_to_json.js`.
- `cabin-keeper/desktop/`: the Electron wrapper. `tools/build-app.js` then `tools/package.mjs` build `dist/Cabin Keeper-win32-x64/Cabin Keeper.exe`.
- 1.0 system notes (tutorial, arms, notebook, porch, yard, snow, pond, fish, sky, sauna, decor and more): `cabin-keeper/NOTES.md`. Read the matching entry before changing a 1.0 system, and add new 1.0 notes there.
- 2.0 system notes (loading screen, town, car, first-person driving, hitchhiker, lookout bench, snowfall, driving feel, oncoming cars, car extras, road people, exe export): `godot/README.md`, "System notes". Add new 2.0 notes there.
- Godot 2.0 spike: `godot/` (Godot 4.7.2 exactly; setup, checks and layout in `godot/README.md`). Its town models come from `blender/build_town.py`; the cabin and people are copied in from `assets/*.json` by `godot/tools/sync_assets.mjs` (gitignored copies). Run `godot_console --headless --path godot -- --check` after changing it.

## Godot 2.0: go (Kevin and Christian agreed, 2026-12-04)
The spike passed (PRs #82 and #83: street, drivable wagon, road, inn yard, scene links, guests, usable inn interior). 2.0 is now being built in Godot. 1.0 stays Three.js until it ships.
- **Installing Godot (do this first, on Christian's machine):** `winget install GodotEngine.GodotEngine --version 4.7.2` (exactly 4.7.2, never newer). Then `node godot/tools/sync_assets.mjs` to copy the 1.0 models in, and `godot_console --path godot --headless --import` once. Verify: `godot_console --headless --path godot -- --check` must exit 0 and `-- --inn --check` too. Details in `godot/README.md`.
- **After Godot changes**, run the checks in the README and launch the game (`godot --path godot --debug -- --road`, `-- --inn`, or no flags) so the player can test it.
- **Phases (revised by Kevin, 2026-12-04: port all of 1.0 first, so the town starts from a working game, not square one):** (0) merge #82 then #83. (1) port plan (Opus, one session): list every 1.0 system in `cabin-keeper.html` (search it by section) and map each to Godot: `GameState` autoload, versioned JSON save, scene contract `arrive(from)` plus `GameState.travel`, the `Usable`/interactables pattern, and the UI (cream pixel font with soft dark glow, HUD, notebook, menus). Output: `godot/PORT.md` with the systems in port order, one PR each (written; follow it for phase 2). (2) port the mountain inn and every 1.0 mechanic and UI piece, one PR per session, playable after each (fire, guests and needs, cooking and the mini-games, notebook, quests, fish, decorating, shop, events, outside, sky and night, tutorial, audio). (3) the car and driving between the mountain inn and the road. (4) the town: food, upgrade and record stores, buying the town inn, reusing the ported systems. (5) polish and Steam export.
- **Models:** Sonnet for routine work; Opus for the design doc, cross-scene bugs, Steam and performance. One model per session. Start a fresh session after each PR.
- **Owners (Kevin's pick, 2026-12-04):** Christian = the town (food, upgrade and record stores, buying the town inn, its interior). Kevin = the 1.0 port (phase 2) and driving (phase 3). Christian starts the town in phase 4, once the port is in; until then he reviews the port PRs. `GameState` and the save format: Kevin writes them in phase 2, Christian reviews.
- **Port progress and handing over:** `godot/PORT_STATUS.md` lists every port PR, its branch and state, and how to resume one someone else started (draft PR with a Status section, `gh pr checkout`, fresh session). Read it before starting or continuing port work.
- **Town life (townsfolk, crowd, shop clerks; Kevin, 2026-12-12):** design approved, five PRs planned. `godot/TOWN_LIFE_STATUS.md` lists each PR, its branch, model and state, and how to resume. Read it before starting or continuing town-life work.
- **Rules:** small PRs, one owner per scene at a time, extend the `--check` harness for every feature, never touch `cabin-keeper.html` for 2.0 work.
- **Where the port stands, and how to carry on (Kevin, 2026-12-04).** If you are Christian's Claude, or anyone's Claude starting after a break or after tokens ran out: carry on with the port where it stopped. Don't start over or redo finished work.
  1. Port PRs 1-22 and the stack up to `claude/port-stack-9` were merged into `main` on 2026-12-05 (Kevin). Port work now branches from `main`. Read `godot/HANDOFF.md`, `godot/PORT_STATUS.md`, `godot/BUGS.md` and `godot/PARITY.md` for what is left.
  2. Left as of 2026-12-05: the unticked items in `godot/BUGS.md` and the open rows in `godot/PARITY.md` (parity playtest, PR 23), and finishing the HUD/panel restyle.
  3. To take over an unfinished PR: `gh pr checkout <n>`, read its Status section, finish what it lists as left, keep the Status current, push after every working step, and mark it ready when its two checks exit 0.
- **Checks: two per change, never four (Kevin, 2026-12-06).** After a Godot change run only two checks: the one for the scene the change touches (`--inn --check`, `--road --check` or `--title --check`) and one more that covers what it could break (`-- --check` if nothing else fits). Never run all four.
  4. Before your tokens run out: commit, push, and update the PR's Status section (done, left, how to run its check), so the next Claude can carry on.
  5. Port PRs can be built in parallel, one session per PR, each branched from the newest port branch, touching only its own system plus one-line hooks.
- **2.0 UI look: wood and paper (Kevin, 2026-12-20; replaces the 2026-12-04 "UI must look like 1.0's" rule):** hand-drawn pixel art to match the logo: cream paper panels framed in snowy logs, nailed plank buttons, headings on a signboard, a HUD that floats over the scene. Quality over quantity: it ships on Steam. Use `godot/ui/pixel_ui.gd` (`PixelUi`) and the art in `godot/tools/bake_ui_art.py`; no `StyleBoxFlat`, gradients or smooth icons in new UI. Silkscreen for titles, names, buttons, keys and numbers; Nunito for sentences. The menus are done; the HUD and the other panels still have the 1.0 look (`UiStyle`) until their PRs. Design: `docs/superpowers/specs/2026-12-20-pixel-ui-design.md`.

## Build and run
- Rebuild models: `blender.exe -b --factory-startup --python blender/build_items.py -- assets`, then `node blender/glb_to_json.js`.
  Scriptable Blender 5.3. Kevin's copy: the Steam install, `C:\Program Files (x86)\Steam\steamapps\common\Blender\blender.exe` (always; not the old portable copy). On another machine, find the local `blender.exe` and use that.
- Build the app: in `cabin-keeper/desktop`, run `node tools/build-app.js` then `node tools/package.mjs`.
- Zip for sharing: in `desktop/dist`, run `tar -a -c -f "Cabin Keeper-win32-x64.zip" "Cabin Keeper-win32-x64"` (Compress-Archive fails while the exe is open).
- Auto-share builds: if `desktop/tools/drive-drop.local.json` exists (gitignored, e.g. `{ "folder": "G:\\My Drive\\Cabin Keeper" }`), `package.mjs` ends by zipping the build and copying it there for Google Drive for Desktop to upload. Without that file it does nothing.
- Build the Mac app (on a Mac): in `cabin-keeper/desktop`, run `npm run package-mac` (builds the game, then packages it for this Mac; for Intel Macs add `-- --arch=x64`). It writes `dist/Cabin Keeper-darwin-<arch>/Cabin Keeper.app` and a zip beside it. It is signed ad hoc, not notarised, so on another Mac the first open is right-click the app → Open → Open (or `xattr -cr "Cabin Keeper.app"`). On macOS `main.js` sets a small app menu (no Reload / Close Window, so Cmd+R and Cmd+W can't end a night); Ctrl+Cmd+F toggles fullscreen.
- Test: launch the exe with `--remote-debugging-port=9333` and drive it over CDP.

## Working together
Two people build this game, each with their own Claude. The shared copy is the private GitHub repo (`origin`). GitHub accounts: `RuxanFN` (owner) and `CKS1129`.
- Start every session with `git pull` on `main`, so you have the other person's latest work.
- Never commit straight to `main`. Work on a branch, push it, and open a pull request. Merge only after the other person (or their Claude) has looked at it, unless the owner says otherwise.
- Keep pull requests small and merge them soon. `cabin-keeper.html` is one big file, so long-lived branches end in merge conflicts.
- Handing off mid-task (usage ran out, end of day): commit the work in progress to the branch, push it, and say in the PR description what is done and what is left.
- Anything the other person's Claude must know goes in this file. Personal Claude memory does not sync between machines.
- Never commit build output (`dist/`), `node_modules/`, save backups, or secrets.

## Roadmap
- **1.0 (now): the cabin.** Finish and polish the current game in Three.js + Electron. No engine change and no Godot work during 1.0 unless asked. Don't do big refactors of `cabin-keeper.html` (such as splitting it into modules), since 2.0 replaces it.
- **2.0 (later): in Godot**, aimed at Steam. A big inn, NPCs who arrive by car and walk in, and a town with shops (record store, food store, upgrade store).
- 2.0 story (Kevin, 2026-12-04): you inherit a small inn in the mountains (the 1.0 cabin), away from the town. Progress (coins) lets you buy a bigger inn in the town. Areas are separate scenes: `mountain_inn`, `mountain_road`, `town`. The keeper drives between them in their own car, a slow, forgiving, cozy drive (`VehicleBody3D`; the spike's `Town_car` wagon is the starting point). Fallback if driving isn't fun: the car follows the road by itself. Still open: what happens to the cabin after buying the town inn (keep, sell, or visit).
- Godot plan (the test started 2026-12-04 in `godot/`): start with a 1–2 week test (a street, a car that parks, an NPC walking into the inn, one shop) before the full move. Put it in a `godot/` folder in this repo, merged in small PRs, not a long-lived branch. Both people use the exact same Godot version. One owner per scene at a time, and keep scenes small (each shop, the inn, the street, each NPC its own scene). Ignore `.godot/`, commit `.import` files. Blender `.glb` models, mp3 audio and the pixel font carry over; game logic is rewritten in GDScript.

## Habits the player cares about
- Back up and restore the localStorage save `cabin-keeper-save-v1` around every test, then reload the page. Otherwise the running game autosaves test state.
- Mute audio in tests.
- After every feature, hunt for clipping and floating objects with close-up screenshots, and fix them before shipping.
- Send screenshot previews of visual changes.
- Keep everything cozy, low-poly and indie, and keep the UI consistent: in 1.0, cream pixel-font text with a soft dark glow, floating over the scene; in 2.0, the wood-and-paper pixel art above.
- Model new props properly in Blender. No placeholder shapes or flat PNG-looking decals.
- Order work as bugs first, then clarity, then polish.
