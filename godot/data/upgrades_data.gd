class_name UpgradesData
extends RefCounted
## 1.0's UPGRADES table ("The inn: recipes, guests, upgrades" in cabin-keeper.html), copied in 1.0 order with the 1.0 ids,
## categories, names, prices, wording and `need` (an upgrade that wants another one first). The five categories are
## Comfort, Kitchen, Rooms, Outdoors and Decor; a category's upgrades are not one block in the table, so the order matters
## for how the board lists them.

const UPGRADES := [
	{"id": "insul", "cat": "Comfort", "name": "Moss insulation", "cost": 30, "desc": "Heat leaks 15% slower, fewer drafts."},
	{"id": "windows", "cat": "Comfort", "name": "Double windows", "cost": 50, "desc": "The cabin loses heat 25% slower."},
	{"id": "hearth", "cat": "Comfort", "name": "Bigger hearth", "cost": 70, "desc": "The fire burns 25% longer."},
	{"id": "stove", "cat": "Comfort", "name": "Little wood stove", "cost": 140, "desc": "A second heat source in the corner."},
	{"id": "bigpot", "cat": "Kitchen", "name": "Big stockpot", "cost": 40, "desc": "Each pot serves 4 bowls instead of 2."},
	{"id": "pot2", "cat": "Kitchen", "name": "Second pot: the slow cooker", "cost": 85, "desc": "A second pot that cooks itself. No stir bonus."},
	{"id": "spices", "cat": "Kitchen", "name": "Spice rack", "cost": 35, "desc": "Tastier food. Guests tip 30% more."},
	{"id": "stew", "cat": "Kitchen", "name": "Recipe: hearty stew", "cost": 45, "desc": "Turnips, barley, mushrooms. Hollis's favorite."},
	{"id": "porridge", "cat": "Kitchen", "name": "Recipe: honey porridge", "cost": 30, "desc": "Oats, honey, milk. Sweet and simple."},
	{"id": "chowder", "cat": "Kitchen", "name": "Recipe: corn chowder", "cost": 60, "desc": "Corn, potato, cream. A crowd pleaser."},
	{"id": "cookies", "cat": "Kitchen", "name": "Cookie baking", "cost": 55, "desc": "Bake cookies. Guests rate and tip more."},
	{"id": "sugarcookie", "cat": "Kitchen", "name": "Recipe: sugar cookies", "cost": 30, "need": "cookies", "desc": "Buttery, with sprinkles. Kids love them."},
	{"id": "snickerdoodle", "cat": "Kitchen", "name": "Recipe: snickerdoodles", "cost": 40, "need": "cookies", "desc": "Cinnamon sugar, crackled top."},
	{"id": "gingerbread", "cat": "Kitchen", "name": "Recipe: gingerbread men", "cost": 35, "need": "cookies", "desc": "Spiced and iced. Very wintry."},
	{"id": "fishstew", "cat": "Kitchen", "name": "Recipe: fisherman's stew", "cost": 40, "desc": "Pond fish, potato, onion."},
	{"id": "kettle2", "cat": "Kitchen", "name": "Copper kettle", "cost": 25, "desc": "Cocoa is ready twice as fast."},
	{"id": "skillet", "cat": "Kitchen", "name": "Cast-iron skillet", "cost": 45, "desc": "Flip pancakes and fry pond fish. A quick supper."},
	{"id": "toastfork", "cat": "Kitchen", "name": "Toasting fork", "cost": 25, "desc": "Cheese toast, sausages, marshmallows over the fire."},
	{"id": "bread", "cat": "Kitchen", "name": "Bread baking", "cost": 50, "need": "cookies", "desc": "Knead, let it rise, score, bake. Five slices."},
	{"id": "pie", "cat": "Kitchen", "name": "Berry pie", "cost": 45, "need": "cookies", "desc": "Weave the lattice, crimp the edge. Four slices."},
	{"id": "coffee", "cat": "Kitchen", "name": "Coffee mill", "cost": 40, "desc": "Grind the beans, pour it slowly. Two mugs."},
	{"id": "cot", "cat": "Rooms", "name": "Guest cot", "cost": 60, "desc": "Room for a second guest each night."},
	{"id": "bench", "cat": "Rooms", "name": "Fireside bench", "cost": 110, "desc": "Room for a third guest."},
	{"id": "loft", "cat": "Rooms", "name": "Sleeping loft", "cost": 160, "desc": "A fourth bed up a ladder over yours."},
	{"id": "potty2", "cat": "Rooms", "name": "Second porta-potty", "cost": 70, "desc": "Less waiting, cleaner for longer."},
	{"id": "nookfire", "cat": "Rooms", "name": "Fireside nook", "cost": 30, "desc": "Footstool and lamp. Fire lovers adore it."},
	{"id": "nookquiet", "cat": "Rooms", "name": "Quiet corner", "cost": 30, "desc": "A bookshelf by the cot. For quiet guests."},
	{"id": "nookview", "cat": "Rooms", "name": "Window seat", "cost": 25, "desc": "For guests who like to watch the snow."},
	{"id": "innsign", "cat": "Outdoors", "name": "Lantern-lit inn sign", "cost": 60, "desc": "Late travelers see it. Some nights one more knocks."},
	{"id": "feeder", "cat": "Outdoors", "name": "Bird feeder", "cost": 30, "desc": "The chickadees like it a lot."},
	{"id": "telescope", "cat": "Outdoors", "name": "Brass telescope", "cost": 75, "desc": "For the yard. Find Ada's six constellations on clear nights."},
	{"id": "sauna", "cat": "Outdoors", "name": "Log sauna", "cost": 120, "desc": "Out back by the pond. Guests love a steam. Dare the ice hole after."},
	{"id": "backpack", "cat": "Outdoors", "name": "Ada's old rucksack", "cost": 45, "desc": "Carry two things at once."},
	{"id": "backpack2", "cat": "Outdoors", "name": "Big trail pack", "cost": 90, "need": "backpack", "desc": "Carry three things at once."},
	{"id": "quilts", "cat": "Rooms", "name": "Extra quilts", "cost": 35, "desc": "Guests stay happy when it gets chilly."},
	{"id": "axe", "cat": "Outdoors", "name": "Sharp axe", "cost": 30, "desc": "One less swing to split a log."},
	{"id": "path", "cat": "Outdoors", "name": "Shoveled path", "cost": 25, "desc": "You get cold 30% slower outside."},
	{"id": "rod", "cat": "Outdoors", "name": "Ada's good rod, re-strung", "cost": 35, "desc": "Wider reel zone, longer to set the hook."},
	{"id": "bait", "cat": "Outdoors", "name": "A tin of bait", "cost": 25, "desc": "Faster bites, more golden trout."},
	{"id": "sled", "cat": "Outdoors", "name": "Wood sled", "cost": 50, "desc": "Each log splits into 5 pieces instead of 3."},
	{"id": "candles", "cat": "Decor", "name": "Candles everywhere", "cost": 20, "desc": "Cozier rooms. Guests rate a little higher."},
	{"id": "plants", "cat": "Decor", "name": "Potted plants", "cost": 20, "desc": "A bit of green. Guests rate a little higher."},
	{"id": "paintings", "cat": "Decor", "name": "Paintings", "cost": 30, "desc": "Mountains in frames. Guests rate a little higher."},
	{"id": "garland", "cat": "Decor", "name": "Pine garland", "cost": 30, "desc": "Over the mantel. Guests rate a little higher."},
	{"id": "catbed", "cat": "Decor", "name": "Cat bed", "cost": 25, "desc": "Biscuit gets her own bed. Cat lovers adore it."},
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
