# Town smoke, birds and gusts

Approved by Kevin, 2026-12-23. Second of five pull requests that make the map livelier (the first is the shooting stars, pull request 352). Built on Christian's pull request 337 and merged after it. The town is Christian's: he should look at it.

## Why
The town had people but no chimney smoke, no birds and nothing that showed the wind.

## What
- **Chimney smoke** (`town_smoke.gd`) follows the people: a house smokes when someone is home and awake, more at breakfast and supper, a thin wisp while they sleep or are out (with the keeper in town most people are out walking, and their houses looked dead with no smoke at all). Shops smoke while open; the bakery starts early. It leans with the wind.
- **Birds** (`town_birds.gd`): pigeons walk and peck on the square, go up to the roofs when the keeper walks or drives in, and drift back. Crows sit on the church ridge and wheel round the tower when the bell strikes. None at night or in a blizzard.
- **Gusts** (`town_gusts.gd`): when the wind rises, powder blows off nearby roofs and low sheets of snow slide over the ground, in time with the trees.

## Approaches
- **Real particles near you, half as many puffs far off (chosen).**
- Flat pictures of smoke for the far chimneys: cheaper, but they look fake as you drive in.

## Not in this part
- Shop signs that swing and a weathervane that turns: they are fused into the building models. Christian would have to split them out.
- Bird sounds: there is no recording yet.
