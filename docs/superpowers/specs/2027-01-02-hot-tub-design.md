# The hot tub

2027-01-02. Kevin picked it from a list of upgrade ideas, asked for "some kind of short buff" for using it, and chose "faster on your feet". Everything marked (Claude) is a proposal. **Status: approved by Kevin, 2027-01-02.** See [[Wish list]].

**What it is for:** something big to save for, and a quiet moment in a busy night that pays you back.

**Not for:** staying warm (the sauna, the cold plunge, cocoa and the thermos do that already), or another chore that must be done every night.

## How it goes (Claude, apart from the buff)
1. Buy "Wood-fired hot tub" under Outdoors for 400 coins. Shop line: "Soak in it to walk faster for a while."
2. A round cedar tub stands behind the cabin, between the pond and the fire circle, with steps, a small stove and a lantern.
3. Put three pieces of firewood in the stove. In about 45 seconds the steam thickens and the water is hot. It stays hot for the night.
4. E climbs in. The view settles low over the water, tilted up to the sky. You can look around freely. E, or walking, gets you out.
5. After 10 seconds a warm chime: the buff is yours. Stay as long as you like. The night goes on meanwhile.

## The buff
- Walking and running are 20% faster for 90 seconds, counted from when you climb out.
- 2 minutes instead if a guest was in the tub with you.
- Soaking again fills it up; it never stacks. It ends with the night.
- Faint steam rises off your arms and thins out as it ends. One line on getting out: "Light on your feet for a while." No box, no timer.
- The 10 and 90 seconds and the 20% are first guesses, to be tuned by playing.

## Guests
- Up to two at a time, in plain view, shoulders above the water. They talk to each other and to you.
- They go when it is hot and all their wishes are met. In the game that is the moment a guest goes to sleep, so it is a soak before bed (found while building, 2027-01-02). It raises their rating by half a star, as the sauna does. One guest uses one or the other in a night, not both.
- Loft guests stay in, as they do for the sauna.
- **Clothes:** guests are one-piece models with their clothes painted on, so there is no swimwear. The water is milky with steam on it, and each has a towel round the shoulders, which hides it. Real swimwear would need a new model for every guest.

## Approaches
- *A fade to black, like the sauna:* cheapest, but nobody is ever seen soaking, which is the point of it. Not chosen.
- *A guest system of its own for the tub:* free in every detail, but doubles the walking, door and wish code. Not chosen.
- *Reuse the sauna's walk and add a seat in the water:* **recommended.** The walk out and back, and the rule for who goes, exist already (`potties.gd`). New: a place for two, climbing in, and a soaking pose.

## For the builder
- Place: (2.0, 0, -5.3) in the cabin's coordinates, tub about 2 m across. Free, seen in pictures: clear of the dock, the fire circle's seats and the night 7 trail..
- Upgrade `hottub` in `UpgradesData`, model through `InnDress.PLACES`, script `hot_tub.gd` beside `sauna.gd`. State for the night in `n` (logs, heat, buff seconds left).
- You sitting down: `player.gd` `sit` and `stand`. Buff: one factor in the speed line of `player.gd`.
- Guests: `Potties` takes one guest per booth today, so the tub gives it two, one per seat, which share the water. The way there goes on from the sauna's.
- Steam: `Fx.vapor`. Water: look at `liquid.gdshader` and `pond_water.gdshader` before writing a new one.
- Model: in Blender, as a kept script. Textures through `vram.sh`. Sounds (water, stove, chime, a contented sigh) from Astra.
- Check: three logs make it hot; 10 seconds give the buff and 9 do not; speed is back to normal after it; a second soak does not stack; a new night clears it; a guest gets in, out and back to their seat. Then close-up pictures for clipping: in the water, on the steps, with two guests, on a clear and a foggy night.

## Pull requests
1. The tub, heating it, you soaking, the buff.
2. Guests in it.
