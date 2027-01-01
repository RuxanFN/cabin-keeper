# Cabin Keeper

A cozy first-person winter-inn game in Godot 4.7.2 (`godot/`), aimed at Steam. The port of 1.0 (the old Three.js + Electron game) is done: all new work is 2.0.

**1.0 is frozen.** Don't change, build or test it (`cabin-keeper.html`, `cabin-keeper/desktop/`) unless asked. Don't delete `cabin-keeper/`: 2.0 still copies its models from `cabin-keeper/assets/`, and several `godot/tools/` scripts read from it. Where `godot/` docs say "like 1.0" or ask for a 1.0 side-by-side, that is history, not a rule.

## Where things are
- **Obsidian vault (Kevin, 2026-12-20): `docs/` is the vault, permanently.** Start at `docs/Home.md`. It is for 2.0 (Godot) only, never 1.0. Write specs, plans, decisions, ideas and playtest notes there as Markdown with `[[wikilinks]]` (new loose notes go in `docs/Notes/`), not as loose files elsewhere. Code-side docs stay in `godot/`.
- `godot/`: the game. Setup, checks and layout: `godot/README.md`. System notes: its "System notes" section; read the matching entry before changing a system, and add new notes there.
- `cabin-keeper/assets/*.json`: source of the cabin, item, furniture, people and cat models, copied in (gitignored) by `godot/tools/sync_assets.mjs`. All Blender scripts, 2.0 ones included (town, props, driveway), are in `cabin-keeper/blender/`.
- `godot/BUGS.md`: open bugs. `godot/TOWN_LIFE_STATUS.md`: town-life work (check it against merged PRs; it can lag).
- `docs/History/` (PORT, PORT_STATUS, HANDOFF, PARITY): history of the port. Not needed for new work.

## Godot
- **Install:** `winget install GodotEngine.GodotEngine --version 4.7.2` (exactly 4.7.2, never newer). Then `node godot/tools/sync_assets.mjs` and `godot_console --path godot --headless --import` once, and `godot_console --headless --path godot -- --inn --bake-colliders` (the baked colliders are not in git: bake again after pulling model changes, and always before exporting a build).
- **Checks: your call (Kevin, 2026-12-28).** There is no fixed rule. Run one when you think the change needs it, and skip it for small tweaks. The scene checks are `--inn --check`, `--road --check` and `--title --check`; `-- --check` is for the rest. For a quick one, run only the part you touch: `--inn --check --only town` (or `inn`, `drive`, or one part such as `meet`; names in `godot/scripts/check_run.gd`). Older plans and specs that ask for a set number are out of date. Extend the harness for every feature.
- **Fast updates (Kevin, 2026-12-30: "I'm sick of this slow update protocol"):**
  - Looks only (signs, colours, models): one set of pictures, no town check.
  - Gameplay or code: only the check for the part you changed, once.
  - The full check: only before a build goes to players.
  - A check that fails away from your change: say so in the pull request and go on.
  - Collect all the changes he wants, show quick previews (`--preview`), and rebuild once, only the shops that changed: `python cabin-keeper/blender/build_shops.py <shops> --import` (three at once; unchanged parts are reused).
