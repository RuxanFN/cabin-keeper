# Shooting stars

Approved by Kevin, 2026-12-23. First of five pull requests that make the map livelier. Code: `godot/scripts/shooting_stars.gd`.

## Why
Kevin wants the whole map to look more alive. This part also fixes a bug: the star chart Linnea leaves promises shooting stars that grant wishes, and 2.0 never made one appear.

## What
- On clear nights a quick streak falls every one to two minutes, seen from the inn, the road and the town. Now and then two come close together. None in fog, a blizzard or heavy snow.
- With the star chart: stand in the yard past the porch and look up for a few seconds. A brighter one falls where you look, with a soft chime and a wish.
- Three wishes a night. Each warms the keeper up, lifts coziness and helps that night's ratings. The 15th of the winter beats Ada's record.

## Approaches
- **In the sky shader, beside the stars and the northern lights (chosen):** mountains, roofs and clouds pass in front of it.
- A flat picture 60 m away, as 1.0 did: it could show in front of the mountains and the clouds.

## Not in this part
Town smoke, birds and gusts; cars in town; morning and evening routines; the valley train. These wait for Christian's pull request 337, which rebuilds the town and the valley.
