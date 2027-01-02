class_name Pantry
extends RefCounted
## What is in the pantry, thing by thing: `g.pantry` is how many of each, and the dresser shows exactly those (cooking.gd), as the log holder does the logs.
## A basket or crate from a shop adds one of everything your recipes use per basket (`add`: a new recipe starts with none of its own things), a thing in your cooking basket takes one (`take`).

const FULL := {"potato": 10, "carrot": 8, "onion": 9, "turnip": 6, "mushroom": 8, "corn": 6, "milk": 5, "cream": 5, "honey": 6, "oats": 5, "barley": 5}   ## a new game's, and as many as find room on the shelves: more only count
const BOUGHT := {"potatoes": ["potato", 3], "carrots": ["carrot", 4], "oats": ["oats", 1], "turnip": ["turnip", 1], "onions": ["onion", 2], "mushrooms": ["mushroom", 2],
	"corn": ["corn", 2], "milk": ["milk", 1], "cream": ["cream", 1], "honey": ["honey", 1], "barley": ["barley", 1]}   ## the groceries' own names (ShopBasket.GOODS), and how many are in one
const LOW := 2


static func of(k: String) -> int:
	return int(GameState.g.pantry.get(k, 0))


static func add(baskets: int) -> void:
	for k in used():
		GameState.g.pantry[k] = of(k) + baskets


static func put(groceries: String) -> void:
	if BOUGHT.has(groceries):
		var b: Array = BOUGHT[groceries]
		GameState.g.pantry[b[0]] = of(b[0]) + b[1]


static func take(k: String) -> bool:
	if of(k) <= 0:
		return false
	GameState.g.pantry[k] = of(k) - 1
	return true


static func bare() -> bool:
	return FULL.keys().all(func(k): return of(k) <= 0)


## Everything the dish cannot do without is here (fish are in the pail).
static func can_make(dish: String) -> bool:
	return missing(dish).is_empty()


## What the dish cannot do without and you have none of.
static func missing(dish: String) -> Array:
	return Recipes.RECIPE_PARTS[dish].core.filter(func(k): return (GameState.g.get("fishBag", []) as Array).is_empty() if k == "fish" else of(k) <= 0)


## Everything the recipes you know can use, but fish.
static func used() -> Array:
	var dishes := Recipes.unlocked_recipes()
	return FULL.keys().filter(func(k): return dishes.any(func(d): return k in Recipes.RECIPE_PARTS[d].core or k == Recipes.RECIPE_PARTS[d].extra))


## The shopping list: what is running out, of the things your recipes use, the emptiest first.
static func to_buy() -> Array:
	var out: Array = used().filter(func(k): return of(k) <= LOW)
	out.sort_custom(func(a, b): return of(a) < of(b))
	return out


## Time to go to the grocery: a dish you know cannot be made for want of something Walt sells, and on the first night Ada's list.
static func due() -> bool:
	if WakeState.on():
		return not WakeState.did("bought")
	return Recipes.unlocked_recipes().any(func(d): return missing(d).any(func(k): return k != "fish"))


## The first night is over: flour and cocoa stand there too. What else is on the shelves is what was bought.
static func open_all() -> void:
	GameState.g.shelves = null


## A save from before it was counted: `stock` baskets of food.
static func from_stock(stock: int) -> Dictionary:
	var p := {}
	for k in FULL:
		p[k] = clampi(stock, 0, FULL[k])
	return p
