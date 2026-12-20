# Porting Cabin Keeper 1.0 to Godot

Phase 2 of the 2.0 plan (see `CLAUDE.md`): bring the whole 1.0 game, the mountain inn with every mechanic and all of its UI, into
Godot 4.7.2, so that driving (phase 3) and the town (phase 4) are built on a working game instead of from scratch.

1.0 lives in `cabin-keeper/cabin-keeper.html` (15k lines, 1.3 MB). Search it, don't read it whole. Its big sections:
Renderer (878), Low-poly toolkit (1000), The cabin (1267), First-person hands (2713), Lights (4388), Particles (4507),
Characters (4954), Travelers + story (6118), The inn: recipes, guests, upgrades (6209), Game state (9973), Audio (10053),
Player & input (10448), Interaction (10665), The pond (11273), Conversations (12242), Night flow (12731), HUD (12958),
Main loop (14420), Screens (14686). The root `CLAUDE.md` names the smaller sections and their functions.

## Ground rules
- **Port, don't redesign.** Same numbers, same rules, same lines of dialogue. Keep the 1.0 names for data tables
  (`RECIPES`, `UPGRADES`, `EVENTS`, `QUESTS`...) so either game can be searched for the other. Balance changes wait for
  phase 4, when the town inn's price is set.
- **Data stays data.** The big 1.0 tables (recipes, upgrades, guests, lines, quests, fish, lessons, decor) are copied into
  `godot/data/*.gd` as `const` dictionaries, by hand or with a small script, not rewritten as code.
- **The game is playable after every PR.** Each PR adds to `--check` (headless, exits 0 or 1) and to the README.
- **Models come from Blender, as now.** The 1.0 glTF JSONs are synced in by `tools/sync_assets.mjs`. Procedural
  three.js shapes that never got a Blender model get one (new `build_*.py` or an addition to an old one), not a CSG stand-in.
- **Never touch `cabin-keeper.html`.** 1.0 still ships on its own.
- One owner per scene at a time. Kevin writes phase 2; Christian reviews each PR. Fresh session after each PR.

## Foundations (decided here)

### GameState and the save
1.0 keeps two objects: `G` (saved: the whole run) and `N` (this night only, rebuilt by `freshNight()`).
Godot keeps the same split, because nearly every 1.0 function reads one of them:
- `GameState.g`: a `Dictionary` with the same keys as 1.0's `G` (`night`, `coins`, `up`, `recipe`, `quests`, `friends`,
  `logbook`, `fishBag`, `decor`, `snow`, `tutDone`, `learned`... about 65 keys; `grep -o "G\.[a-zA-Z]*"` lists them).
  A Dictionary, not typed fields, so new keys need no save migration and ported code reads like the original.
  `fresh_game()` returns the 1.0 defaults.
- `GameState.n`: the night's state, built by `fresh_night()` from 1.0's `freshNight()`. Never saved (1.0 doesn't either,
  except what `endNight` copies into `G`).
- Save: `user://save.json` = `{ "version": 1, "g": {...} }`. `load_game()` merges into `fresh_game()` like 1.0's
  `Object.assign(freshGame(), s)`, then runs `MIGRATIONS[version..]` (empty for now). Written at the same moments as 1.0
  (morning, purchases, quitting to title), through a temp file and rename so a crash can't leave half a save.
- Settings: `user://settings.cfg` (`ConfigFile`), same keys as 1.0 `settings` (`music`, `amb`, `sfx`, `sens`, `fov`,
  `bob`, `snow`).
- **1.0 saves are not imported.** They sit in Electron's localStorage (LevelDB), which Godot can't read without a helper,
  and 2.0 starts a new story anyway. If players ask, a later PR can add an "export save" button to 1.0 and an import here.
- The spike's `coins`/`bought` fields move into `g` (`coins`, `up`).

### Scenes and travel
- Areas: `mountain_inn` (cabin inside, porch, yard, pond, sauna: one scene, as in 1.0), `mountain_road`, `town` and
  each shop later. Each area's root script has `arrive(from: String)`, which places the keeper (and the car, phase 3).
- `GameState.travel(scene, from)` already exists (fade, change, fade). It stays the only way between areas. Systems that
  must keep running while you're away (the fire burning down, the night clock) live on `GameState`, not in the scene.
