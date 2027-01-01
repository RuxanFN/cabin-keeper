# Breakfast and goodbyes

2027-01-01. **Status:** not started; on the [[Wish list]] (Kevin, 2027-01-01). Go over the lines marked *(Claude's call)* with him before building. Kevin picked idea 3 from a list of new ideas, then "Play it" over a goodbye you only watch. Lines marked *(Claude's call)* were not discussed. See [[Cozy game ideas]], [[Inn layout]].

## What it is for
A night should end with people, not with a page. You made these guests warm; in the morning you give them something to eat, hear what the night meant to them, and wave them off.

- **Goals:** a short, warm, golden morning; a reason to cook pancakes and coffee; every guest leaves in front of you.
- **Not in it:** orders, patience, timers on screen, new mini-games, new recipes.
- **It has failed if:** it feels like a second evening shift, or a player who wants to get on with the day has to wait.

## Today
Bed (`NightFlow.end_night`) plays the night going by, then dawn from the porch rocker, then `_morning()` runs the tally and opens the ledger. Its button starts the next day at dawn. The guests are frozen all that time and are deleted by `Guests.clear_guests`, with their cars. Nobody is ever seen leaving.

## How the morning goes
1. **Waking.** The night goes by as now. In place of the porch rocker you open your eyes in the cabin. Low sun through the windows, birds, the fire down to embers. The guests who stayed are awake in their own seats; the snowman is out in the yard, where he slept.
2. **Breakfast.** Feed the fire, then make whatever you like. Anything you can already make and hand over counts: cocoa, cookies, soup, honey porridge, pancakes, bread, pie, coffee. Each guest takes one thing, says a line about it and adds a small tip, more for their favourite.
3. **The guest book.** A guest who has eaten gets up after a little while, signs the book by the door and says their line about the night. It is the same line the ledger shows.
4. **Goodbye.** They put their coat on their arm or take their bag, walk down to their car, turn at the gate and wave. The car backs out of its slot and drives off down the lane. Guests who came on foot walk down to the road.
5. **The ledger.** When everyone has gone, you open the guest book yourself, and that is the ledger. So it never pops up while you are stirring a pot *(Claude's call)*.

**Nobody has to wait.** E on the guest book while guests are still here asks "Send everyone off?" with two buttons. Yes: they all say goodbye and go together, and the ledger opens at once. Guests you don't feed leave by themselves after about three minutes, one at a time, just as friendly.

**Breakfast can only add.** It never lowers stars or tips, and skipping it costs nothing. What a guest cannot eat is refused kindly, as now.

**The day loses nothing.** The clock stands still near sunrise until the ledger's button, then the day starts as it does now.

## When it does not happen *(Claude's calls)*
- **Night 1:** as now, so the first lesson stays short. The first breakfast is after night 2.
- **The last night of winter:** straight to the ending, as now.
- **You were away when the night ran out:** they have left without you; the ledger opens as now.
- **Nobody stayed:** the ledger opens as now.
- **Guests you never let in** are not there in the morning.

## Approaches
- **A. A short morning you play. Chosen by Kevin.** You do something kind, so the goodbye means more. Costs leaving animations, cars that drive away, and a few minutes a night.
- **B. About 20 seconds watched from the porch.** Cheaper, but no breakfast, and it wears thin by night 10.
- **C. A full morning shift with orders.** Dropped: a second round of chores is what players complain about in cozy games.

## How it is built
- **`scripts/breakfast.gd` (`Breakfast`),** a child of `NightFlow`, owns the morning from waking to the ledger. `_cine_update` hands over to it where the porch shot starts; it calls `_morning()` when it is done. `skip_cine` and the cheats still go straight to `_morning()`.
- **The flags.** `n.over` stays true, which already stops the clock and blocks night saving. A new `n.breakfast` marks the morning. `GameState.ui_open` and `n.convoOn` go back to false so the keeper can move. Everything that reads `n.over` must be looked at: the notebook, photo mode and the map should open again at breakfast, while needs, drafts, story chats and the bed stay off.
- **Waking guests.** They are put in their seats (`pose_sit`) while the screen is black, out of the cot, the loft and the snow's quilt. No getting-up animation is needed.
- **Eating.** `Guest.receive` takes food from the seated or fed only, and counts a bowl towards quests and the night's totals. Breakfast gets its own small path: one thing a guest, its own tip, no stars, no quest events, no "already had that" from the night before.
- **Leaving.** `Guest.path_walk` walks them; each seat's way out is its `via` in `Guests.SEATS` backwards, and the way to the car is `_climb_out`'s backwards. `GuestCar` gets a `leave()`: the riders climb in, doors shut, lights on, back out along the last part of `way_in`, then forward down the lane. One car moves at a time, and it waits for anyone in its way (`blocked`). The ledger never waits for a car that is stuck.
- **The line.** `MorningTally._reviews` picks each guest's line when the tally runs. It has to be picked at waking and kept, so the book and the ledger agree.
- **Money.** The tally still runs once, when the ledger opens. Breakfast tips go in with the night's.
- **Saving.** Quit during breakfast and you come back to the last save of that night, before bed *(Claude's call: a few minutes lost, nothing paid twice)*.
- **The guest book.** A new clay model made in Blender: an open book on a small stand with a pencil, in the Entry zone, clear of the trapdoor in front of the bookcase. It stays there all day; in the evening it cannot be used.
- **Sounds** from Astra: pencil on paper, a page, a car setting off in snow if the arriving ones don't fit.
- **Words:** "cabin", never "inn". The guests' bubbles stay as they are and are not used at breakfast.

## Order of work
1. **Goodbyes:** waking in the cabin, the guest book, leaving, cars driving off, the ledger from the book. Playable by itself.
2. **Breakfast:** the food, the tips, the lines.

One pull request each.

## Checks
- `check_breakfast.gd`: a morning with everyone fed, one with nobody fed, one sent off early; each pays once, shows the same line in the book and the ledger, and leaves no guest or car behind.
- Night 1, the last night, a night that runs out on the road, and an empty night still go straight to the ledger.
- `check_nightflow.gd` still passes.
- Pictures: waking, a guest at the book, the wave at the gate, a car backing out. Look for feet through the porch, bags through doors and cars through snow banks.

## Left to the builder
How long a guest lingers after eating, the size of the tips, the exact words, where on the front wall the book stands.
