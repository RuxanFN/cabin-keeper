# The first night: wake the inn

Design for the new tutorial, 2026-12-26. Replaces the ten-step card tutorial. Owner: Kevin. **Approved ("Build it") and built the same day; what came out differently is under "As built".** Start page: [[Home]]. UI look: [[2026-12-20-pixel-ui-design]].

## Why

Kevin: today's tutorial is "all terrible with trash ui and not fun and not good first impression". It is a card in the middle of the screen telling you what to do, one line after another. The first night should instead be a small story you play: you arrive at a cold, dirty, empty inn and bring it back to life.

**It works when** a new player opens the inn without reading more than eight words at a time, and wants to play a second night.

## What Kevin decided

- "Wake the inn", in this order: train, platform and map, taxi to the inn, Biscuit welcomes you as you first walk in, clean up, the pantry is empty, your own car to town, groceries, fill the pantry, cook, open.
- The place is dirty, so you sweep. No furniture covers.
- A checklist. It checks itself off when a job is done, with a cozy animation.
- In the shop you pick up a basket first, then take each thing and put it in. Everything you do has an animation.
- A pixel Biscuit on the checklist is your animated helper. Cute, round, no long arms.
- All of the tutorial's UI is redone: card, marker, edge arrow, hints, later lessons, guest wishes and the guide.
- Every prompt says the right key, and E and left click both work (done apart from this, see "Prompts").

## Approaches

1. **Wake the inn (picked).** Each job visibly changes the room. Most work: new states for the inn, a shop you can shop in, a broom to use. Best first impression.
2. **Keep the steps, new cards.** Cheapest, but it is still a list of orders.
3. **Ada walks you round in person.** Warm, but you watch more than you play, and she would have to be built, voiced and animated.

## The night, beat by beat

The clock stands at 8 PM until the sign is turned, so nobody can be late and the shop cannot close.

| | You see | You do | What changes |
|---|---|---|---|
| Arrive | Train, platform, taxi, as today | Take the map, get in the taxi | The taxi leaves you at the inn. Lights off, frost, no smoke |
| 1 Say hello | Biscuit trots to the door as you open it and sits facing you | Pet Biscuit | The list unrolls and the helper hops onto it |
| 2 Light the fire | One log by the cold hearth | Put it in, light it | Light spreads over the room, the string lights blink on, blue turns to amber |
| 3 Sweep up | Dust and leaves on the floor, a broom by the door | Take the broom, hold and sweep | The broom pushes the dust ahead in a soft bank, leaves and crumbs fly. Three small patches, not the whole floor (Kevin: "so it's not much of a chore"), each with its own note; cobwebs in the corners come down with a swipe if you like; then the door swings open and a gust takes it all out (Kevin, 2026-12-26: "way more satisfying") |
| 4 Buy groceries | Empty shelves, Ada's money on one of them (20 coins), car keys by the door, car outside | Take the money, then the keys (Christian, 2027-01-01). Drive to town, take a basket, fill it, pay Walt | See "The shop" |
| 5 Fill the pantry | Your paper bag | Put each thing on its shelf | The shelves fill up one by one |
| 6 Cook soup | Potato and carrot | Chop, into the pot, stir | Steam, and the window glows |
| 7 Open the inn | The sign on the door | Turn it | Porch lights come on, the big sign drops in, the clock starts, the first guest knocks |

Filling the pantry is a row of its own, so Ada's list has seven rows (the pictures still show six). After that the normal night runs, and the first guest is taught by the helper as a second short list: let them in, ask what they want, bring the soup.

Pictures: ![[first-night-1-welcome.jpg]] ![[first-night-2-fire.jpg]] ![[first-night-3-sweep.jpg]] ![[first-night-4-car.jpg]] ![[first-night-5-grocery.jpg]] ![[first-night-6-pantry.jpg]] ![[first-night-7-open.jpg]]

They are drawn over real screenshots. In the first, Biscuit still lies with the back to you; in the game Biscuit sits up and looks at you.

## The shop

1. A stack of baskets stands inside the door. E or click: your left hand takes one by the handle and it swings into view. Until then the shelves say "Take a basket first".
2. The second list, "Groceries", replaces Ada's list: potatoes, carrots, flour, oats. Each has its own spot on the real shelves with a soft glow.
3. E or click on one: the right hand reaches out, closes on it, lifts it over the basket and lets go. It drops in and stays visible there. The row is stamped.
4. At the counter you set the basket down. Walt takes the things out one by one, the till rings, the coins go. He hands you a paper bag, the basket stays.
5. The bag comes with you. At the inn you carry it in.

Outside the first night you can shop the same way: the basket fills with whatever you take, and the counter shows the sum. The old menu at the counter stays for crates and cocoa.

## Everything has an animation

Rule: nothing pops in, out, or into a hand. New ones needed: strike a match and light the fire; take, sweep and put back the broom; take a basket; pick and drop in groceries; set the basket on the counter; Walt packing; take the bag; put it on the seat; place food on a shelf; take Ada's money; turn the sign. Each is looked at frame by frame for clipping before it counts as done.

## The helper and the list

![[first-night-tick.gif]]

