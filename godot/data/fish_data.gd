class_name FishData
extends RefCounted
## The pond's fish (1.0 `FISH_TYPES`, `FISH_RARITY`, `FISH_SPEED`, `POND_FINDS`): ten kinds from the everyday perch to two
## legends. `w` is how often it bites, `pull/tugs/run/need` how hard it fights, `value` what Old Halvard pays.

const RARITY := {
	"common": {"label": "Common", "col": "#55663F"}, "uncommon": {"label": "Uncommon", "col": "#2F6A8A"},
	"rare": {"label": "Rare", "col": "#7A3A9A"}, "legendary": {"label": "Legendary", "col": "#B07A12"},
}
const TYPES := {
	"perch": {"name": "Yellow perch", "word": "a perch", "rarity": "common", "len": 0.22, "pull": 0.11, "tugs": 0.7, "run": 0.0, "need": 3.2, "value": 2, "w": 40.0,
		"desc": "Barred green and gold, with orange fins. Bites at anything, any hour."},
	"smelt": {"name": "Rainbow smelt", "word": "a smelt", "rarity": "common", "len": 0.17, "pull": 0.08, "tugs": 0.6, "run": 0.0, "need": 2.6, "value": 2, "w": 34.0,
		"desc": "A slim silver flicker with a shining stripe down its side. Smells oddly of cucumber."},
	"whitefish": {"name": "Lake whitefish", "word": "a whitefish", "rarity": "common", "len": 0.32, "pull": 0.13, "tugs": 0.8, "run": 0.1, "need": 3.8, "value": 3, "w": 28.0,
		"desc": "All silver, a humped back and a shy little mouth. Ada smoked them by the dozen."},
	"trout": {"name": "Brook trout", "word": "a brook trout", "rarity": "common", "len": 0.3, "pull": 0.15, "tugs": 0.95, "run": 0.25, "need": 4.2, "value": 3, "w": 30.0,
		"desc": "Speckled olive with a sunset belly. The pond's old faithful."},
	"grayling": {"name": "Arctic grayling", "word": "a grayling", "rarity": "uncommon", "len": 0.3, "pull": 0.15, "tugs": 1.0, "run": 0.3, "need": 4.6, "value": 6, "w": 13.0,
		"desc": "Raises a great purple sail of a fin, dotted red. Rises on clear, calm nights."},
	"burbot": {"name": "Burbot", "word": "a burbot", "rarity": "uncommon", "len": 0.44, "pull": 0.18, "tugs": 0.9, "run": 0.2, "need": 5.0, "value": 7, "w": 9.0,
		"desc": "Long, mottled and whiskered, like an eel with a beard. Only bites late at night."},
	"char": {"name": "Arctic char", "word": "an arctic char", "rarity": "rare", "len": 0.36, "pull": 0.19, "tugs": 1.15, "run": 0.4, "need": 5.2, "value": 10, "w": 7.0,
		"desc": "Slate blue with a red belly and pale spots. Comes up in storms and fog."},
	"pike": {"name": "Northern pike", "word": "a northern pike", "rarity": "rare", "len": 0.56, "pull": 0.22, "tugs": 1.35, "run": 0.55, "need": 6.0, "value": 12, "w": 5.0,
		"desc": "A duck-billed ambusher in green, rows of pale spots, and a temper. Mind your mittens."},
	"golden": {"name": "Golden trout", "word": "a GOLDEN TROUT", "rarity": "legendary", "len": 0.32, "pull": 0.24, "tugs": 1.6, "run": 0.6, "need": 5.6, "value": 25, "w": 2.2,
		"desc": "Gold as a candle flame. Hollis swears it is a myth."},
	"sturgeon": {"name": "Old Whiskers", "word": "OLD WHISKERS", "rarity": "legendary", "len": 0.72, "pull": 0.27, "tugs": 1.8, "run": 0.7, "need": 6.6, "value": 30, "w": 1.1,
		"desc": "A lake sturgeon older than the cabin, plated in bone. Ada hooked him once, in 1961."},
}
## The fishing village's bait (fishing_village.gd open_shop): `n` casts a pack, `bite` how long a bite takes, `up` who likes it and how much.
## One is used each time a fish takes it; it works at Ada's pond too.
const BAITS := {
	"worms": {"name": "Tin of worms", "word": "worms", "price": 2, "n": 8, "bite": 0.65, "up": {"perch": 1.3, "trout": 1.4, "whitefish": 1.3}},
	"minnows": {"name": "Jar of minnows", "word": "minnows", "price": 5, "n": 8, "bite": 0.75, "up": {"trout": 1.8, "char": 2.4, "pike": 3.0, "burbot": 2.2}},
	"glow": {"name": "Glow lures", "word": "glow lures", "price": 9, "n": 6, "bite": 0.7, "up": {"grayling": 2.2, "burbot": 2.0, "char": 2.6, "golden": 3.0, "sturgeon": 3.0}},
}
const ORDER := ["perch", "smelt", "whitefish", "trout", "grayling", "burbot", "char", "pike", "golden", "sturgeon"]
const SPEED := {"perch": 15.0, "trout": 20.0, "char": 26.0, "golden": 34.0}   ## how fast the fish darts across the pad
const BAG_MAX := 14
const IN_PERSON := 1.25   ## Old Halvard pays a quarter more at the table
const FINDS := {
	"boot": {"model": "Find_boot", "name": "An old boot", "text": "An old boot! Full of pond water. "},
	"bottle": {"model": "Find_bottle", "name": "A bottle with a note", "text": "A bottle with a note inside: \"If you are reading this, the trout are biting. - A., age 12.\""},
	"watch": {"model": "Find_watch", "name": "Emil's pocket watch", "text": "A brass pocket watch, engraved E. It's Emil's. Ada must have lost it off the dock years ago. It still ticks."},
}


