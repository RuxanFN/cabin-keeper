class_name UpgradesData
extends RefCounted
## 1.0's UPGRADES table ("The inn: recipes, guests, upgrades" in cabin-keeper.html), copied in 1.0 order with the 1.0 ids,
## categories, prices and `need` (an upgrade that wants another one first). `desc` is one short line: what the
## player gets, in the numbers the code uses (Kevin, 2026-12-25). The five categories are
## Comfort, Kitchen, Rooms, Outdoors and Decor; a category's upgrades are not one block in the table, so the order matters
## for how the board lists them.

const UPGRADES := [
	{"id": "insul", "cat": "Comfort", "name": "Moss insulation", "cost": 30, "desc": "The cabin loses heat 15% slower."},
	{"id": "windows", "cat": "Comfort", "name": "Double windows", "cost": 50, "desc": "The cabin loses heat 25% slower."},
	{"id": "hearth", "cat": "Comfort", "name": "Bigger hearth", "cost": 70, "desc": "Firewood lasts a third longer."},
	{"id": "stove", "cat": "Comfort", "name": "Little wood stove", "cost": 140, "desc": "Adds heat on top of the fire."},
	{"id": "bigpot", "cat": "Kitchen", "name": "Big stockpot", "cost": 40, "desc": "Each pot fills 4 bowls, not 2."},
	{"id": "pot2", "cat": "Kitchen", "name": "Slow cooker", "cost": 85, "desc": "Cooks a second meal on its own."},
	{"id": "spices", "cat": "Kitchen", "name": "Spice rack", "cost": 35, "desc": "Guests tip about 20% more."},
	{"id": "stew", "cat": "Kitchen", "name": "Recipe: hearty stew", "cost": 45, "desc": "Lets you cook hearty stew."},
	{"id": "porridge", "cat": "Kitchen", "name": "Recipe: honey porridge", "cost": 30, "desc": "Lets you cook honey porridge."},
	{"id": "chowder", "cat": "Kitchen", "name": "Recipe: corn chowder", "cost": 60, "desc": "Lets you cook corn chowder."},
	{"id": "carrotsoup", "cat": "Kitchen", "name": "Recipe: carrot soup", "cost": 45, "desc": "Cook carrot soup with honey."},
	{"id": "mushsoup", "cat": "Kitchen", "name": "Recipe: mushroom soup", "cost": 50, "desc": "Cook creamy mushroom soup."},
	{"id": "onionsoup", "cat": "Kitchen", "name": "Recipe: onion soup", "cost": 65, "desc": "Cook it with cheese toast on top."},
	{"id": "cookies", "cat": "Kitchen", "name": "Cookie baking", "cost": 55, "desc": "Lets you bake cookies for guests."},
	{"id": "sugarcookie", "cat": "Kitchen", "name": "Recipe: sugar cookies", "cost": 30, "need": "cookies", "desc": "Buttery cookies with sprinkles."},
	{"id": "snickerdoodle", "cat": "Kitchen", "name": "Recipe: snickerdoodles", "cost": 40, "need": "cookies", "desc": "Cookies rolled in cinnamon sugar."},
	{"id": "gingerbread", "cat": "Kitchen", "name": "Recipe: gingerbread men", "cost": 35, "need": "cookies", "desc": "Spiced cookies with icing."},
	{"id": "fishstew", "cat": "Kitchen", "name": "Recipe: fisherman's stew", "cost": 40, "desc": "Cook stew with the fish you catch."},
	{"id": "kettle2", "cat": "Kitchen", "name": "Copper kettle", "cost": 25, "desc": "Cocoa heats up twice as fast."},
	{"id": "skillet", "cat": "Kitchen", "name": "Cast-iron skillet", "cost": 45, "desc": "Fry pancakes and fish for guests."},
	{"id": "toastfork", "cat": "Kitchen", "name": "Toasting fork", "cost": 25, "desc": "Toast snacks over the fire."},
	{"id": "bread", "cat": "Kitchen", "name": "Bread baking", "cost": 50, "need": "cookies", "desc": "Bake a loaf. Makes 5 slices."},
	{"id": "pie", "cat": "Kitchen", "name": "Berry pie", "cost": 45, "need": "cookies", "desc": "Bake a pie. Makes 4 slices."},
	{"id": "coffee", "cat": "Kitchen", "name": "Coffee mill", "cost": 40, "desc": "Brew coffee, 2 mugs at a time."},
	{"id": "cot", "cat": "Rooms", "name": "Guest cot", "cost": 60, "desc": "Room for a second guest."},
	{"id": "bench", "cat": "Rooms", "name": "Fireside bench", "cost": 110, "desc": "Room for a third guest."},
	{"id": "loft", "cat": "Rooms", "name": "Sleeping loft", "cost": 160, "desc": "Room for a fourth guest."},
	{"id": "potty2", "cat": "Rooms", "name": "Second porta-potty", "cost": 70, "desc": "Guests spend less time waiting."},
	{"id": "nookfire", "cat": "Rooms", "name": "Fireside nook", "cost": 30, "desc": "Fire lovers rate you higher."},
	{"id": "nookquiet", "cat": "Rooms", "name": "Quiet corner", "cost": 30, "desc": "Quiet guests rate you higher."},
	{"id": "nookview", "cat": "Rooms", "name": "Window seat", "cost": 25, "desc": "Snow watchers rate you higher."},
	{"id": "innsign", "cat": "Outdoors", "name": "Lantern-lit cabin sign", "cost": 60, "desc": "Some nights an extra guest comes."},
	{"id": "feeder", "cat": "Outdoors", "name": "Bird feeder", "cost": 30, "desc": "Birds come to visit your yard."},
	{"id": "telescope", "cat": "Outdoors", "name": "Brass telescope", "cost": 75, "desc": "Look at the stars on clear nights."},
	{"id": "sauna", "cat": "Outdoors", "name": "Log sauna", "cost": 120, "desc": "Guests who use it rate you higher."},
	{"id": "hottub", "cat": "Outdoors", "name": "Wood-fired hot tub", "cost": 400, "desc": "Soak in it to walk faster for a while."},
	{"id": "backpack", "cat": "Outdoors", "name": "Ada's old rucksack", "cost": 45, "desc": "Carry 7 things at once, not 5."},
	{"id": "backpack2", "cat": "Outdoors", "name": "Big trail pack", "cost": 90, "need": "backpack", "desc": "Carry 9 things at once."},
	{"id": "quilts", "cat": "Rooms", "name": "Extra quilts", "cost": 35, "desc": "Guests mind the cold less."},
	{"id": "axe", "cat": "Outdoors", "name": "Sharp axe", "cost": 30, "desc": "Logs split in one less swing."},
	{"id": "path", "cat": "Outdoors", "name": "Shoveled path", "cost": 25, "desc": "You get cold 20% slower outside."},
	{"id": "rod", "cat": "Outdoors", "name": "Ada's good rod, re-strung", "cost": 35, "desc": "Easier to hook and reel in fish."},
	{"id": "bait", "cat": "Outdoors", "name": "A tin of bait", "cost": 25, "desc": "Faster bites, more golden trout."},
	{"id": "sled", "cat": "Outdoors", "name": "Wood sled", "cost": 50, "desc": "Each log gives 5 firewood, not 3."},
	{"id": "candles", "cat": "Decor", "name": "Candles everywhere", "cost": 20, "desc": "Guests rate you a little higher."},
	{"id": "plants", "cat": "Decor", "name": "Potted plants", "cost": 20, "desc": "Guests rate you a little higher."},
	{"id": "paintings", "cat": "Decor", "name": "Paintings", "cost": 30, "desc": "Guests rate you a little higher."},
	{"id": "garland", "cat": "Decor", "name": "Pine garland", "cost": 30, "desc": "Guests rate you a little higher."},
	{"id": "lamps", "cat": "Decor", "name": "Three little lamps", "cost": 45, "desc": "Warm light in three dark corners."},
	{"id": "catbed", "cat": "Decor", "name": "Cat bed", "cost": 25, "desc": "Cat lovers rate you higher."},
]


static func cats() -> Array:
	var out: Array = []
	for u in UPGRADES:
		if u.cat not in out:
			out.append(u.cat)
	return out


static func find(id: String) -> Dictionary:
	for u in UPGRADES:
		if u.id == id:
			return u
	return {}


## 1.0: a peddler's tip puts one upgrade 40% off for a day (G.sale).
static func cost(u: Dictionary) -> int:
	return roundi(u.cost * 0.6) if GameState.g.get("sale") == u.id else int(u.cost)


static func locked(u: Dictionary) -> bool:
	return u.has("need") and not GameState.has_up(u.need)
