class_name Recipes
extends RefCounted
## The last three (mushsoup, carrotsoup, onionsoup) are 2.0's own (Christian, 2026-12-27). A new dish also needs: its soup in blender/build_soups.py,
## its rows in guests_data.gd (LIKE_LINES, AVOID, DISH_PX, DISHES) and upgrades_data.gd, THICK in soup_pot.gd, and its icons (tools/bake_*_icons.py).
## 1.0's recipe tables ("The inn: recipes, guests, upgrades" and "First-person hands" in cabin-keeper.html), copied as
## data with the 1.0 names, plus the small helpers 1.0 keeps beside them (unlockedRecipes, basketDish, canAddIng, dishTier).

const RECIPES := {
	"soup": {"name": "Vegetable soup", "short": "Soup", "items": ["a potato", "a carrot", "an onion"], "color": 0xC9792E},
	"stew": {"name": "Hearty stew", "short": "Stew", "items": ["a turnip", "some barley", "a mushroom"], "color": 0x7A4A2A, "up": "stew"},
	"porridge": {"name": "Honey porridge", "short": "Porridge", "items": ["some oats", "a jar of honey", "a jug of milk"], "color": 0xE8D6A8, "up": "porridge"},
	"chowder": {"name": "Corn chowder", "short": "Chowder", "items": ["some corn", "a potato", "a jug of cream"], "color": 0xEFD27A, "up": "chowder"},
	"fishstew": {"name": "Fisherman's stew", "short": "Fish stew", "items": ["a fish from the pond", "a potato", "an onion"], "color": 0xD8B48A, "up": "fishstew"},
	"mushsoup": {"name": "Creamy mushroom soup", "short": "Mushroom soup", "items": ["a mushroom", "a jug of cream", "an onion"], "color": 0xB9A284, "up": "mushsoup"},
	"carrotsoup": {"name": "Honeyed carrot soup", "short": "Carrot soup", "items": ["a carrot", "a jar of honey", "a jug of cream"], "color": 0xE8741E, "up": "carrotsoup"},
	"onionsoup": {"name": "Cheesy onion soup", "short": "Onion soup", "items": ["an onion", "a jug of milk", "some barley"], "color": 0xA65A16, "up": "onionsoup"},
}
## You fill the basket by hand, one ingredient at a time, off the pantry shelves. Every recipe needs its two core
## ingredients; the third is an optional extra, which is how you cook around what a guest can't eat.
const ING := {
	"potato": {"word": "potato", "a": "a potato", "model": "Ing_potato"},
	"carrot": {"word": "carrot", "a": "a carrot", "model": "Ing_carrot"},
	"onion": {"word": "onion", "a": "an onion", "model": "Ing_onion", "avoid": "onion"},
	"turnip": {"word": "turnip", "a": "a turnip", "model": "Ing_turnip"},
	"barley": {"word": "barley", "a": "some barley", "model": "Ing_barley"},
	"mushroom": {"word": "mushroom", "a": "a mushroom", "model": "Ing_mushroom", "avoid": "mushroom"},
	"oats": {"word": "oats", "a": "some oats", "model": "Ing_oats"},
	"honey": {"word": "honey", "a": "a jar of honey", "model": "Ing_honey"},
	"milk": {"word": "milk", "a": "a jug of milk", "model": "Ing_milk", "avoid": "dairy"},
	"corn": {"word": "corn", "a": "some corn", "model": "Ing_corn"},
	"cream": {"word": "cream", "a": "a jug of cream", "model": "Ing_cream", "avoid": "dairy"},
	"fish": {"word": "fish", "a": "a fish", "model": null},
}
const RECIPE_INGS := {
	"soup": ["Ing_potato", "Ing_carrot", "Ing_onion"], "stew": ["Ing_turnip", "Ing_mushroom", "Ing_barley"],
	"porridge": ["Ing_oats", "Ing_honey", "Ing_milk"], "chowder": ["Ing_corn", "Ing_potato", "Ing_cream"],
}
const RECIPE_PARTS := {
	"soup": {"core": ["potato", "carrot"], "extra": "onion"}, "stew": {"core": ["turnip", "barley"], "extra": "mushroom"},
	"porridge": {"core": ["oats", "honey"], "extra": "milk"}, "chowder": {"core": ["corn", "potato"], "extra": "cream"},
	"fishstew": {"core": ["fish", "potato"], "extra": "onion"}, "mushsoup": {"core": ["mushroom", "cream"], "extra": "onion"},
	"carrotsoup": {"core": ["carrot", "honey"], "extra": "cream"}, "onionsoup": {"core": ["onion", "milk"], "extra": "barley"},
}
const DISH_PX := {"soup": "d_soup", "stew": "d_stew", "porridge": "porridge", "chowder": "d_chowder", "fishstew": "d_fishstew",
	"mushsoup": "d_mushsoup", "carrotsoup": "d_carrotsoup", "onionsoup": "d_onionsoup"}
const TIER_WORD := {"plain": "Plain", "good": "Good", "perfect": "Perfect"}
const TIER_LINES := {
	"plain": ["Warm, at least. Thank you.", "It is... soup. Thank you.", "Hot food is hot food. I will not complain."],
	"perfect": ["Oh. Oh, this is the best thing I have eaten all winter.", "Whatever you did to this, never stop doing it.", "I am going to tell everyone in the valley about this bowl."],
}


static func color(k) -> Color:
	return Color.hex((int(RECIPES.get(k if k else "soup", RECIPES.soup).color) << 8) | 0xFF)


static func unlocked_recipes() -> Array:
	return RECIPES.keys().filter(func(k): return not RECIPES[k].has("up") or GameState.has_up(RECIPES[k].up))


static func recipe_fits(k: String, list: Array) -> bool:
	return list.all(func(i): return i in RECIPE_PARTS[k].core or RECIPE_PARTS[k].extra == i)


## The dish a basket makes: a known recipe it fits whose core is all in. null if none.
static func basket_dish(list: Array):
	if list.is_empty():
		return null
	for k in unlocked_recipes():
		if recipe_fits(k, list) and RECIPE_PARTS[k].core.all(func(i): return i in list):
			return k
	return null


static func can_add_ing(list: Array, ing: String) -> bool:
	return ing not in list and unlocked_recipes().any(func(k): return recipe_fits(k, list + [ing]))


static func ings_word(list: Array) -> String:
	return ", ".join(list.map(func(i): return ING[i].word))


## A dish's tier: stirring stars plus seasoning. Plain, good or perfect, and guests can tell.
static func dish_tier(q, sp) -> String:
	var qq := float(q if q != null else 0)
	var s := float(sp if sp != null else 0)
	var score := qq + maxf(0.0, s) * 1.5 - (1.0 if s < 0.0 else 0.0)
	return "perfect" if score >= 4.0 else "good" if score >= 2.0 else "plain"
