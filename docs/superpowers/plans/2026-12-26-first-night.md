# First Night Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the card tutorial with "Wake the inn": a checklist with an animated Biscuit helper, and a cold, dirty, empty inn you bring to life.

**Architecture:** `Tutorial` stays the controller (it watches real game actions and lessons), but hands a *list* to a new `HelperList` instead of a card. A new `Wake` node in the inn owns what the first night adds to the room (cold hearth, dirt, broom, envelope) and saves progress in `g.wake`. Shelf shopping is its own node, `ShopBasket`, in the grocery, usable on any day.

**Tech Stack:** Godot 4.7.2 GDScript, Blender 5.3 scripts for props, Pillow for hand-placed pixel art, Codex's Sound generator.

**Spec:** [[2026-12-26-first-night-design]]

## Global Constraints

- Wood-and-paper pixel UI: `PixelUi`, Silkscreen at multiples of 8; no `StyleBoxFlat`, gradients, tick or arrow glyphs, hearts.
- Every prompt works with E and left click (`Usable`, `Usable.held()`); "Hold" is said when you must hold.
- Bubbles are at most four words. Nothing pops in, out, or into a hand.
- Props are modelled in Blender, kept as a script. New sounds only from Codex's Sound generator.
- Tests never touch the real save. One `--inn --check` before each merge; `--only inn` while working.
- `GameState.tut_active()` stays true until the first guest is fed. The clock stands at 8 PM until the sign is turned.

## Decisions the spec left open

- `g.wake: Dictionary` (saved): flags `hello, fire, swept, envelope, bought, stocked, cooked, open`. `g.wake.dirt` is not saved: a half-swept floor starts dirty again.
- `g.shelves: Array` (saved): which groceries are on the pantry shelves on the first night. From night 2 all shelves are full whenever `g.stock > 0`.
- Groceries: potatoes, carrots, flour, oats; 5 coins and 2 pantry baskets each, so Ada's 20 coins buy the list and the pantry ends at 8.
- `g.togo` carries the bag home: an entry `"groceries"` with the kinds in `g.bag: Array`.
- Replaying the tutorial never dirties or empties a running inn: it starts at "Cook soup".
- Old saves in the middle of the old tutorial (`MIGRATIONS` step 3): `wake` gets `hello` if step > 2, `fire` if step > 3, and `envelope, bought, stocked`, because their pantry is full.

## Review Focus

1. Quitting halfway through a job and loading: the inn comes back in the state of the last finished job, never without a way on.
2. Spending Ada's coins on something else, or leaving the shop with an unpaid basket: the list can still be finished.
3. Skipping (T, or holding T) at any job, in the shop and at the wheel: the job's work is done for you, and nothing is left in your hands.
4. Doing jobs out of order (cooking before sweeping, driving off first): the row is stamped when the list gets there, no dead end.
5. A later night, or an old save: no dirt, no empty pantry, no cold hearth.

---

### Task 1: The helper and the list

**Files:** Create `godot/scripts/helper_list.gd`, `godot/ui/helper_cat.gd`, `godot/tools/bake_helper.py` (writes `assets/ui/pixel/helper_*.png`); modify `scripts/tutorial.gd`, `scripts/check_tutorial.gd`, `scripts/check_paper.gd`, `tools/tutorial_shots.gd`, `scripts/night_flow.gd` (Tab is free), `ui/settings_panel.gd` (switch "Helper", setting `helper`); delete `scripts/tutorial_card.gd`.

**Produces:**
- `HelperList.show_view(view, marker: Node3D, cam: Camera3D, t: float)`; `view` is null or `{key: String, title: String, rows: Array[{icon, text, done}], cur: int, say: String, cat: bool}`.
- `HelperList.stamping() -> bool`, `HelperList.row_shown() -> float`, `HelperList.folded: bool`.
- `HelperCat.play(pose: String)` with poses `sit, happy, talk, reach, hop, sleep`.