- **The list** is a paper slip, top right: a box, an icon and two or three words a row. The current row is lit.
- **Biscuit** sits on a small snowy plank beside the current row. Art: 28 px head, tiny body, white mittens; poses: ![[first-night-biscuit.png]]
- **Checking off:** a soft chime; Biscuit perks up, leans over and pats the box; a paw print is stamped with a few gold specks; a line is drawn through the words; the plank slides down one row with Biscuit hopping along; the next row lights up; one short line in a bubble. About two seconds, and it never takes control away from you. Jobs done quickly after each other queue up at double speed.
- **At rest** Biscuit blinks, breathes and sways the tail, looks toward the next thing now and then, and falls asleep when you take your time. Any progress wakes Biscuit.
- **Bubbles** are at most four words, only when a job starts or when you are stuck. Their voice is a short meow, not babble.
- **The slip folds** to the current row after six seconds, so the view stays free, and unfolds for each stamp. Tab opens it at any time.
- **After the first night** the same slip and helper show the later lessons, one row at a time, and guest wishes. Off in Settings: "Helper".

## If you get stuck

Nothing for 25 seconds: the thing you need glows. After 45: the helper says where ("By the door!"). After 75: the real Biscuit gets up and walks there, if the walk works from where Biscuit is; otherwise the glow gets a small arrow at the screen's edge. Never a card in the middle.

## Prompts

A small tag on the thing itself: key E, the mouse, and at most three words; "Hold" is said when you must hold. In the driver's seat only E is shown, because a click there is a sip from the thermos.

The keys themselves were fixed first, on their own: the shovel, snow brush and window cloth now also work with E; the pump, pot, kettle, cat and car repairs also by holding click; the bobber by click; and a frosty window offers the cloth, not the curtains.

## Milestones and guide

- A snowy hanging sign drops in twice, for "The fire is lit" and "The inn is open", with a small inn on it that lights up as the real one does.
- The guide becomes picture cards, eight a page: a picture, a name, the key, two or three words. ![[first-night-8-guide.jpg]]

## Later lessons

Same slip, one row, only when the thing comes up and at most one a night. The five that can never appear today (frost, mail, porch snow, porta-potty, sauna) get a real moment: the first frosty window, the first raised mailbox flag, the first deep porch, the first flies, the day the sauna is bought.

## Nothing may trap you

- **Money:** what Ada left pays for exactly the list. Coins spent on something else on the first night: Walt says Ada has paid already.
- **Food:** the pantry starts at 0 only in a new game that plays the first night. Skipping it gives the usual 10.
- **Car:** full tank, no stall, no flat, no stuck door on this trip. Lost or stuck: the pause menu's way home works as always.
- **Leaving without the bag:** Walt calls after you; it waits on the counter.
- **Saving:** each finished job is saved, and loading puts the inn back in that state.
- **Old saves:** anyone past the old tutorial never sees this. Someone in the middle of it starts at the first job not yet done.
- **Skipping:** T skips a job and does its work for you; holding T skips the night and gives a clean, warm, stocked inn. Both are named in the pause menu, not on the list.

## Sound

From Codex's sound generator, not code: match, fire catching, broom strokes (three), basket creak, item into basket (soft and hard), till, paper bag, shelf thud, paw stamp, sign on its chains, and three short helper meows. Grandma Ada in the opening and the taxi driver get their babble voices; today both are silent.

## Not in this

No furniture covers, no fail states, no new town places, no new guest models, no hearts.

## My calls, to check

- 20 coins from Ada, loose change on the shelf and not an envelope (Christian, 2027-01-01), and the four things on the list.
- A paw print instead of a tick.
- The list folds away after six seconds.
- Shopping from the shelves stays in the game after the first night.
- Fire before sweeping, so you sweep in warm light.

## As built

- **Walt rings you up (Kevin, 2026-12-26):** you put the basket on the counter, Walt lifts out each thing, keys it into the till and bags it, the flag shows the sum, you pay, Walt takes the coins and hands you the bag.
- The bag's print is flat on the paper, like a real bag (Kevin, 2026-12-26).
- All lettering on the shop's things is flat, nothing sticks out (Kevin, 2026-12-26).
- Pruitt's has its own market basket, not the inn's (Kevin, 2026-12-26).
- Walt talks while ringing you up: a hello, a word about the things, the sum, a goodbye (Kevin, 2026-12-26).
- Each thing costs 5 coins. On the first night the four fill eight pantry baskets, later one each.
- The prompt stays under the crosshair, not on the thing.
- The pointer over the thing is there from the start; the bubble and the arrow come at 25 s, the real Biscuit at 70 s.
- The bag rides along with you, not on the passenger seat.
- "Replay the tutorial" is soup and a guest: it never takes your things away.
- The old lessons on splitting wood and reading Ada's note left the first night. Wood has its own lesson, when you run out.
- Porch snow has no lesson of its own beyond "Snow"; an animal at the steps, a crate, a frosty window, flies and the sauna do.

## For the builder

- Replaces `scripts/tutorial.gd`, `tutorial_steps.gd`, `tutorial_card.gd`, `data/tutorial_data.gd`, `ui/guide_screen.gd`. `GameState.tut_active()` is read by the fire, guests, night clock, night flow and the inn: keep it true until the sign is turned.
- Reuse: the hand basket and loose items in `cooking.gd` (`_build_basket`, `Loose.fill`), `broom.glb`, the "clean where you brush" map of `car_brush.gd`, the `togo` pile that fills the pantry (`town_food.gd`, `visitors.gd`), `Hands.carried`, `Usable`.
- The town is Christian's. The shop part is one small pull request of its own, agreed with them first.
- Order: 1 the slip and helper, 2 waking the inn (fire, dirt, broom), 3 the shop, 4 pantry, cooking and opening, 5 lessons, wishes and guide, 6 sounds and polish. Each is playable and has its part in `--inn --check`.
- Checks: the whole night played by the autopilot, each skip, a save and load at each job, and the traps above.
