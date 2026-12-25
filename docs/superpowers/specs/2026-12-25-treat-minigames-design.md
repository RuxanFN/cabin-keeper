# Five more cooking mini-games

Kevin (2026-12-25): skillet flip, bread kneading, fire toasting, pie lattice, coffee. Full effort, quality over quantity, in the style of the other pixel pads.

## What the player gets
| Mini-game | Where | Steps | Makes |
|---|---|---|---|
| Skillet | Cast-iron skillet on the hearth | Swirl the butter, brown, flick up to flip, follow it with the pan, slide it onto the plate | 3 pancakes, or 2 pieces of pan-fried fish (one fish from the pail) |
| Bread | Baker's counter, then the Dutch oven | Push, fold and turn on the beat, let it rise, score three slashes, bake | 5 slices |
| Toasting fork | Leaning on the hearth | Turn it, keep it above the flames, shake it out if it catches | 2 cheese toasts, sausages or marshmallows |
| Pie | Baker's counter, then the Dutch oven | Weave five strips over and under, crimp the edge, bake | 4 slices |
| Coffee | Baker's counter, needs a whistling kettle | Crank steadily, then pour round the grounds | 2 mugs |

## Rules
- One thing at a time in the hands: `n.treat = {k, left, q}`. It takes one carry slot.
- A hungry guest takes pancakes or fish as their meal. Everything else is an extra, at most two per guest, and tips more when it is made well or is their favourite. Pancakes, pie and marshmallows also answer a sweet tooth.
- A guest who cannot have dairy is never handed pancakes or cheese toast: the prompt says so.
- F eats one yourself.
- Nothing is lost for good: a bad go still makes a plain plate. Only a dropped pancake is gone (Biscuit has it).
- Five shop upgrades in Kitchen. Bread and pie need Cookie baking, because they use its Dutch oven.

## Approaches
1. **One pad class per game on a shared base, one host, one `Treats` node (picked).** Each game holds its own rules and painting, so it can be drawn and checked without the inn.
2. More pads inside `cocoa_pads.gd` and `cocoa.gd`. Rejected: those files already hold five pads.
3. Playing on the real 3D models, like the soup pot. Rejected: Kevin asked for the pixel style.

## Look
Kevin's rules for pads: no hands, no fingers, tools act as they really do, every animation checked frame by frame.
See [[2026-12-20-pixel-ui-design]].
