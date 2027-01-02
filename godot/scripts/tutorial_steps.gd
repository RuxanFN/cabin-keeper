class_name TutorialSteps
extends RefCounted
## What the helper's slip says (tutorial.gd shows it): the lists of the first night, the guests' wishes and the later lessons. A row is
## {key, icon, text, say, help, at, done}: `text` two or three words on the slip, `say` what Biscuit says when it starts (a String or a Callable, a
## few words), `help` what it says when you have been at it for a while, `at` where the pointer hangs (the inn's own space, null for none).
## `T` is the Tutorial node; this file holds no state. Lessons in NEED wait until their system exists (Tutorial.have).

const DOOR_AT := Vector3(2, 2.3, 3.1)
const SIGN_AT := Vector3(2, 1.9, 3.3)
const KETTLE_AT := Vector3(-1.02, .75, -2.18)
const POT_AT := Vector3(.38, 1.1, -2.5)
const HEARTH_AT := Vector3(0, 1.0, -2.5)
const PANTRY_AT := Vector3(-2.21, 1.35, -2.5)
const OVEN_AT := Vector3(1.02, .6, -2.18)
const BED_AT := Vector3(3.35, 1.15, .55)
const SOUP_CORE := ["potato", "carrot"]   # 1.0 RECIPE_PARTS.soup.core


## What Biscuit calls them: Halvard for Old Halvard, all of Mr. Flurry.
static func short(nm: String) -> String:
	var w := nm.split(" ")
	if w[0] == "Old" and w.size() > 1:
		return w[1]
	return nm if w[0] in ["Mr.", "Dr.", "Captain", "Sir", "The"] else w[0]


static func soup_need(T) -> Array:
	var b: Array = T.n().get("basket", [])
	return SOUP_CORE.filter(func(k): return not b.has(k))


static func _row(key: String, icon: String, text, say, help, at: Callable, done: Callable) -> Dictionary:
	return {"key": key, "icon": icon, "text": text, "say": say, "help": help, "at": at, "done": done}


## From the platform to the inn's front door.
static func arrive(T) -> Array:
	return [
		_row("map", "it_map", "Take a town map", "", "", func(): return T.map_stand() if T.taxi() else null, func(): return T.g().hasMap or T.taxi() == null),
		_row("taxi", "it_taxi", "Take the taxi", "", "", func():
				var x: Taxi = T.taxi()
				return T.inn.to_local(x.use.global_position + Vector3.UP * 1.3) if x and x.state == "wait" else null, func(): return T.taxi() == null),
		_row("inside", "it_door", "Go inside", "", "", func(): return DOOR_AT if T.taxi() == null else null, func(): return T.taxi() == null and not T.outside()),
	]


