# Biscuit's brain: seven improvements

Kevin picked all seven on 2026-12-21. Back to [[Home]]. Code: `godot/scripts/cat.gd`; how it works today: `godot/README.md`, "Biscuit the cat".

**Why:** her bond with you barely showed (trust only unlocked finds and the kittens), she remembered nobody, and she walked by eight fixed waypoints.
**Must not:** make a wish impossible, nag the player, or clip through furniture.

## Approaches
- **Extend the brain she has (chosen):** she already weighs options by need. Bond, opinions and habits become more weights, and the new actions use the same `act` and `dyn` steps.
- **A behaviour tree or a separate planner:** easier to extend later, but it rewrites working behaviour for no visible gain.

## What gets built, as three pull requests
1. **Walking.** `AStarGrid2D` over the floor grid she already builds replaces the waypoints. Paths go round guests standing in the way, and she steps aside for walkers as she does for you.
2. **Bond, opinions and habits.**
   - **Bond:** four steps from `g.trust` (under .3, .55, .8, and above). Wary, she watches from further off and rarely follows or takes your lap. Close, she waits at the door while you are out, sleeps near you and brings better finds. Each new step gets one line of text, once per save.
   - **Opinions:** every guest gets a steady score from who they are, plus what she remembers of them. She seeks out favourites and keeps her distance from the few she doubts. It is a true clue, as Ada's letter says: favourites are likelier to help with chores. Story guests, children and cat lovers are never doubted. Carrying her over to a guest wins her round. A returning guest she liked gets a greeting.
   - **Habits:** she slowly prefers spots where you pet her or sit by her. It fades a little each night.
3. **The room, play and kittens.**
   - **The room:** gusts startle her in a storm, and a bad storm sends her to a snug corner, or to you if you are close. She begs after you land a fish and bats at the snow you track in.
   - **Play:** the knitted mouse on the mantel can be tossed. She stalks, pounces, bats it about and, if she trusts you, brings it back. It is there from the first night (Kevin, 2026-12-21); guests no longer leave one.
   - **Mother cat:** she visits, washes and calls the kittens to nap.

## Decided by Claude, open to change
- She hides in a corner, not under the bed: the side rail is 18 cm off the floor and she would clip through it.
- The mouse goes back on the mantel each night. Where it lies is not saved.
- New save key `g.catMind` (`guests`, `spots`). Old saves simply start empty.
