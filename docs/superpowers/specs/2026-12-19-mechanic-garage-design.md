# The mechanic's garage and bigger car damage (2.0, Godot): design

Replaces the repair, cost and "nothing falls off" parts of `2026-12-19-car-dents-design.md`. Status: approved by Kevin ("Build it", 2026-12-19).

## Intent
Crashing should look like a crash, and putting the car right should be a place you go, not a minigame. The gas station's service bay becomes the town's mechanic: repairs and everything that customizes the car.

**Goals:** damage that builds up and reads at a glance; parts that come loose and off; a drive-in bay with a person in it; one place for the car's looks.
**Non-goals:** a health bar, damage to other cars, changes to handling, a separate garage scene.
**Anti-goals:** being stranded; damage from ordinary driving (kerbs, hops, nudges); losing paint already bought; a view too blocked to drive.

## Approaches
1. **Extend the Blender crumple shapes and loosen the car's own meshes; hollow out the bay in place (picked).** Crisp, fits the low-poly look, reuses `car_dents.gd`. Costs modelling.
2. Bend the mesh live at the point of impact. Any spot can dent, but flat panels go mushy and parts still need modelling.
3. A separate garage scene behind a fade. Easier to light, but adds loading and breaks driving straight in.

Kevin chose "Parts come off" over "Looks only" (2026-12-19). The technical approach is Claude's call.

## Damage
- **Zones, 8:** today's front, rear, front left and front right, plus left side, right side, rear left and rear right. The sides include the doors, which must still open.
- **Levels, 1 to 3 per zone:** dented, crumpled, wrecked. A knock over 6 m/s (as now) adds one level; over 11 m/s adds two.
- **What comes loose:**

| Zone | Level 2 | Level 3 |
|---|---|---|
| Front | bumper hangs from one end | bumper off, hood ajar, windscreen cracked, light smoke |
| Rear | bumper hangs from one end | bumper off |
| Front corners | headlight smashed | deeper crumple |
| Sides, rear corners | deeper crumple, more scratches | deepest crumple |

- A bumper that comes off tumbles onto the road, and is removed once far behind.
- She drives, steers and lights the road as before. The hood stays low enough, and the cracks stay far enough from the middle, to see the road from the driver's seat.
- **Saved:** `g.dents` becomes zone -> level. An old save's list loads as level 1 each.

## Repair
- The whole pixel minigame (`car_repair.gd`) goes, with its test tools. Tapping dents out at the inn goes too.
- **Stall and flat:** hold E for about 3 seconds at the hood or the wheel, free, where you stand. Letting go early starts it over.
- **At the garage:** park inside, get out, press E at the mechanic. "Repair" fixes everything for 4 coins a level. The screen dims, tools sound, and she's whole.
- Not enough coins: the mechanic says so, and you can still drive.

## The garage
- The bay is 5.6 m wide and 7 m deep; the wagon is about 2 m by 4 m, so it fits with room to walk round. The door opening is 3.3 m by about 3 m.
- `gas_station.py`: the solid core becomes walls, floor and ceiling; the sectional door becomes its own node. Inside: workbench, tool chest, tyre rack, oil drums, hanging lamp, flush runners of an in-floor lift (a two-post lift would crowd the car).
- The door rolls up as the car or the keeper comes near and never closes on either.
- **The mechanic:** Dell Hollis, related to Ray at the counter, stands by the bench at all hours like Ray. Built as another `TownClerk`.

## Customizing (second PR)
- Paint, trim and dash trinkets already exist, sold from the inn's Decorate panel. They move to the garage, same prices, and anything already bought stays owned.
- **New:** three wheel styles, a pair of fog lights, and a roof light bar, all modelled in Blender. Fog lights and the light bar shine with the headlights.
- The panel shows the car live as you browse, as Decorate does.

## Delivery
1. Damage, garage, repair, removing the minigame. Playable by itself; customizing stays in Decorate until the second PR.
2. Customizing at the garage.

## Checks
- `-- --check`: zones and levels, bumper hanging then off, hops and nudges harmless, old and new saves load, stall and flat fixed by holding E.
- `--road --check`: the wagon drives into the bay without touching, the door opens, repair charges the right coins and clears all damage, too few coins changes nothing.
- Close-up screenshots of every zone and level and of the bay, to hunt clipping; driver's view at front level 3.

## Left to the builder
Crumple shapes, exact threshold and smoke, the mechanic's look and lines, bay dressing, sounds (existing ones first; ask before downloading any).