- Inside `mountain_inn`, each 1.0 system is its own child node with its own script (`fire.gd`, `guests.gd`, `cooking.gd`,
  `pond.gd`...), wired by signals and by reading `GameState.n`, like the 1.0 globals. No system reaches into another's
  children.

### Interactables
`Usable` (`scripts/usable.gd`) is the pattern for everything E touches: `radius`, `label` callable for the prompt
(1.0's `HOVER` text), `used` signal. 1.0 picks the target by look ray (`Interaction` section); add a look-ray pick to
`player.gd` (closest `Usable` whose collider the centre ray hits, then nearest in range as now), so the hearth, a mug and
a guest's head can sit close together. Held items (1.0's `heldKey()`, hotbar of axe/rod/shovel/lantern) are a
`Hands` node on the player.

### First-person hands
The mitten arms (`Item_arm_{f,m}_{grip,flat,book}`) import as is. `HANDS`/`SEATS_FP` positions copy over;
`gripFrame`/`followGrip` (tool pivot animates, forearm re-aimed at the shoulder each frame) becomes a small IK helper in
`hands.gd`. Keep the arm frame from `CLAUDE.md`.

### UI
- One `Theme` (`ui/theme.tres`) plus `ui/ui_style.gd`: Silkscreen and Nunito, cream text, the soft dark glow as a font
  outline + shadow, no boxes (see "UI parity" below). The
  spike's `hud.gd` already has the look; move it into the theme.
- 2D UI is `Control` scenes in `ui/`: HUD (`#chores` warning icons, clock, coins, prompt), tutorial card + edge arrow,
  conversation subtitles (`#convo`), speech/wish bubbles over heads (`Sprite3D` with a `SubViewport` per guest, or one
  shared atlas), mini-game pads, title, pause and guide (`GUIDE`), settings, morning tally, decorate panel, cheats.
- Pixel icons (`ICONS`, `NEED_PX`, `DISH_PX`, `MG_ICONS`, the `PXS` sprite sheet) are drawn by code in 1.0. Bake them
  once to PNGs with a small headless-browser script (`tools/bake_px.mjs`, run against 1.0) instead of porting the drawing.
- The notebook stays a 3D book in the hands. Its pages are `SubViewport`s rendering `Control` pages onto `NbPageL/R`
  (1.0 drew canvases); the bent-sheet turn (`nbBend`) becomes a vertex shader on the page mesh.

#### UI parity (Kevin, 2026-12-04: the UI must look like 1.0's)
**Replaced 2026-12-20** by the wood-and-paper pixel UI (`docs/superpowers/specs/2026-12-20-pixel-ui-design.md`, `ui/pixel_ui.gd`).
The notes below describe the panels that still have the old look.

Every PR that ports a panel matches 1.0's CSS, not a description of it:
- Read that panel's CSS and markup in `cabin-keeper.html` (search its class or id, e.g. `.convo`, `#cvWho`) and copy the
  numbers: font, px size, weight, colour, letter-spacing, line-height, padding, gaps, position, width (CSS widths are
  content-box: add the padding), animations. Name the CSS rule in a comment next to the Godot code.
- Fonts: 1.0 uses TWO. `--f-pixel` Silkscreen (titles, names, keys, hints) and `--f-ui` Nunito, mostly weight 800 (body
  text, lines, replies, notes). Both are in `assets/fonts/` (Nunito 700/800, normal and italic). Never set body text in
  Silkscreen.
- Use `ui/ui_style.gd` (`UiStyle`): `label(font, size, colour, letter_spacing_em)`, `glow()` for `text-shadow: var(--glow)`,
  `backdrop()` for the soft dark pool behind floating text, the palette constants. Add to it rather than restyling per panel.
- Side-by-side check before the PR is ready: render the 1.0 panel's CSS and markup at 1280x720 in headless Chrome
  (`chrome --headless=new --screenshot --window-size=1280,720 ref.html`, fonts from
  `cabin-keeper/desktop/node_modules/@fontsource`) and take the same Godot screenshot; fix every difference in size,
  position, wrap and colour. Put both images in the PR. Known, accepted gaps: Godot has no blurred text shadow, so the
  glow is a little crisper.

### Shaders
1.0's look depends on hand-written shaders: snow (`snowShader`, window light on snow), the sky dome (`SKY_KEYS`, stars,
moon phase), ice (`iceMaterial`), water (`WATER_MAT`), decor patterns (`decorShader`), frost on windows. Each becomes a
`.gdshader` in `shaders/`, ported in the PR of the system that owns it. GLSL ports almost line for line.

