class_name GemData
extends RefCounted
## Glimmer Hollow's gems (crystal_mine.gd): ten kinds from everyday quartz to one legend. `w` is how often a vein holds it, `value` what the
## trader pays for it well cut (a perfect cut half as much again, a rough stone half), `cut` its model in mine_gems.glb.
## The save: `gemBag` what is in your pocket [{k, q}] (q "" rough, "plain", "good", "perfect"), `geodes` whole ones, `gems` {found, best, total, sold},
## `crystalDecor` what was made for the inn, `mineDay` the veins worked today.

const TYPES := {
	"quartz": {"name": "Clear quartz", "word": "a clear quartz", "rarity": "common", "value": 3, "w": 40.0, "cut": "round", "col": Color("dfeaf2"),
		"desc": "Clean as pond ice. The first thing anyone finds down here."},
	"amethyst": {"name": "Amethyst", "word": "an amethyst", "rarity": "common", "value": 4, "w": 34.0, "cut": "oval", "col": Color("9a62d8"),
		"desc": "Dusk, kept in a stone. The hollow is full of it."},
	"citrine": {"name": "Citrine", "word": "a citrine", "rarity": "common", "value": 4, "w": 28.0, "cut": "emerald", "col": Color("eab23c"),
		"desc": "Honey yellow. Warm to look at on a cold shift."},
	"garnet": {"name": "Garnet", "word": "a garnet", "rarity": "common", "value": 5, "w": 24.0, "cut": "round", "col": Color("b0263a"),
		"desc": "Dark as mulled wine until you hold it to a lantern."},
	"aquamarine": {"name": "Aquamarine", "word": "an aquamarine", "rarity": "uncommon", "value": 9, "w": 12.0, "cut": "emerald", "col": Color("6cc6d8"),
		"desc": "The colour of the lake under the mountain."},
	"topaz": {"name": "Fire topaz", "word": "a fire topaz", "rarity": "uncommon", "value": 10, "w": 10.0, "cut": "square", "col": Color("f0843a"),
		"desc": "An ember that never goes out."},
	"emerald": {"name": "Pine emerald", "word": "a pine emerald", "rarity": "rare", "value": 16, "w": 5.0, "cut": "emerald", "col": Color("2f9e5e"),
		"desc": "Deep green, with a tiny forest of flaws inside."},
	"sapphire": {"name": "Winter sapphire", "word": "a winter sapphire", "rarity": "rare", "value": 18, "w": 4.5, "cut": "oval", "col": Color("3a62c8"),
		"desc": "Blue as the hour before snow."},
	"rosestar": {"name": "Rose star", "word": "a rose star", "rarity": "rare", "value": 20, "w": 3.5, "cut": "star", "col": Color("ec7fa6"),
		"desc": "Turn it under a lamp and a six-pointed star follows you round."},
	"glimmer": {"name": "The Glimmer", "word": "THE GLIMMER", "rarity": "legendary", "value": 45, "w": 1.0, "cut": "star", "col": Color("b8f4e4"),
		"desc": "It shines with the lanterns out. Dunstan says he saw one once, and nobody believed him."},
}
const ORDER := ["quartz", "amethyst", "citrine", "garnet", "aquamarine", "topaz", "emerald", "sapphire", "rosestar", "glimmer"]
const CUT_K := {"": 0.5, "plain": 0.75, "good": 1.0, "perfect": 1.5}
const CUT_WORD := {"": "rough", "plain": "plainly cut", "good": "well cut", "perfect": "perfectly cut"}
## What the trader sets for the inn out of what you bring: `stones` cut gems, `geodes` whole geodes. Movable like the potted plants (decor.gd).
const DECOR := {
	"Crystal_lamp": {"name": "Crystal night lamp", "word": "the crystal lamp", "stones": 3, "geodes": 0, "price": 12},
	"Crystal_geode": {"name": "Open geode for a shelf", "word": "the geode", "stones": 0, "geodes": 1, "price": 5},
	"Crystal_cluster": {"name": "Crystal cluster, glowing", "word": "the crystal cluster", "stones": 5, "geodes": 1, "price": 25},
}


static func bag() -> Array:
	if not GameState.g.has("gemBag"):
		GameState.g["gemBag"] = []
	return GameState.g.gemBag


static func book() -> Dictionary:
	if not GameState.g.has("gems"):
		GameState.g["gems"] = {"found": {}, "best": {}, "total": 0, "sold": 0}
	return GameState.g.gems


## A gem out of the rock. `luck` 0..1 leans toward the rarer ones.
static func roll(rng: RandomNumberGenerator, luck := 0.0) -> String:
	var up := {"common": 1.0, "uncommon": 1.0 + luck * 1.5, "rare": 1.0 + luck * 3.0, "legendary": 1.0 + luck * 4.0}
	var sum := 0.0
	for k in ORDER:
		sum += TYPES[k].w * up[TYPES[k].rarity]
	var at := rng.randf() * sum
	for k in ORDER:
		at -= TYPES[k].w * up[TYPES[k].rarity]
		if at <= 0.0:
			return k
	return ORDER[0]


## Into your pocket, rough. True the first time you ever find one.
static func find(k: String) -> bool:
	bag().append({"k": k, "q": ""})
	var b := book()
	b.total = int(b.total) + 1
	b.found[k] = int(b.found.get(k, 0)) + 1
	return b.found[k] == 1


static func value(s: Dictionary) -> int:
	return maxi(1, roundi(TYPES[s.k].value * CUT_K[s.q]))


static func worth() -> int:
	return bag().reduce(func(a, s): return a + value(s), 0)


## The next stone to cut, the best first; -1 with no rough ones.
static func next_rough() -> int:
	var best := -1
	for i in bag().size():
		if bag()[i].q == "" and (best < 0 or TYPES[bag()[i].k].value > TYPES[bag()[best].k].value):
			best = i
	return best


static func cut(i: int, q: String) -> void:
	bag()[i].q = q
	var b := book()
	var k: String = bag()[i].k
	if CUT_K[q] > CUT_K[b.best.get(k, "")]:
		b.best[k] = q


## Why the trader can't set `key` for you now, "" if they can.
static func short_of(key: String) -> String:
	var D: Dictionary = DECOR[key]
	var cut_ := bag().filter(func(s): return s.q != "").size()
	if cut_ < D.stones:
		return "That takes %d cut gems. You have %d." % [D.stones, cut_]
	if int(GameState.g.get("geodes", 0)) < D.geodes:
		return "That takes a whole geode."
	return ""


## Uses up the cheapest cut stones and the geodes.
static func make(key: String) -> void:
	var D: Dictionary = DECOR[key]
	var cut_ := bag().filter(func(s): return s.q != "")
	cut_.sort_custom(func(a, b): return value(a) < value(b))
	for i in D.stones:
		bag().remove_at(bag().find(cut_[i]))
	GameState.g["geodes"] = int(GameState.g.get("geodes", 0)) - D.geodes
	var own: Dictionary = GameState.g.get("crystalDecor", {})
	own[key] = true
	GameState.g["crystalDecor"] = own