## Ada's list: the inn comes back to life (wake.gd does the work and knows what is done).
static func ada(T) -> Array:
	var n: Dictionary = T.n()
	return [
		_row("hello", "it_paw", "Say hello", "Hello! It's me!", "Down here! Pet me!", func(): return T.cat_at(.75), func(): return Wake.did("hello")),
		_row("fire", "it_flame", "Light the fire", func(): return "Now a match!" if Wake.inst.log_in() else ("Throw it in!" if int(n.wood) > 0 else "Brr! One log left"),
			func(): return "Look at the hearth" if Wake.inst.log_in() or int(n.wood) > 0 else "Pick the log up",
			func(): return HEARTH_AT if Wake.inst.log_in() or int(n.wood) > 0 else Wake.LOG_AT + Vector3.UP * 0.35, func(): return Wake.did("fire")),
		_row("swept", "it_broom", func(): return "Sweep up %d/%d" % [Wake.inst.dust.done(), FloorDust.DRIFTS.size()] if Wake.inst.dust and Wake.inst.dust.done() else "Sweep up", func(): return "Hold and sweep!" if n.get("broom", false) else "So much dust!", func(): return "Sweep the glowing spots" if n.get("broom", false) else "Broom's by the door",
			func(): return Wake.inst.dusty() if n.get("broom", false) else Wake.BROOM_AT + Vector3.UP * 1.45, func(): return Wake.did("swept")),
		_row("shoveled", "it_shovel", func(): return "Shovel the porch" if Wake.inst.snow_left() == "porch" and not Wake.did("shoveled") else "Shovel the path", func(): return "Hold and dig!" if T.g().hasShovel else "Now the snow outside!", func(): return "Look down and hold" if T.g().hasShovel else "Shovel's by the door",
			func(): return DOOR_AT if not T.outside() else (T.inn.get_node("PorchSnow").deepest(Wake.inst.snow_left()) if T.g().hasShovel and Wake.inst.snow_left() != "" else ToolSpots.SHOVEL_AT + Vector3.UP * 1.5), func(): return Wake.did("shoveled")),
		_row("envelope", "it_coin", "Take Ada's money", "Ada left us money!", "Look in the pantry", func(): return PANTRY_AT, func(): return Wake.did("envelope")),
		_row("keys", "it_keys", "Take the car keys", "We need food. To town!", "Keys by the door", func(): return Wake.HOOK_AT + Vector3(0, 0.25, -0.1), func(): return Wake.did("keys")),
		_row("engine", "it_wrench", func(): return "Start the truck" if T.hood_at() == null else "Fix the engine", func(): return "Off to town!" if T.hood_at() == null else "Uh-oh. Pop the hood!",
			func(): return "Take the car outside" if T.hood_at() == null else ("Get out, E on the hood" if T.driving() else "E on the hood"),
			func(): return T.to_town() if T.hood_at() == null else T.hood_at(), func(): return Wake.did("engine")),
		_row("bought", "it_basket", "Buy groceries", func(): return "Off to town!" if not T.in_town() else "Walt's shop is open",
			func(): return "Take the car outside" if not T.in_town() else "Follow the arrow",
			func(): return T.to_town(), func(): return Wake.did("bought")),
		_row("stocked", "it_pantry", "Fill the pantry", func(): return "Home, with food!" if T.in_town() else "On the shelves!", func(): return "Drive us home" if T.in_town() else "Bag to the pantry",
			func(): return T.to_home() if T.in_town() else PANTRY_AT, func(): return Wake.did("stocked")),
		_soup_row(T, func(): return Wake.did("cooked")),
		_row("open", "it_house", "Open the cabin", func(): return "Turn the door sign!" if T.outside() else "Out to the porch!", "Outside, on the door", func(): return SIGN_AT if T.outside() else DOOR_AT, func(): return Wake.did("open")),
	]


static func _soup_row(T, done: Callable) -> Dictionary:
	var n: Dictionary = T.n()
	return _row("soup", "it_soup", "Cook soup", func():
			if n.veg:
				return "Hold: into the pot!" if n.get("cutUp") else "Chop it up!"
			if n.pot != "empty":
				return "Slow circles!" if T.stirring() else "Hold to stir"
			var need := soup_need(T)
			var b: Array = n.get("basket", [])
			if not b.is_empty() and Recipes.basket_dish(b + need) == null:
				return "That's not for soup"
			return "Potato and carrot!" if need.size() != 1 else "Now a %s!" % need[0],
		func():
			if n.veg:
				return "Hold, brush it in" if n.get("cutUp") else "Block by the fire"
			return "Hold on the pot" if n.pot != "empty" else "They're in the pantry",
		func(): return (POT_AT if n.get("cutUp") else Cooking.BLOCK_AT) if n.veg else (POT_AT if n.pot != "empty" else PANTRY_AT), done)


## In the grocery: Walt's shelves, then Walt.
static func groceries(T) -> Array:
	var c: ShopBasket = T.cart()
	var out := [_row("basket", "it_basket", "Take a basket", "Basket first!", "Right of the door", func(): return T.shop_at(ShopBasket.STACK + Vector3.UP * 0.55), func(): return c.have or not c.taken.is_empty() or c.paying() or Wake.did("bought"))]
	for k in ShopBasket.LIST:
		out.append(_row(k, "it_" + {"potatoes": "potato", "carrots": "carrot"}.get(k, k), k.capitalize(), "", func(): return "See the arrow?", func(): return T.shop_at(ShopBasket.GOODS[k].at + Vector3.UP * 0.35), func(): return k in c.taken or c.got(k) or c.paying()))
	out.append(_row("walt", "it_coin", "Pay Walt", func(): return "Take the bag!" if c.till and c.till.state == "take" else "Now to Walt!", "Look at the counter", func(): return T.shop_at(Vector3(0.2, 1.9, -5.0)), func(): return Wake.did("bought")))
	return out


