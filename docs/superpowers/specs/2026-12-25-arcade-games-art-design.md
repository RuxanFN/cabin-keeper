# Arcade games, redrawn

Kevin (2026-12-25): the arcade minigames should "look like they actually have effort put into them" and not like prototypes. The room, cabinets and claw machine already look finished; the four games in `godot/scripts/arcade_games.gd` are rectangles and circles drawn by code.

## Approaches
1. **Hand-placed pixel art at 320x240 (picked).** Matches the rest of the UI and suits old cabinets.
2. Better shapes drawn by code: less work, still looks like a prototype.
3. Small 3D scenes: clash with the retro cabinets.

## What the player gets
- **All four:** a title screen with its own logo, one score display, small hit effects, a game-over card where the tickets count up.
- **Cocoa Catch:** a snowy village at night with lit windows. The mug fills as you catch, marshmallows squash and splash, icicles shatter.
- **Sled Hop:** layered mountains, dark pines and cabins going by. The rider leans, jumps and tumbles; snow spray and a trail behind the sled.
- **Pancake Tower:** a warm inn kitchen with a stove and a snowy window. Round fluffy pancakes, dripping syrup, steam, a wobble when they land.
- **Star Sweep:** nebula, planets, a saucer that tilts as it flies, comets with burning tails, stars that burst.
- **Sounds:** retro arcade sounds from Codex's Sound generator in place of the beeps made in code (`tools/pad_sounds/sounds.py`, `ARCADE`).

## What stays
Rules, difficulty, scoring, ticket payouts, controls, the wooden frame and how the claw machine works. The games keep their 160x120 rules space; only the drawing is at twice that.

## Not in this one
The other 18 cabinets show random blocks that don't match their names: a second pull request.

## Plan
1. `sounds.py` `ARCADE`: Codex generates, `cut.py` cuts and levels into `assets/sfx/pads/`.
2. `tools/bake_arcade_art.py` (Pillow) draws `assets/arcade/<game>_*.png`. `arcade_games.gd`: `Game` draws at x2, title, score display, game-over card, particles.
3. Cocoa Catch: art, drawing, frames checked. **Kevin looks here before the other three.**
4. Sled Hop, Pancake Tower, Star Sweep the same way.
5. `arcade.gd`: 320x240 viewports, the new sounds. The arcade check also fails if a game's art or sounds are missing. Full `--inn --check` once, then the pull request.

See [[2026-12-20-pixel-ui-design]].