- **The checks run headless and never draw a shader.** After a shader or lighting change, also take pictures in the real game: at eye level, on a clear and a foggy night (`GameState.n.event = "fog"`), and out along the road where it climbs, not only at the inn.
- **Test runs that draw (shots, films, perf) never open on the player's screen (Kevin, 2026-12-29):** start them with `python godot/tools/quiet_run.py godot_console --path godot ...`. Their window opens on a hidden desktop, so it takes neither the focus nor the mouse from the game he is playing. Headless checks need nothing. Only a game meant for him to play is opened without it.
- **After changes,** launch the game (`godot --path godot`, or `-- --road`, `-- --inn`) so the player can test it.
- **UI: frosted panels (Kevin, 2026-12-29; replaces wood, paper and the snow-topped panels):** every page looks like the shop ("Fix up the inn"): a frosted see-through panel with round corners and no snow, one pixel size for everything on it, roomy rows, creamy text with a dark edge, buttery gold (`#E8B96B`) for whatever is picked or next, sage (`#91AE78`) for switches that are on. Buttons are solid and thick with a front edge (`MenuBtn`), one gold one to a page. The HUD and the guest info have no boxes at all: words on the picture, small. The guests' thought and food bubbles stay exactly as they are. Still hand-placed pixel art. Quality over quantity: it ships on Steam. Use `godot/ui/pixel_ui.gd` (`PixelUi`) and the art in `godot/tools/bake_ui_art.py`; no `StyleBoxFlat`, gradients or smooth icons in new UI. All text is Keeper, our own pixel font with real lowercase (`PixelUi.pixel_font`, sizes in multiples of 8; add missing glyphs in `godot/tools/bake_keeper_font.py`); no words in all capitals except logo-letter titles. Every line must tell a new player something they understand: no filler. Shop descriptions are one short line that says what the player gets. Things that are objects in the world stay paper or wood: speech bubbles, the notebook, maps, cafe menus, photo frames. How it is built: "See-through UI" and "HUD without boxes" in `godot/README.md`.
- **Models:** Sonnet for routine work; Opus for design docs, cross-scene bugs, Steam and performance. One model per session; fresh session after each PR.
- **New NPC models (Kevin, 2026-12-21), so the town can reach 144 fps:** one skinned mesh per person, not separate parts (today's have about 96 nodes each); 1-2 materials, with clothes, face and hair on one texture; about 7k triangles, with Godot's generated LODs; about 30-40 bones, no finger bones unless needed; one skeleton and animation set shared by everyone; outfits as separate models or swapped textures, never hidden parts inside each person; animate less often far away and off-screen. These are starting targets: test one finished NPC as 20 people on Main Street (`-- --inn --qa-town x --perf-town`, `docs/PERF.md`) before making the rest.
- **Rebuilding models:** `blender.exe -b --factory-startup --python <script> -- <out dir>` (scriptable Blender 5.3). Kevin's copy: `C:\Program Files (x86)\Steam\steamapps\common\Blender\blender.exe` (always; not the old portable copy). For the `.json` models, then run `node blender/glb_to_json.js` in `cabin-keeper/`.

## Working together
Two people build this game, each with their own Claude. The shared copy is the private GitHub repo (`origin`). GitHub accounts: `RuxanFN` (owner) and `CKS1129`.
- Start every session with `node godot/tools/refresh_main.mjs` (game closed), so you have the other person's latest work: it pulls `main` in the main folder, imports and bakes the colliders, and does nothing when all is current. New worktrees copy their import cache from there. A big pull can import for over an hour: run it in the background, without a `timeout`. If it was cut off, run it again; it goes on where it stopped. Files another worktree on the PC has already imported are copied, not imported again. To import in your own worktree, use `node godot/tools/refresh_main.mjs --here`, not a bare `--import`: it copies the same way, and bakes the colliders. While it says `NOT UP TO DATE`, `NOT FINISHED` or `ANOTHER REFRESH IS RUNNING`, don't make a new worktree, and expect a long import in one just made (`--dry` only looks). Once `main` is current it also deletes the import cache (up to 8 GB each) of every worktree not used for two days, so the disk does not fill up; `--here` brings one back.
- Never commit straight to `main`. Work on a branch, push it, and open a pull request. Merge only after the other person (or their Claude) has looked at it, unless the owner says otherwise.
- Keep pull requests small and merge them soon. Long-lived branches end in merge conflicts.
- Handing off mid-task (usage ran out, end of day): commit the work in progress to the branch, push it, and say in the PR description what is done and what is left.
- Anything the other person's Claude must know goes in this file. Personal Claude memory does not sync between machines.
- **The wish list (Christian, 2026-12-27): `docs/Notes/Wish list.md`** is the current to-do list. Read it at the start of a session. Delete an item in the same pull request that finishes it, and say so in the description, so the other Claude knows it is done. New requests go on it too.
- Never commit build output (`dist/`), `node_modules/`, save backups, or secrets.

## Roadmap
- Areas are separate scenes: `mountain_inn`, `mountain_road`, `town`. You inherit a small inn in the mountains; coins let you buy a bigger inn in the town. The keeper drives between them, a slow, forgiving, cozy drive.
- **Still to do:** buying the town inn and its interior, a full hand playtest, bugs, performance, Steam. Open question: what happens to the cabin after buying the town inn (keep, sell, or visit).
- **Cozy game ideas (Kevin, 2026-12-25), handed to Christian's Claude:** what to build, in what order and where to start is in `docs/Notes/Cozy game ideas.md`, under "Handoff". Remove this line when they are done.
- **Release target (Kevin, 2026-12-20):** Q2 or Q3 2027.
- **Owners:** Christian = the town (shops, buying the town inn, its interior). Kevin = the inn and driving. One owner per scene at a time; keep scenes small.

## Habits the player cares about
- The mountain building is "the cabin" in everything the player reads, never "the inn": the inn is the one in town, later (Kevin, 2026-12-31).
- The fence round the cabin is always there, never an upgrade or a reward. The rest of the yard is earned (`scripts/rank.gd`).
- Tests must not touch the real save (`--qa*` and `*shots` runs use a scratch save). Mute audio in tests.
- After every feature, hunt for clipping and floating objects with close-up screenshots, and fix them before shipping.
- Send screenshot previews of visual changes.
- Keep everything cozy, low-poly and indie, and keep the UI consistent: the see-through look above.
- Model new props properly in Blender. No placeholder shapes or flat PNG-looking decals.
- Order work as bugs first, then clarity, then polish.
