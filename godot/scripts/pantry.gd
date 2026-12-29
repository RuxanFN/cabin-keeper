class_name Pantry
extends RefCounted
## What is in the pantry, thing by thing: `g.pantry` is how many of each, and the dresser shows exactly those (cooking.gd), as the log holder does the logs.
## A basket or crate from a shop adds one of everything per basket (`add`), a thing in your cooking basket takes one (`take`).

const FULL := {"potato": 10, "carrot": 8, "onion": 9, "turnip": 6, "mushroom": 8, "corn": 6, "milk": 5, "cream": 5, "honey": 6, "oats": 5, "barley": 5}   ## a new game's, and as many as find room on the shelves: more only count
const BOUGHT := {"potatoes": ["potato", 3], "carrots": ["carrot", 4], "oats": ["oats", 1]}   ## the groceries' own names (ShopBasket.GOODS), and how many are in one
const LOW := 2


static func of(k: String) -> int:
	return int(GameState.g.pantry.get(k, 0))


static func add(baskets: int) -> void:
	for k in FULL:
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
	return Recipes.RECIPE_PARTS[dish].core.all(func(k): return not (GameState.g.get("fishBag", []) as Array).is_empty() if k == "fish" else of(k) > 0)


## The first night is over: the rest of Ada's shelves are filled too.
static func open_all() -> void:
	if GameState.g.get("shelves") == null:
		return
	GameState.g.shelves = null
	for k in FULL:
		GameState.g.pantry[k] = maxi(of(k), FULL[k])


## A save from before it was counted: `stock` baskets of food.
static func from_stock(stock: int) -> Dictionary:
	var p := {}
	for k in FULL:
		p[k] = clampi(stock, 0, FULL[k])
	return p