## The first guest. `again`: the tutorial replayed, on any night, starts with a pot of soup.
static func guest(T, again := false) -> Array:
	var n: Dictionary = T.n()
	var out := []
	if again:
		out.append(_soup_row(T, func(): return n.pot == "ready" or n.pot == "cooking" and n.get("stirred", false) or n.bowl))
	var nm := func() -> String: return short(T.guest().data.name)
	out.append(_row("let_in", "it_door", func(): return "Wait for a knock" if T.guests.guests.all(func(x): return x.state == "none") else "Let them in", func(): return "Someone's here!" if T.any_knocking() else "They're on their way!", func(): return "Open the front door" if T.any_knocking() else "You'll hear them", func(): return DOOR_AT if T.any_knocking() else null,
		func(): return T.guests.guests.any(func(x): return x.state in ["arriving", "sitting", "fed", "asleep"])))
	out.append(_row("ask", "it_chat", "Ask what they'd like", func(): return "Say hi to %s!" % nm.call(), "Walk up and talk", func(): return T.guest_at(T.guest()),
		func():
			var g = T.guest()
			return g.state in ["fed", "asleep"] or (g.talked and g.speech == null and not T.reading())))
	out.append(_row("soup_out", "it_soup", "Bring the soup", func():
			if n.bowl:
				return "For %s!" % nm.call()
			return "Fill a bowl!" if n.pot == "ready" else ("Almost cooked" if n.pot == "cooking" and n.fire >= 25.0 else ("More wood, please" if n.pot == "cooking" else "We need more soup")),
		func():
			if n.bowl:
				return "Bowl in hand? Q" if n.get("sel") != "bowl" else "Look at %s" % nm.call()
			return "Look at the pot",
		func(): return T.guest_at(T.guest()) if n.bowl else ((HEARTH_AT if n.pot == "cooking" and n.fire < 25.0 else POT_AT) if n.pot != "empty" else PANTRY_AT),
		func(): return T.guest().state in ["fed", "asleep"]))
	return out


## One kind of guest wish, the first time a guest has it.
static func wish(T, g, k: String) -> Array:
	var n: Dictionary = T.n()
	var nm: String = short(g.data.name)
	var at := func(): return T.guest_at(g)
	var open := func(): return g.pending().has(k)
	var over := func(): return not open.call()
	var bring := func(icon: String, text: String) -> Dictionary: return _row("give", icon, text, "For %s!" % nm, "Walk up to %s" % nm, at, over)
	match k:
		"cold":
			return [_row("quilt", "it_blanket", "Take a quilt", "%s is freezing!" % nm, "Chest by the door", func(): return Vector3(.38, .85, 2.68), func(): return n.blanket or over.call()),
				bring.call("it_chat", "Wrap up " + nm)]
		"cocoa":
			return [_row("kettle", "it_cup", "Put the kettle on", "Cocoa for %s!" % nm, "Left of the fire", func(): return KETTLE_AT, func(): return n.kettle != "empty" or n.cup or over.call()),
				_row("pour", "it_cup", "Pour the cocoa", "Wait for the whistle", "Hold, stop at gold", func(): return KETTLE_AT, func(): return n.cup or over.call()),
				bring.call("it_chat", "Bring it to " + nm)]
		"cat":
			return [_row("lift", "it_paw", "Pick up " + T.cat_name(), "%s wants me!" % nm, "Hold on me!", func(): return T.cat_at(.7), func(): return T.cat_carried() or over.call()),
				bring.call("it_chat", "Over to " + nm)]
		"sweet":
			var ask := [_row("ask", "it_chat", "Ask what's wrong", "%s looks sad" % nm, "Walk up and talk", at, func(): return not StoryNights.no_recipe() or over.call())] if g.data.get("homesick", false) else []
			if g.data.get("homesick", false) and T.g().learned.has("baking"):   # Tilly brought her own dough
				ask.append(_row("tray", "it_dough", "Set the tray down", "Careful with it!", "By the pantry", func(): return Cocoa.KIT_AT + Vector3(0, .34, 0), func(): return n.get("tray") == "counter" or n.dough or n.oven != "empty" or int(n.cookies) > 0 or over.call()))
			return ask + [_row("roll", "it_dough", "Cut the cookies" if ask else "Roll out dough", "Something sweet!", "By the pantry", func(): return Cocoa.KIT_AT + Vector3(0, .34, 0), func(): return n.dough or n.oven != "empty" or int(n.cookies) > 0 or over.call()),
				_row("bake", "it_cookies", "Bake the cookies", "Into the oven!", "The pot on the hearth", func(): return OVEN_AT, func(): return n.oven != "empty" or int(n.cookies) > 0 or over.call()),
				_row("out", "it_cookies", "Take them out", "Wait for the ding", "Wait for the ding", func(): return OVEN_AT, func(): return int(n.cookies) > 0 or over.call()),
				bring.call("it_chat", "A cookie for " + nm)]
		"music":
			return [_row("play", "it_vinyl", "Play a record", "%s loves music" % nm, "Shelf by the player", func(): return Vector3(3.55, 1.2, -2.35), over)]
	return []