- [ ] Check: a view with row 0 newly done starts a stamp (`stamping()`), 2.2 s later the plank stands at row 1 and `stamping()` is false; two jobs done at once finish in under 3 s; the slip folds 6 s after the last change and unfolds on Tab.
- [ ] Bake the sprites from the approved art; write the two classes; run `--inn --check --only inn`; look at the picture strip of the animation; commit.

### Task 2: Shelf shopping (stacked first: it works on any day)

**Files:** Create `godot/scripts/shop_basket.gd`, `cabin-keeper/blender/build_groceries.py` (writes `assets/models/groceries.glb`: `Grocery_basket, Grocery_flour, Grocery_bag, Broom_dust, Wake_match, Wake_matchbox, Wake_envelope`, only those the game does not have yet); modify `scripts/shop.gd` (adds it for `kind == "grocery"`), `scripts/town_food.gd` (the bag), `scripts/visitors.gd` (unpacking); test `scripts/check_shop_basket.gd`, called from `check_run.gd`'s "food" part.

**Produces:**
- `ShopBasket.GOODS: Dictionary` kind -> `{name, price, stock, model, at}`.
- `ShopBasket.taken: Array`, `take_basket()`, `take(kind)`, `sum() -> int`, `pay()`, `put_back()`; signals `took(kind)`, `paid(kinds)`.

- [ ] Check: no basket gives "Take a basket first"; four things and 20 coins leave 0 coins and a bag of four; too few coins keeps the basket and says so; walking out with an unpaid basket puts it back; the bag unpacks to `stock + 2` a thing.
- [ ] Build models, then the node with the reach, lift and drop animation, the counter packing and the bag; look at it frame by frame; commit.

### Task 3: Wake the inn

**Files:** Create `godot/scripts/wake.gd`, `godot/shaders/floor_dirt.gdshader`; modify `game_state.gd` (`wake`, `shelves`, `bag`, migration), `night_events.gd` (`power_on()`), `fire.gd` (unlit until lit), `night_flow.gd` (closed until the sign is turned, no morning notes), `night_clock.gd`, `cooking.gd` (shelves follow `Wake.on_shelf(kind)`), `cat.gd` (`greet_at_door()`), `car_trip.gd` (no trouble), `mountain_inn.gd`.

**Produces:** `Wake.did(job: String) -> bool`, `Wake.finish(job: String)`, `Wake.do_for_you(job: String)`, `Wake.on_shelf(kind: String) -> bool`, `Wake.asleep() -> bool` (first night, fire never lit), `Wake.dirt_left() -> float`.

- [ ] Check: fresh game has fire 0, power off, stock 0, dirt 1.0; each `finish` survives save and load; sweeping to 90% finishes the job; `do_for_you` on every job gives a lit, clean, stocked, open inn; night 2 and an old save show none of it.
- [ ] Build, look at the cold, lit and swept room, commit.

### Task 4: The new steps, prompts on the thing, being stuck

**Files:** Modify `tutorial_steps.gd` (new `tut()` table, short lessons and wishes), `tutorial.gd`, `hud.gd` + `player.gd` (the prompt sits on the thing), `data/tutorial_data.gd`, `taxi.gd`, `arrival.gd`; create `scripts/hang_sign.gd` (the two milestones).

- [ ] Check: the autopilot plays all jobs from the station to the first bowl; T skips each; 25 s, 45 s and 75 s of nothing give the glow, the words and Biscuit walking there.
- [ ] Build, commit.

### Task 5: Guide, sounds, polish

**Files:** Modify `ui/guide_screen.gd`, `data/tutorial_data.gd`, `tools/pad_sounds/sounds.py`, `scripts/audio.gd`, `godot/README.md`.

- [ ] Guide as picture cards, eight a page, all inside the page (check: no card outside the panel at 1280x720 and 2560x1440).
- [ ] Sounds from Codex's generator, levelled with `cut.py`.
- [ ] Play the whole night in the real window with real keys; look for clipping and floating things; fix them.
- [ ] Full `--inn --check`; pull requests: shelf shopping first, the first night on top of it.