## The bait on your hook: {kind, n}; empty when you have none. `g.bait` is {kind: casts left}, `g.baitOn` the one you bought last.
static func bait(g: Dictionary) -> Dictionary:
	var have: Dictionary = g.get("bait", {})
	var on: String = g.get("baitOn", "")
	if int(have.get(on, 0)) <= 0:
		on = ""
		for k in have:
			if int(have[k]) > 0 and BAITS.has(k):
				on = k
	return {} if on == "" else {"kind": on, "n": int(have[on])}


static func add_bait(g: Dictionary, k: String) -> void:
	var have: Dictionary = g.get_or_add("bait", {})
	have[k] = int(have.get(k, 0)) + int(BAITS[k].n)
	g["baitOn"] = k


static func price(k: String, in_person := false) -> int:
	return roundi(TYPES[k].value * (IN_PERSON if in_person else 1.0))


## 1.0 pickFish() weights: the weather, the hour and the bait change what bites. `late` = past 55% of the night.
static func weights(storm: float, late: bool, event: String, total: int, bait: bool) -> Dictionary:
	var out := {}
	for k in TYPES:
		var w: float = TYPES[k].w
		match k:
			"char":
				w *= (1.6 if late else 1.0) * (1.5 if storm > 0.7 else 1.0) * (1.4 if event in ["fog", "coldsnap"] else 1.0)
			"perch":
				w *= 1.2 if storm > 0.7 else 1.0
			"grayling":
				w *= (2.0 if event in ["calm", "clear"] else 1.0) * (0.5 if storm > 0.7 else 1.0)
			"burbot":
				w *= 2.2 if late else 0.35
			"pike":
				w *= (1.8 if (event == "fog" or storm > 0.7) else 1.0) * (1.4 if bait else 1.0)
			"sturgeon":
				if total < 12:
					w = 0.0
				w *= (3.0 if (late and event in ["calm", "fog"]) else 1.0) * (2.0 if bait else 1.0)
			"golden":
				w *= (2.5 if (storm < 0.45 or event in ["calm", "clear"]) else 1.0) * (2.0 if bait else 1.0) * (1.5 if event == "fog" else 1.0) * (0.3 if total < 4 else 1.0)
		out[k] = w
	return out