## Ice fishing, from the night Old Halvard lends you his pick (story.gd `halvard`) to the night he has it back.
static func ice(T) -> Array:
	var g: Dictionary = T.g()
	var water := Vector3(Pond.HOLE.x, 0.55, Pond.HOLE.y)
	var f := func() -> Fishing: return T.pond().fishing
	var caught := func() -> bool: return int(g.fish.total) > 0 or not (g.fish.get("finds", []) as Array).is_empty() or LineCatch.key() != ""
	var out := func(at: Vector3): return at if T.outside() else DOOR_AT
	var n: Dictionary = T.n()
	var fed := func() -> bool: return g.icePick == "back" or T.halvard() != null and T.halvard().state == "fed"   # the pick back ends it, fed or not
	var stew := func() -> bool: return n.potDish == "fishstew" and n.pot in ["cooking", "ready"] or n.bowl and n.bowlDish == "fishstew"
	return [
		_row("ice", "it_pick", func(): return "Break the ice %d/%d" % [PondIce.hits(), PondIce.HITS], func(): return ["To the pond!", "It cracked! Again!", "One more!", ""][mini(PondIce.hits(), 3)], func(): return "End of the dock" if T.outside() else "Behind the cabin", func(): return out.call(water), func(): return PondIce.open()),
		_row("rod", "it_rod", "Take Ada's rod", "Now we fish!", "On the rack by the dock", func(): return out.call(Vector3(Pond.DOCK_X + 0.95, 1.5, Pond.DOCK0 + 0.35)), func(): return g.hasRod or CarTrunk.away("rod") or caught.call()),
		_row("cast", "it_rod", "Cast your line", "Look at the water!", "End of the dock, left click", func(): return out.call(water), func(): return f.call().on and f.call().phase != "cast" or caught.call()),
		_row("hook", "it_fish", "Hook a fish", func(): return "NOW!" if f.call().phase == "bite" else "Shh. Wait for it", "Click when the bobber goes under", func(): return null, func(): return f.call().phase == "reel" or caught.call()),
		_row("reel", "it_fish", "Reel it in", "Follow the fish!", "Hold left click, let go when it pulls", func(): return null, func(): return caught.call()),
		_row("stew", "it_fishstew", "Cook fish stew", "Fish and a potato!", func(): return "Fish from the pail, a potato" if not T.outside() else "Back to the kitchen", func(): return PANTRY_AT if not T.outside() else DOOR_AT, func(): return stew.call() or fed.call()),
		_row("feed", "it_fishstew", "Feed Halvard", "He's so hungry!", func(): return "Bring him a bowl" if n.bowl or n.pot == "ready" else "Keep the fire going", func(): return DOOR_AT if T.outside() else (T.guest_at(T.halvard()) if n.bowl and T.halvard() else POT_AT), fed),
		_row("pick", "it_chat", "Give the pick back", "Halvard wants his pick", "He's inside", func(): return T.guest_at(T.halvard()) if T.halvard() and not T.outside() else DOOR_AT, func(): return g.icePick == "back"),
	]


## The lesson flag a guide card's "Show me again" also clears, when the lesson's done() reads a flag other than its own key (1.0 LESSON_FLAGS).
const LESSON_FLAGS := {"decomove": "decoMoved", "shop": "shopOpened", "fishpage": "fishSeen", "lanterndown": "lanternDown", "decor": "decorated", "logbook": "logbookSeen"}

## The feature a lesson waits for (Tutorial.have).
const NEED := {"notebook": "notebook", "fishpage": "notebook", "lanterndown": "lantern", "logbook": "notebook"}


