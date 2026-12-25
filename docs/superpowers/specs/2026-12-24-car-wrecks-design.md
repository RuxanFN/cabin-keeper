# Remodelled car wrecks (2.0, Godot): design

Builds on [[2026-12-19-mechanic-garage-design]]: its zones, levels, saves, prices and Dell's repair stay as they are. This replaces how the damage looks and how a crash feels. Status: approved by Kevin ("Build it", 2026-12-24).

## Intent
Kevin, 2026-12-24: the game lags for a second after taking damage, the damage is "not very high quality", the windshield crack "looks like a spider web", and everything should be "SUPER high quality". A crash should look like real sheet metal, glass and wood gave way, at the standard of the rest of the wagon.

**Goals:** creased metal, broken parts and believable glass, up close and from the driver's seat; three levels that are clearly different; a crash moment with weight; no freeze.
**Non-goals:** changes to handling, prices, zones, damage thresholds or saves; damage to other cars; bending the metal live at the exact point of impact.
**Anti-goals:** being stranded; a windshield too broken to see the road through; gore, fire or shock; damage from kerbs, hops and nudges.

## Approaches
1. **Remodel the wrecks in Blender (Kevin's pick, 2026-12-24).** Best result, most work.
2. Sharpen the current shapes. Quicker, but the grille and the wood still bend instead of breaking.
3. Live bending at the point of impact. Ruled out: flat panels go mushy, which is today's problem.

## What is wrong today
From `--dent-shots` pictures, 2026-12-24: panels melt in soft waves; the grille and bumpers bend like rubber; door levels 1 to 3 look almost the same; a black gap opens beside the tail door at a rear corner; the crack is thin straight rays joined by rings; no glass or paint flies, and every hit sounds the same.

## Windshield
- **Three stages with the front level:** 1, a small stone chip; 2, the chip with a few long cracks; 3, a real break. Today it only cracks at level 3.
- **The break:** a crushed white impact point, cracks that branch, curve and end at uneven lengths, and small slivers near the middle. No closed rings. Edges catch the light and bend the view slightly, and it reads from outside too.
- It stays low on the passenger's side. The driver's view of the road stays clear.
- Drawn once as a high-resolution picture (crack line, crushed glass, surface slope) that `car_glass.gdshader` reads, instead of maths in the shader. Snow, frost and wipers keep working over it.

## Body
Each zone gets a separate shape for each level, no longer one shape at three strengths.

| Part | Level 1 | Level 2 | Level 3 |
|---|---|---|---|
| Front | creased nose, one bent grille bar | grille bars snapped, bumper hanging from a torn mount | grille caved in, bumper off with its brackets left, hood buckled and ajar, smoke |
| Front corners | creased wing, chipped lamp rim | smashed headlight, wing folded | wing torn at the wheel arch, lamp hanging on its wire, still lit |
| Sides | dented door, scraped wood | cracked wood panel, trim strip sprung loose | splintered wood with a piece missing, door deeply creased |
| Rear | creased panel, bent bumper | bumper hanging | bumper off with its brackets left, tail door buckled |
| Rear corners | creased corner | tail lamp cracked, corner folded | tail lamp smashed, still lit; corner torn |

- **Metal:** folds with sharp ridges and flat faces between them. First try is a sheet-metal crumple simulated in Blender and cleaned up; if that looks wrong on the front, the creases are sculpted by script.
- **Breakable parts** (grille, lamps, wood panels, trim, bumper brackets) are their own models, swapped in at their level and hidden until then.
- **Paint:** scrapes show primer and bare metal along the creases, with depth that catches light. They work on every paint colour Dell sells.
- No black gaps: whatever a torn panel opens onto is modelled behind it.
- Doors, tail door and hood still open and shut at every level.

## The crash moment
- Glass bits from a broken lamp or windshield, flakes in the car's own paint colour, and snow thrown off the roof, the hood and the thing you hit. They come from the point of contact and are gone within seconds.
- A short camera jolt away from the hit, scaled to its strength; the mittens knock on the wheel (`jolt` in `car_cockpit.gd`, already there).
- Three crash sounds, light, medium and hard, plus glass when glass breaks. Made by Codex (Kevin, 2026-12-24) from the game's own car recordings, the glass from scratch (`godot/tools/bake_crash_sfx.py`); nothing downloaded.
- A knock of 3 to 6 m/s gets the light sound and a little snow, and no damage.

## No freeze
- Found 2026-12-24: the crash's save also took the save-slot picture, 47 to 199 ms with the game stopped. Crashes now save without it (done).
- Everything a crash shows is loaded and drawn once behind the loading screen, so a first crash compiles nothing.
- Target: no frame over 25 ms in the second after a hit, in a real driven crash on Kevin's PC.

## Delivery
1. Freeze fix, windshield and the crash moment.
2. Body: the front first, shown to Kevin before the other zones are made the same way.

## Checks
- `-- --check` (`check_car.gd` `_dents`): each zone and level shows its own shape and parts, repair puts everything back, soft knocks do no damage, old saves load.
- `--dent-shots`: every zone and level by day and at night, close-ups, the driver's view at front levels 1 to 3, and every paint colour on one zone. Looked at for clipping, gaps and floating parts.
- `QA_DENT_TIME=1` with `--dent-shots`: frame times after hits, and one real driven crash.

## Left to the builder
Exact crease and crack shapes, particle counts, jolt strength, picture sizes, and how the wreck parts are split into nodes.
