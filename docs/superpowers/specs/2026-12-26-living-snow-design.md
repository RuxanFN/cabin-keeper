# Living snow: design

Kevin, 2026-12-26. Status: **approved by Kevin, 2026-12-26; parts 1 and 2 built, part 3 paused: [[2026-12-26-living-snow-3-buildup]].** Index: [[Home]]. Frame-time history: [[PERF]].

## Why

The snow looks too static (Kevin). Water and pines follow the live wind (`ck_wind`), but the snow surface has a hard-coded wind and does not know the weather. Only trails and the window light change it. A blizzard night and a calm night have the same yard.

**Success:** step outside twice in one night and the snow has changed; two nights with different weather look different at a glance.

## Order

Three parts, each its own pull request, in the order Kevin gave (B, 3, 2):

1. **Weather on the snow:** moving powder and a surface that changes.
2. **Warmth melts it:** the bonfire, the chimney, the ice lanterns.
3. **Snow builds up** on things through the night.

Each part is finished and playable without the next.

## Rules for all three

- Matte. No glitter or glints (Kevin, 2026-12-11).
- Near the player it stays clear: nothing here may read as fog (Kevin's fog rule).
- Changes are slow (a whole night is only 6 minutes, `NIGHT_LEN`), a minute or more each. Nothing pops while you look at it.
- Look only: no change to walking speed, chores, ratings or coins.
- The height of the ground does not change. Trails, colliders and wading depend on it.
- One snow everywhere: the yard, road and town share `snow_core.gdshaderinc`, so they change together.

## Approaches

- **A. Moving powder only.** Small. Fixes the stillness, but the snow under it is the same all night.
- **B. Moving powder and a changing surface.** Medium. Each weather gets its own snow. **Picked by Kevin**, followed by melting and build-up as separate parts.
- **C. The ground itself gets deeper.** Large. Ground height drives trails, colliders and wading, so it risks clipping and lost frames. Not picked; part 3 builds up snow on things instead.

## Part 1: weather on the snow

**State.** Three slow values, 0 to 1, eased toward the night's weather over about 90 seconds. Each night starts from the same middle state, so the change is visible.

| Weather (`n.event`) | fresh | scour | crust | Powder veils |
|---|---|---|---|---|
| none, `late`, `reunion`, `solstice` | high | low | none | faint, in gusts |
| `blizzard` | middle | high | none | thick |
| `wind`, `drift` | low | high | low | thick |
| `clear`, `coldsnap` | low | low | high | none |
| `calm`, `fog` | high | none | none | none |
| `outage` (freezing rain) | low | none | high | none |

- **fresh:** ripples and grain soften, the surface turns even and slightly paler.
- **scour:** ripples sharpen; more of the ground becomes streaked.
- **crust:** ripples hold still and firm; the grain is finer; the edges of prints are crisper.
- The ripples change in strength only. They never slide, or the ground would look like water.

**Veils.** Thin streaks of powder drawn in the ground snow's own shader. They travel along the live wind, come and go with the gusts, and are strongest on the dune crests. They stay on ground snow, never on roofs or props. The flake wisps already in `snowfall.gdshader` stay and run along with them.

**How.** `SnowLook` already sends global shader values once a frame. It gets two more: the state with the veil strength, and how far the wind has carried the veils (summed up, so a turn of the wind does not make them jump). `snow_surface` reads both. The veils follow the Snowfall setting. Low graphics skips them.

## Part 2: warmth melts it

- **Bonfire:** while it burns, a shallow bowl sinks round the stones over about a minute, dark and wet by the ring. When the fire is out, it stays, then slowly fills with new snow.
- **Chimney:** the roof snow draws back a little from the stack while the hearth burns, with a wet edge.
- **Ice lanterns:** a small hollow at the foot of each lit one.

**How.** On the ground, the bowls are pressed into the trail map (`SnowTrails`), which already dents, shades and refills. A bowl is written a few rows a frame, so it never causes a hitch. Two global shader values (bonfire, chimney) carry place, size and heat for the wet look, and the chimney's bare edge is cut in the shader.

**As built:** see [[2026-12-26-living-snow-2-melt]]; the bowl is 4.5 cm deep and worked out in the shader.

**Limit:** colliders do not sink with a dent, so a deep bowl would leave the keeper floating. The bowl is at most about 8 cm where you can stand, and deeper only inside the stones' own collider. The seats and stones must still touch the snow.

## Part 3: snow builds up on things

- Through the night, snow deepens on the inn's roof edges, porch roof, sills and fence, faster in a blizzard and hardly at all on a clear night.
- The woodpile, the bonfire seats and the porch rail start with a thin dusting and end the night with a soft cap.
- The keeper's car, once swept, slowly gets snow again if it is left out.
- A new night starts from the season's depth again. The night is never saved, so there is nothing to add to the save.

**How.** `Winter` already grows deeper snow over the cabin's own surfaces when the night loads, with shared vertices kept together so nothing tears. It will store how far each vertex should rise, and the shader will raise it by one global value. That costs no mesh rebuilding during the night. Things with no snow of their own get caps modelled in Blender, from a script. The car reuses its swept map.

**Left out:** snow on people's hats. New NPC models are coming, so it would be done twice. Also snow on every prop in the town.

## Testing

- One check for each pull request: `--inn --check`. New cases: each weather reaches its state, and clear nights have no veils (part 1); a lit bonfire sinks the snow, an unlit one does not, and it stays within the limit (part 2); the caps rise in a blizzard and reset the next night, and a swept car whitens again (part 3).
- The checks never draw a shader, so each part also needs pictures at eye level (`tools/snow_shots.gd`): noon, clear night, foggy night and blizzard, in the yard and out on the road where it climbs. Moving powder is judged from a series of frames.
- Frame time before and after at the `--perf-spots` places. Target: no more than 0.3 ms added in the yard by each part.

## Calls made here, for Kevin to correct

- The 90 seconds, the 8 cm and the 0.3 ms.
- Each night starts from the same middle state instead of carrying over from the last one.
- Freezing rain leaves a crust.
- Crunchier steps on crust are left out: new sounds come from the Sound generator, so they are a separate job.
- Hats are left out of part 3.

The town's snow changes too, so Christian should look at the pictures from part 1.
