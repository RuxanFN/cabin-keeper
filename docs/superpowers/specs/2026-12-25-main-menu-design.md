# Main menu with the Biscuit logo

Status: approved and built (2026-12-25). Kevin picked option B from four mockups.

![[menu-b.png]]

## Why
The new Biscuit logo is a complete object, not a sign. The signpost only existed to hold the old one. The menu should let the
logo lead and keep the inn in view.

## What the player sees
- The stacked Biscuit logo stands free, top left. No post, iron arm or arrow boards.
- Under it, centred on it: Continue, New game, Saves, Settings, Credits, Quit, in the logo's lettering at double height, cream
  with a dark edge.
- Only the picked item has a snowy plank behind it, and its word is gold. The plank jumps to whatever the mouse, keys or
  gamepad pick. Pressed, it dips a pixel and sheds snow.
- "NIGHT 12, coin, 340" always shows under Continue, so nothing shifts when the pick moves. With no save, New game comes first
  and there is no such line.
- After Continue and its line there is a small break; the menu stays one centred column. The song toast
  lines up with the logo's top and side margin (Kevin, 2026-12-25).
- Biscuit breathes slowly in whole pixels, with a rare ear or tail flick. Pixel smoke climbs from the
  chimney and Z's drift up from her head. Nothing blinks: her eyes stay shut and the Z's fade in and out.
- The song toast has no board, snow or ropes: a small pixel record turning at 33 rpm and the song's name, over the scene. The
  pause menu's is the same (Kevin, 2026-12-25).
- Unchanged: the 3D inn, camera drift, weather, version number, and the pages behind each item.

## Sizes
- Everything is on one art grid, `PixelUi.px()`: 2 up to 1080p and on Steam Deck, 3 at 1440p, 4 at 4K.
- Steam Deck: tighter rows and a shorter plank, so it never covers the words above and below.
- 720p: tighter rows still; the words stay double height.

## How it is built
- Bring the logo and its scripts (`bake_logo_biscuit.py`, `logo_kit.py`) in from the pixel-logo worktree, and bake Biscuit's
  few animation frames with them. The old SVG goes if nothing else uses it.
- `title.gd`: `_draw_signpost` becomes the logo. `TrailBtn` is replaced by a plain menu word button. `SongSign` and
  `PixelUi._shed` take their size from `TrailBtn` today, so they change with it.
- Remove the art only the signpost used (arrows, bracket, post) and its lines in `bake_ui_art.py`.
- The title check's signpost asserts become: every word fits its plank, everything is on the art grid, the menu fits the screen.
- Update the title notes in `godot/README.md`.

## Approaches
- **A, planks:** clear order, but Credits and Quit were small.
- **B, words (picked):** cleanest, and the logo stands out most. Risk: words over bright snow.
- **C, one board:** readable anywhere, but a heavy brown block.
- **D, wide logo on top:** striking, but it hid the chimney on Steam Deck.

## Not doing
Changing the other menu pages, the Steam art, the window icon or the loading screen.

## Before it ships
- Pictures at 720p, Steam Deck, 1080p, 1440p and 4K, and in steady snow, blizzard and clear weather. If words get lost in a
  blizzard, darken the shade behind them; do not add boards.
- One full `--title --check`.
- PR 416 (train intro) also edits `title.gd` and `title_check.gd`, in other functions. Whichever lands second merges.
