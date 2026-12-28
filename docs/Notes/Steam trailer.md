# Steam trailer

How the Steam page trailer (v9, 2026-12-25) is made, so it can be filmed again when the game changes. Linked from [[Home]].

## Filming
- `godot/tools/trailer_shots.gd` films every shot as numbered 1080p JPGs, 60 to the second. Its head comment has the command. `TR_ONLY` picks shots, `TR_STILL=1` saves three small pictures a shot to try an angle first.
- The inn, mini-games, train and town: `-- --inn --trailer-shots <dir>`. The car: `-- --road --trailer-shots <dir>` with `TR_HOUR=17.0` (golden hour).
- One copy of the game at a time: two fill the graphics memory.
- For the film only, `PadFrame` was made larger with its hint line left out, and `Sfx` printed every sound with its frame, so the mix could place them. Those changes are not in the game.
- Guests are walked in through the middle of the doorway (`_clear_door`), and the tool prints how near they came to the open leaf, the post and each other. In the game itself their route still cuts across the open leaf (`Guests.SEATS`, the first `via` point).
- `TR_SKY_AT=533` gives the last shot its bright northern lights; `TR_SKY=1` films 16 other moments to choose from.

## The cut
- 75 seconds at 96 BPM (a beat is 0.625 s); every cut is on a beat.
- The train arrives, guests come in, the bare inn fills with its upgrades one purchase at a time (each with its icon and price), the mini-games, a quiet moment with Biscuit, the road, the town and the arcade, and the sun sets into the aurora behind the logo.
- The score and the sound effects were made with Codex's Sound plugin (Astra). Steam asks for AI-made content to be declared on the store page.
- The edit scripts, the sound clips and the finished films are kept outside the repository, on Kevin's PC.
