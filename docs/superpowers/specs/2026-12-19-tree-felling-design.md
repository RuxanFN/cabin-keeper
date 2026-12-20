# Felling the yard pines: design

Status: waiting for Kevin's approval. Godot 2.0 only.

## Why

Kevin: felling a pine is "really basic"; players should get a rush from cutting one down. It must feel like really cutting
a tree with the axe, in high quality, in the 3D world. It must not be a pixel-art minigame. The log-splitting pad is good and stays as it is.

Today: five identical presses of E, using the log block's overhead swing. No cut shows in the trunk, the camera does not
react, every blow sounds the same, and the fallen pine vanishes after 0.6 s and leaves three logs.

## Approaches considered

- **Feel only:** still press E, with better hits and a better fall. Less work, but repetitive after many trees.
- **Aim and power (Kevin's pick):** the same, plus aiming, a timed wind-up and rewards for doing it well. More work, and the timing needs playtesting.

For the cut itself:

- **Painted mark on the trunk (shader or decal):** cheap, but flat up close. Rejected.
- **A trunk section whose mesh is really carved by each blow (my call):** the cut has depth, sits where the blade landed, and the same shape becomes the stump's top and the log's butt.

## What the player does

1. **Aim.** Axe in hand, look at the trunk within reach. A cut can start anywhere between about 0.5 m and 1.0 m up. No pad and no bar; only the usual prompt.
2. **Wind up.** Hold E or the left mouse button. The axe draws back to the side. At the peak (about 0.6 to 0.85 s) the blade glints and there is a soft tick. Hold longer and the arms tire and the power fades. A quick tap still swings.
3. **Let go.** The axe sweeps sideways into the trunk where you are looking.
4. **Follow the cut.** The next blow counts as clean when it lands in the open cut. Off the cut, it only nicks the bark.
5. **Timber.** The last blow starts the fall.
6. **Cut it up.** The pine stays lying in the snow. Two chops along the trunk free the logs, which are then carried to the block as now.

## How blows add up (starting numbers, to tune by playing)

`n.treeHp` stays the work left in each pine: 5, or 4 with the sharp axe.

| Blow | Work done |
|---|---|
| Released at the peak, in the cut | 2.0 |
| Tap, or off the peak, in the cut | 1.0 |
| Outside the cut | 0.5 |

The first blow on a pine opens the cut, so its aim always counts as good. A perfect fell takes 3 blows (2 with the sharp axe).
Tapping in the cut takes 5, the same as today.

## What each blow looks and sounds like

- Pale fresh wood opens in the trunk and deepens with each blow.
- On contact the axe stops dead for about 60 ms, sticks, then wrenches free. Only the axe pauses, never the game.
- A camera kick, scaled by power and by the existing view-bob setting.
- The trunk shudders and snow drops off the boughs. Snow and bark dust only: Kevin removed wood chips on 2026-12-05.
- The blows sound lower and more hollow as the cut deepens, with wood cracking before the last one. Existing recordings, repitched and layered. No ElevenLabs.

## The fall

- A loud crack, a slow groaning lean, then it speeds up and lands with a ground shake, a bounce and a wide cloud of snow.
- It falls away from the side you cut. If that would hit the cabin, the fence line, the wagon bay, the block, the woodpile or a person, it turns to the nearest clear direction. Nobody is ever hurt.
- It leaves a stump with roots and growth rings, at the height you cut.

## Rewards

- **Clean fell** (every blow in the cut): one extra log, so four.
- **Streak** of clean fells in one night: 2 coins at the second, 3 at the third, 5 from the fourth.
- **Rare find**, about 1 pine in 12: a pinecone or an old bird's nest in the snow, picked up for a few coins. No new inventory.

## The models

Kevin's Tripo pines have boughs from about 0.45 m up, reaching more than 1 m out, so they hide the trunk where the axe lands.
The yard pines become trimmed copies of his own two trees, made in Blender: same tree and paint, with the boughs below about
1.3 m taken off. The wild pines are untouched. His source models are not changed.

Also modelled in Blender: the root flare and ringed stump top, the pinecone and the nest.

## How it is built

- New `godot/scripts/felling.gd` (`Felling`): the pines, moved out of `chopping.gd`, which keeps the woodpile and block.
- New `godot/scripts/trunk_cut.gd`: the carved trunk section. It takes a blow (angle, height, depth), and gives back the stump and log halves.
- `hands.gd` gains the sideways swing pose, two-handed. The block's swing does not change.
- Snow reuses the soft puffs in `pine_puffs.gd`.
- Saved state: `n.treeHp` may now be a fraction. The cut, the fallen pines and their remaining chops are saved too, so loading mid-night shows the yard as it was. Old saves without them still load. Pines stand again each new night, as now.
- Update the callers: `check_fire.gd`, `check_upgrades.gd`, and the pine shot in `mountain_inn.gd`.

## Two pull requests

1. **Hits and the fall:** trimmed pines, carved cut, new swing, impact, sound, the fall, the stump, the pine left lying and cut up. E still swings at once.
2. **Aim and rewards:** aiming, wind-up, clean blows, streaks, the extra log and the finds.

## Checks

- The inn check fells a pine, cuts it up, picks up a log, and saves and loads mid-fell. PR 2 adds the three kinds of blow, the fall turning away from the cabin, and the rewards.
- Two checks per PR: `--inn --check` and `-- --check`.
- Close-up screenshots for clipping and floating parts: each cut depth, the stump, the lying pine. Frame time at the moment of landing stays within the existing budget.
- Kevin plays it before each PR merges. The feel cannot be checked by a script.

## Not included

Felling wild pines along the road, tree damage to the player or buildings, new axes, and any change to the log-splitting pad.
It fails if it feels slower or fussier than today for someone who only wants firewood.
