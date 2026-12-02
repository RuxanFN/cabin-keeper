# Cabin Keeper

A cozy first-person winter-inn game: Three.js (r160) in one HTML file, packaged as an Electron app for Windows and macOS.

## Where things are
- `cabin-keeper/cabin-keeper.html`: the whole game (scene, systems, UI, audio). Large file: search it, don't read it whole.
- `cabin-keeper/assets/*.json`: 3D models as glTF JSON (cabin, items, furniture, people, cat), plus `music/` and `sfx/`.
- `cabin-keeper/blender/`: Blender build scripts (`build_cabin.py`, `build_items.py`, `build_furniture.py`, `build_models.py`) and `glb_to_json.js`.
- `cabin-keeper/desktop/`: the Electron wrapper. `tools/build-app.js` then `tools/package.mjs` build `dist/Cabin Keeper-win32-x64/Cabin Keeper.exe`.
- Tutorial: `TUT` in the "Tutorial" section of `cabin-keeper.html`. It shows on a card at the bottom centre of the screen (`renderTutCard`), with an arrow at the screen edge when the target is off screen. Each step checks a real game action. Later lessons are in `LESSONS`, and guest wishes are in `wishSteps`. When you add a mechanic, add a lesson there and a card in `GUIDE`, the pause menu's guide page. The floating amber marker is the Blender model `Item_marker`.
- First-person arms (`Item_arm_{f,m}_{grip,flat}` in items.glb) are built by `blender/keeper_arms.py`, which `build_items.py` runs. Mittens only, never fingers. The game finds the mitten mesh by its name ending in `Mitt`, and the arm frame (fingers +Y, back of hand +Z, handle along X through the fist) must stay as it is. Hold sizes and positions are `HANDS`/`SEATS_FP` in `cabin-keeper.html`. Tools that move (axe, rod) use `gripFrame`/`followGrip`: the thumb points toward the head and the forearm is re-aimed at the shoulder every frame, so animate the tool's pivot (`AXE_POSE`, `poseRod`), never the arm.
- Notebook (J): the keeper's journal replaces the old on-screen job list and the top-middle pop-ups. Model: `blender/build_notebook.py` → `assets/notebook.json` (pages `NbPageL/R` and `NbLabel` are UV-mapped; the game draws them with canvases). Code: "The keeper's notebook" section in `cabin-keeper.html` (`nbEntries` reads `N.chores`, the challenge and guest needs; `toast()` now writes into the notebook's notes). Paper tabs along the top (`NbTab0..3`, Blender) split it into Jobs, Recipes, Notes and the Logbook (every character, unlocked on first meeting, saved in `G.logbook`); `nbBookPages()` lists the pages, and `nbGo` turns them with a bent sheet mesh (`nbBend`). The top-left `#chores` list keeps only the survival warnings, as one row of 20px pixel icons with no text (`fireout`, `hz_*` sprites, red pulse when urgent). The notebook never decides a job is done: jobs the game marked done tick themselves off while the notebook is in view (`N.nbTicks`). The hands never move while a page turns, and the turning sheet is the full page (`NB_SHEET = 1`): Kevin prefers it brushing the thumbs to a cut-off page. Page layout: every line of writing sits on a ruled line (`nbRule(row)`, `NB_ROWS`), in four sizes (`NB_FS`: page title, heading, body, pencil aside); canvases are drawn at `NB_RES`x. The notebook has its own mitten pose, `Item_arm_{f,m}_book` (`mitt_book` in `blender/keeper_arms.py`): palm on the book's edge, thumb hooked over the front margin. Its placement (`at` and `NB_GRIP_IN` in `nbBuild`) was checked so no vertex enters the page block; re-check that if you move the book, change the margins (`nbMargins`, which keep the thumbs off the writing) or resize the arms.
- Porch visitors ("Porch visitors" section, `PORCH_KINDS`): a polar bear (fish), a reindeer or rare Rudolph (carrot) and the Yeti (a bowl) wait at the foot of the porch steps and never come inside. The animals are `Animal_polarbear`/`Animal_reindeer` in extras (pivots Body, Head, LegFL/FR/BL/BR; Blender suffixes the reindeer's as `Body001` and so on, and `makeAnimal` matches both). The Yeti is `outdoor:true` in `SPECIALS`, so he is never picked as a seated guest.
- Porta-potties (`POTTY_AT`, model `Prop_portapotty`): outside, backs to the cabin's left wall by the front corner, the second one is upgrade `potty2`. Guests walk out the front door (`pottyStep` opens and shuts it) and round the porch. Dirty after `POTTY_DIRTY` uses (`G.potty`).
- Unique residents talk in subtitle conversations, not bubbles ("Conversations with the unique residents" section): `CONVO`, `convoStart(g, script, done)`, `#convo` overlay. Script steps: `'(mood) text'`, `{ you:'...' }`, `{ ask:[[reply, [steps]], ...] }`. `advanceDialog` hands off to `convoAdvance` while one is on; 1-3 or W/S then E pick a reply. Ordinary travelers keep their old bubble lines.
- Questlines (`QUESTS`, three steps per unique resident; Saga shares Sven's): saved in `G.quests[key] = { s, st:'new'|'active'|'ready'|'wait'|'done', prog, night }`. Game actions call `questEvent(type, info)` (bowl, chop, cocoa, cookie, blanket, need, wipe, fish, pet, crate, porch, clear). `questTalk` runs the greeting conversation (new step, hand-in, reminder or `SMALL_TALK`). "!"/"?" sprites over heads. A finished line sets `G.friends[key]` (+.5 stars on their stays). Residents with a step pending visit more often (`questPull`). Notebook tab 4 is Quests (`questPages`, `nbDrawQuests`); tab 5 (Fish) stays hidden until it has pages.
- Faces and body language: `EXPR` presets, `emote(g, kind, secs)`, `moodOf`, `liveFace`, `bodyLanguage`. Hook new reactions with `emote`.
- The mail carrier only delivers ordered crates (`MAIL`, `G.crateOrder`); he is never a guest. Regular residents with costumes: `REGULAR_CHARS` (detective, hockey, farmer).
- Cheats (`#adminScreen`): "Frost the windows" (`cheatFrost`) and a Visitor list with Spawn (`cheatSpawn`, anyone in the logbook roster plus the porch animals).
- Falling snow ("Particles" section): one Points object in three layers (`SNOW_L`: near flakes that travel with the camera outdoors, mid yard, far ring), four flake shapes in `tex.flakes`. `updateSnowfall` sets density per layer from `storm()`, the night's event and the Snowfall setting (`settings.snow`), and the wind in `SNOWWIND`. The yard has a thin visual snow blanket over the ground (`yardGround`); footprints are one `InstancedMesh` that raycasts onto it.
- Porch and path snow is saved per point in `G.snow` at the end of each night. The next night starts with that snow, and snow keeps falling at the usual rate. A blizzard buries the porch and path again.

## Build and run
- Rebuild models: `blender.exe -b --factory-startup --python blender/build_items.py -- assets`, then `node blender/glb_to_json.js`.
  Scriptable Blender 5.3. Kevin's copy: `C:\Users\Kevin\AppData\Local\Programs\Blender\blender-5.3.0-windows-x64\blender.exe`. On another machine, find the local `blender.exe` and use that.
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
- Godot plan: start with a 1–2 week test (a street, a car that parks, an NPC walking into the inn, one shop) before the full move. Put it in a `godot/` folder in this repo, merged in small PRs, not a long-lived branch. Both people use the exact same Godot version. One owner per scene at a time, and keep scenes small (each shop, the inn, the street, each NPC its own scene). Ignore `.godot/`, commit `.import` files. Blender `.glb` models, mp3 audio and the pixel font carry over; game logic is rewritten in GDScript.

## Habits the player cares about
- Back up and restore the localStorage save `cabin-keeper-save-v1` around every test, then reload the page. Otherwise the running game autosaves test state.
- Mute audio in tests.
- After every feature, hunt for clipping and floating objects with close-up screenshots, and fix them before shipping.
- Send screenshot previews of visual changes.
- Keep everything cozy, low-poly and indie, and keep the UI consistent: cream pixel-font text with a soft dark glow, floating over the scene.
- Model new props properly in Blender. No placeholder shapes or flat PNG-looking decals.
- Order work as bugs first, then clarity, then polish.