### Audio
- Music (`assets/music/*.mp3`), the fireplace loop and the 124 voice clips (`assets/voice/`) copy straight over.
- Most 1.0 sound effects are synthesised live with WebAudio (`SFX`, about 36 oscillator/filter graphs: steps, chops,
  bubbles, ticks, chimes, the clock strike). Godot has no such graph. Record each one to a `.ogg` from 1.0 with an
  `OfflineAudioContext` script (`tools/bake_sfx.mjs`, a few variations each) and play them with random pitch.
- Buses: Master, Music, Ambience, SFX, Voice (1.0's sliders). Volume 0 is silent (PR #81).

### What doesn't carry over
| 1.0 | 2.0 |
|---|---|
| Electron wrapper, `desktop/` packaging | Godot export presets (Windows, macOS; Steam in phase 5) |
| CDP tests (`--remote-debugging-port`) | `--check` headless runs, one per feature |
| `playtest-bot.js` | a GDScript bot behind `--bot` (late, optional) |
| `localStorage` save and settings | `user://save.json`, `user://settings.cfg` |
| `kc-splash.js` | a `splash` scene (same timing, click skips) |
| `intro.js` pixel-art opening | an `intro` scene; the pixel scenes become baked PNG frames |
| `menu-music.js` | title scene plays the menu track |
| procedural three.js meshes with no Blender model | Blender models (see ground rules) |

## Port order
One PR each, in this order. Each line: what, 1.0 anchors, `--check` addition, model.

**A. Foundations**
1. **GameState, save, settings.** `G`/`N`/`freshGame`/`freshNight`/`saveGame`/`settings` (9973). Save round-trip,
   version field, settings file. *Opus* (Christian reviews closely: everything builds on it).
2. **The cabin and its furniture, full.** Swap the spike's partial inn for everything `dressCabin` places (7823): all
   furniture, decor, windows with frost, curtains, string lights, tree, clock, peg rail, pantry, woodpile, chopping block.
   Static colliders at import. Check: keeper walks every room, no Usable unreachable. *Sonnet*
3. **Player, hands, interaction, UI theme, HUD shell.** Look-ray `Usable` pick, crouch, sit/stand ease
   (`camBlendStart`), held items and hotbar, mitten arms (`HANDS`), theme, HUD clock/coins/prompt, pause menu with
   settings. Check: pick-up/put-down of the axe and shovel. *Opus*
4. **Night clock, sky, lights.** Afternoon then night (`N.day`, `skyHour`, `dayStart`), `skyDome` shader, moon and stars,
   `updateSky`, firelight, window light, the clock striking (`nightHours`). Check: a night runs 20 to 30 at
   `time_scale` and dawn comes. *Sonnet*

**B. The core night loop**
5. **Fire, wood, warmth.** Hearth fuel and heat (`N.fire`, `N.cabin`, `N.body`), wood basket, woodpile, drafts and the
   door, chopping (axe mini-game with `AXE_POSE`, `FELL`, yard trees `CHOP_SPOTS`), the shovel and porch/path snow
   (`G.snow`), the cold small hours. Check: fire dies without wood, a chopped log feeds it. *Sonnet*
6. **Guests: arrive, sit, needs, leave.** `TRAVELERS`, `GENERIC`, `TRAITS`, `NEEDS`, seats (`SEATS`), patience rings,
   the overhead bubble (`drawOverhead`), faces and body language (`EXPR`, `emote`, `moodOf`), carried props
   (`CARRY_*`), sleeping (bed, cot, loft ladder `LOFT`), rating and tips, `REP_TIERS`. Guests walk up the mountain path
   as in 1.0 (cars come in phase 3). Check: two guests arrive, sit, are served, pay, sleep. *Opus*
7. **Cooking.** Pantry basket (`RECIPE_INGS`, `ING`), the pot (`N.pot`, `pot2`), stirring and seasoning
   (`stirRelease`, `startSeason`, `dishTier`), ladling and serving bowls, drinking soup, the recipe board menu. Check: a
   pot of soup cooked and served at each tier. *Opus*
8. **Cocoa, cookies, mugs.** Kettle and pouring, marshmallows, dough and the oven (`COOKIE*`, `DOUGH_SPOTS`, `OVEN_AT`),
   blankets and quilts on guests (`wrapBlanket`). Check: one of each served. *Sonnet*
9. **Night flow and the morning.** Events (`EVENTS`, `storm()`, power cut `powerCut`), challenges (`CHALLENGES`,
   `makePlan`), turning in (`startCine` cinematic), the morning tally and ledger, morning picks, `endNight`, saving.
   Check: three nights back to back with events forced. *Sonnet*
10. **The shop and upgrades.** `UPGRADES` (40, five categories), the board menu, `prop()` swapping props in, each
    upgrade's effect. Check: buy each upgrade by cheat, its prop appears and its number changes. *Sonnet*

**C. Characters and story**
11. **Biscuit the cat.** `CAT`, waypoints, finds, petting, the pick-up timing bar, kittens. Check: pet three times. *Sonnet*
12. **Conversations and quests.** `CONVO`, `convoStart`, reply picking, `QUESTS`, `questEvent`, "!"/"?" sprites,
    `SMALL_TALK`, unique residents (`UNIQUES`, `REGULAR_CHARS`, `PARTNERS`), friends' bonus. Check: run one questline end
    to end by events. *Opus*
13. **Story beats and specials.** `STORY_NIGHTS`, `ARCS`, keepsakes, gifts, Ada's notes and voice, Hob, the critic, kid
    and ranger (`SPECIALS`), oddballs, the reunion and solstice, the endless winter, chats and arguments between guests.
    *Sonnet*
14. **Visitors outside.** Mail carrier and crates (`MAIL`, `mailUnload`, `G.crateOrder`), porch animals and the Yeti
    (`PORCH_KINDS`, `makeAnimal`, `quadGait`), the snowman's hop, NPC footprints and footsteps. *Sonnet*

**D. The yard and the pond**
15. **Snow and the yard.** Falling snow layers (`SNOW_L`), the snow blanket and drift heaps (`pileGeo`), snow shader with
    window light, footprints, forest (`FOREST_DECOR` as MultiMesh, like the spike's pines), props (`OUT`), chimney smoke,
    birds (`updateBirds`, feeder) and the hare, the bonfire. *Opus* (shaders and bird AI)
16. **The pond and fishing.** Ice and water shaders, dock lantern, brazier, the reel mini-game, `FISH_TYPES`, the pail,
    `halvardSell`. Check: catch a fish with an autopilot reel. *Sonnet*
17. **Outbuildings.** Porta-potties (`POTTY_AT`, guest walks), sauna and the cold plunge, ice hut, telescope and
    constellations (`CONSTS`, `SCOPE_FOV`). *Sonnet*

**E. The keeper's notebook and the rest of the UI**
18. **The notebook.** 3D book in hand, tabs, pages as SubViewports, page turn shader, Jobs, Recipes, Notes, Logbook,
    Quests, Fish, Stars, toasts writing into Notes, ticking jobs off. Check: every tab renders, a page turns. *Opus*
19. **Decorating and movable decor.** `DECOR`, `decorShader`, the side panel with `decorCam`, `DECO_MOVE`, paintings
    (`paintLandscape`), curtains' colours. *Sonnet*
20. **Tutorial, lessons, guide.** `TUT`, `LESSONS`, `wishSteps`, `lessonSnooze`, `GUIDE` cards with "Show me again",
    hold/tap T. Check: the tutorial completes by scripted actions. *Sonnet*
21. **Title, splash, intro, cheats.** Splash scene, title (inn sign logo, menu music, `TITLE_VIEWS`), the pixel opening,
    new game / continue, the cheat screen (frost, spawn visitor, coins, jump to night). *Sonnet*

**F. Finish the port**
22. **Audio pass.** Baked SFX, ambience (wind, owls, wolves, chimes), generative music replacement if any, buses. *Sonnet*
23. **Parity playtest.** Play 1.0 and 2.0 side by side for three nights; list differences; fix them in small PRs.
    Then phase 3 (driving) starts, and Christian starts the town. *Opus*

PRs 11–14 and 15–17 don't depend on each other once 1–10 are in, so they can go in any order.

## Still open (decide in phase 4)
- The economy against the town inn's price. 1.0's audit found money too easy (about 130 a night against about 1,200 per
  upgrade); the port keeps 1.0's numbers until then.
- What happens to the cabin once the town inn is bought (keep, sell, or visit).
- Whether guests arrive by car at the mountain inn (needs phase 3) or keep walking up the path.
