# Vinyl shelf: plan

**Spec:** [[2026-12-25-vinyl-shelf-design]]. Built inline in one session (Kevin: "merge when done no questions").

**Files**
- `cabin-keeper/blender/record_covers.py`: draws the 15 covers and spines into `record_covers.png` beside it (4 x 4 cells, vinyl order).
- `cabin-keeper/blender/build_vinyl_shelf.py`: `godot/assets/models/vinyl_shelf.glb` with `VinylShelf` and `Sleeve_00`..`Sleeve_14`.
- `godot/scripts/vinyl.gd` (`Vinyl`, added by `inn.gd`): shelf, browsing, the record in the hands, the gramophone.
- `godot/scripts/audio.gd`: `play_record(title)`, `stop_record()`, `record_on()`; `next_record*` go.
- `godot/scripts/inn_use.gd`: its record player part moves to `vinyl.gd`.
- `godot/scripts/check_vinyl.gd`, run by `main.gd`; `check_audio.gd` keeps its test of every song.
- `godot/tools/vinyl_shots.gd` (`--vinyl-shots <dir>`), notes in `godot/README.md`.

**Tasks**
- [x] Covers, shelf model, place it clear of the stove, window, horn and roof
- [x] `vinyl.gd` and the `Sfx` calls; the check first
- [x] Pictures: shelf, browsing first, middle and last, in the hands, on the player
- [x] Full `-- --check` (the cabin's checks, `main.gd`), pull request, merge

**The check must cover**
- No player: no prompts, no shelf. With it: every one of the 15 can be browsed to, taken and played, and the right song plays.
- Swap: the old record comes back to the hands. Put back: the hands are empty.
- Esc, E while the view still moves, and walking off leave no stuck camera or frozen keeper.
- A song that ends: the needle lifts, the record stays, the night's music returns.
- The car radio or the diner's jukebox cutting in: the player does not claim to play.
- An old save without `platter`, or with a title that is gone, still works.