## Each waits until it matters, shows once, and is ticked off by doing it (or quietly after `max` seconds, three tries).
static func lessons(T) -> Array:
	var n: Dictionary = T.n()
	var g: Dictionary = T.g()
	var time := func(): return float(n.time)
	var learned := func(k): return bool(g.learned.get(k, false))
	var L := func(key: String, icon: String, text: String, say, when: Callable, done: Callable, max_: float, at := func(): return null) -> Dictionary:
		return _row(key, icon, text, say, say, at, done).merged({"when": when, "max": max_})
	return [
		L.call("bed", "it_moon", "Go to bed", "All fed. Sleepy?", func(): return T.can_sleep() and not T.any_knocking(), func(): return bool(n.slept), 300.0, func(): return BED_AT),
		L.call("warm", "it_flame", "Warm up", "Cold paws! Inside!", func(): return T.outside() and float(n.body) < 45.0, func(): return not T.outside(), 90.0, func(): return DOOR_AT if T.outside() else null),
		L.call("wood", "it_axe", "Split firewood", func(): return ("Hold, stop at gold!" if n.blockLog else ("Onto the block!" if n.log else "A log from the pile")) if g.hasAxe else "Axe is on the block", func(): return int(n.wood) == 0 and float(n.fire) < 55.0 and not T.any_knocking(),
			func(): return n.chopped or int(n.wood) > 0, 180.0, func(): return DOOR_AT if not T.outside() else (Vector3(.9, 1.3, 6.6) if not g.hasAxe or n.log or n.blockLog else Vector3(-3.5, 1.6, 4.0))),
		L.call("quest", "it_chat", "Help someone out", "! means a favour", func(): return T.guests.guests.any(func(x): return Quests.mark(x) != ""),
			func(): return T.convo_on() or not T.guests.guests.any(func(x): return Quests.mark(x) != ""), 90.0,
			func():
				var q = T.guests.guests.filter(func(x): return Quests.mark(x) != "")
				return T.guest_at(q[0], 2.15) if not q.is_empty() else null),
		L.call("fishing", "it_rod", "Catch a fish", "Cast off the dock", func(): return g.hasRod and PondIce.open() and int(g.fish.total) == 0 and T.outside() and T.near_pond(9.0), func(): return int(g.fish.total) > 0, 240.0, func(): return Vector3(Pond.DOCK_X, 1.1, Pond.DOCK0)),
		L.call("notebook", "it_book", "Open your notebook", "Press J", func(): return time.call() > 25.0, func(): return learned.call("notebook"), 40.0),
		L.call("shop", "it_coin", "Spend your tips", "B opens the shop", func(): return int(g.night) >= 2 and time.call() > 8.0 and int(g.coins) > 0, func(): return learned.call("shopOpened"), 40.0),
		L.call("fishpage", "it_fish", "Look at your fish", "Press J, then 6", func(): return int(g.fish.total) >= 2 and time.call() > 15.0, func(): return learned.call("fishSeen"), 40.0),
		L.call("lanterndown", "it_lantern", "Set the lantern down", "Press G", func(): return n.lantern and n.get("sel") == "lantern" and T.outside() and time.call() > 10.0, func(): return learned.call("lanternDown"), 30.0),
		L.call("decor", "it_paint", "Decorate the cabin", "B, then Decorate", func(): return int(g.night) >= 3 and learned.call("shopOpened") and int(g.coins) >= 30 and time.call() > 20.0, func(): return learned.call("decorated"), 40.0),
		L.call("decomove", "it_plant", "Move a plant", "G sets it down", func(): return GameState.has_up("plants") and int(g.night) >= 2 and time.call() > 30.0 and not T.outside(), func(): return learned.call("decoMoved"), 40.0),
		L.call("frost", "it_window", "Wipe a window", "Hold and wipe!", func(): return not T.outside() and T.frosty() != null, func(): return learned.call("frost"), 60.0, func(): return T.frosty()),
		L.call("porch", "it_paw", "Feed the visitor", "Somebody's outside!", func(): return T.porch_guest() != null, func(): return learned.call("porch") or T.porch_guest() == null, 90.0, func(): return DOOR_AT if not T.outside() else T.porch_guest()),
		L.call("mail", "it_crate", "Carry in the crate", "Hob brought it!", func(): return T.crate_at() != null, func(): return n.get("crate", false) or T.crate_at() == null, 90.0, func(): return DOOR_AT if not T.outside() else T.crate_at()),
		L.call("potty", "it_house", "Scrub the porta-potty", "Eww, flies!", func(): return T.outside() and T.potty_at() != null, func(): return learned.call("potty") or T.potty_at() == null, 90.0, func(): return T.potty_at()),
		L.call("sauna", "it_flame", "Light the sauna", "Put a log in it", func(): return GameState.has_up("sauna") and T.outside(), func(): return learned.call("sauna"), 90.0, func(): return Vector3(-6.5, 2.6, -6.0) + Vector3(0, 0, 1.2)),
		L.call("logbook", "it_book", "Read the logbook", "Press J, then 4", func(): return g.logbook.size() >= 3 and time.call() > 30.0, func(): return learned.call("logbookSeen"), 40.0),
		L.call("snow", "it_shovel", "Shovel the path", func(): return "Hold and dig!" if g.hasShovel else "Shovel's by the door", func(): return T.snowed_in() > .25, func(): return T.clear_frac() > .7, 70.0, func(): return DOOR_AT if not g.hasShovel else null),
	]
