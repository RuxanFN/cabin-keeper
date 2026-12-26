class_name TutorialSteps
extends RefCounted
## The tutorial's tables, as 1.0 writes them (TUT, wishSteps, LESSONS in "Tutorial"): each step has a `goal`, a `hint` (both
## text or a Callable), `at` (where the marker hangs, in the inn's own space, null for none), `done` and sometimes `praise`,
## `start`, `max`. `{E}` in a text is a key cap (Tutorial.rich). `T` is the Tutorial node: it reads the game through
## T.n(), T.g(), T.outside() and the few helpers below, so this file holds no state.
## Lessons marked `need` wait until that system exists (Tutorial.have): they stay in the table and are skipped at runtime.

const DOOR_AT := Vector3(2, 2.55, 3.1)
const KETTLE_AT := Vector3(-1.02, .75, -2.18)
const POT_AT := Vector3(.38, 1.1, -2.5)
const NOTE_AT := Vector3(-.75, 1.98, -2.38)
const HEARTH_AT := Vector3(0, 1.15, -2.6)
const PANTRY_AT := Vector3(-3.7, 1.0, -2.15)
const BLOCK_AT := Vector3(.9, 1.3, 6.6)
const PILE_AT := Vector3(-3.1, 1.6, 4.55)
const BED_AT := Vector3(3.35, 1.15, .55)
const SOUP_CORE := ["potato", "carrot"]   # 1.0 RECIPE_PARTS.soup.core


static func soup_need(T) -> Array:
	var b: Array = T.n().get("basket", [])
	return SOUP_CORE.filter(func(k): return not b.has(k))


static func outdoors(T, at: Vector3) -> Vector3:
	return at if T.outside() else DOOR_AT


## 1.0 TUT: the first night, one thing at a time.
static func tut(T) -> Array:
	var n: Dictionary = T.n()
	return [
		{"goal": func():
				var taxi: Taxi = T.taxi()
				if taxi and taxi.state == "wait":
					return "Take the taxi to Ada's inn" if T.g().hasMap else "Take a town map"
				return "Ride up to Ada's inn" if taxi else ("Go inside" if T.outside() else "Close the door behind you"),
			"hint": func():
				var taxi: Taxi = T.taxi()
				if taxi and taxi.state == "wait":
					return "It is waiting at the bottom of the steps · {E} get in" if T.g().hasMap else "On the stand along the platform · {W A S D} walk · {E}"
				if taxi:
					return "{Mouse} look around"
				if not T.outside():
					return "The cold gets in while it is open · {E}"
				return "{W} walk in" if n.doorOpen else "{Mouse} look · {W A S D} walk · {E} open the door",
			"at": func():
				var taxi: Taxi = T.taxi()
				if taxi and taxi.state == "wait":
					return T.inn.to_local(taxi.use.global_position + Vector3.UP * 1.3) if T.g().hasMap else T.map_stand()
				return DOOR_AT,
			"done": func(): return not T.outside() and not n.doorOpen,
			"praise": "Home. It is warm in here."},
		{"goal": "Read Grandma Ada's note", "hint": "On the mantel, above the fire · {E}",
			"at": func(): return NOTE_AT, "done": func(): return n.readNote and not T.reading(),
			"praise": "The inn is yours now."},
		{"goal": func(): return "Say hello to " + T.cat_name(), "hint": "Look at her · {E} to pet",
			"at": func(): return T.cat_at(.65), "done": func(): return n.petted,
			"praise": func(): return T.cat_name() + " purrs. You can stay."},
		{"goal": "Add wood to the fire", "start": func(): n.fire = minf(n.fire, 30.0),
			"hint": "The fire is getting low · look at it · {E}",
			"at": func(): return HEARTH_AT, "done": func(): return n.fedFire,
			"praise": "The fire warms the cabin, and the cabin warms everyone in it. Watch the Fire bar."},
		{"goal": "Split firewood for the night", "start": func(): n.splits = 0,
			"hint": func():
				if not T.g().hasAxe:
					return "Take the axe from the chopping block outside · {E}"
				if n.blockLog:
					return "Hold {E} to lift the axe · let go when the blade is on the gold" if Chopping.holding_axe() else "Hold the axe: {Q} or scroll"
				if n.log:
					return "Set the log on the chopping block · {E}"
				return ("One more · " if int(n.get("splits", 0)) > 0 else "") + "Take a log from the woodpile on the porch · {E}",
			"at": func(): return outdoors(T, BLOCK_AT if (not T.g().hasAxe or n.log or n.blockLog) else PILE_AT),
			"done": func(): return int(n.get("splits", 0)) >= 2 or (n.chopped and int(n.pile) <= 0 and not n.log and not n.blockLog),
			"praise": "Plenty of firewood. Split more when you run low."},
		{"goal": "Cook a pot of soup",
			"hint": func():
				if n.veg:
					return "Hold {E} at the pot and sweep the mouse up to brush the board into it" if n.get("cutUp") else "Chop it on the block by the fire · {E}"
				var need := soup_need(T)
				var b: Array = n.get("basket", [])
				if not b.is_empty() and Recipes.basket_dish(b + need) == null:
					return "That is not soup. Soup is a potato and a carrot"
				return ("Now the " + str(need[0]) if not b.is_empty() else "Soup is a potato and a carrot") + " · on the pantry shelves · {E}",
			"at": func(): return (POT_AT if n.get("cutUp") else Cooking.BLOCK_AT) if n.veg else PANTRY_AT, "done": func(): return n.pot != "empty",
			"praise": "It cooks while the fire is hot. Every recipe you know is on the board by the pantry."},
		{"goal": "Stir the soup",
			"hint": func(): return "Slow, even circles with the mouse · let go after a few good turns" if T.stirring() else "Look at the pot and hold {E}, then move the mouse round in circles",
			"at": func(): return POT_AT, "done": func(): return n.get("stirred", false) or n.pot != "cooking",
			"praise": func(): return "A good stir brings out the salt, then the herbs. Click for a pinch of each when the needle is in the gold." if n.get("stirred", false) else ""},
		{"goal": func(): return "Someone is knocking. Let them in" if T.any_knocking() or n.doorOpen else "Wait for your first traveler",
			"start": func(): T.first_knock(),
			"hint": func():
				if n.doorOpen:
					return "They will come in and find a seat"
				if T.any_knocking():
					return "Open the front door · {E}"
				return "Someone is coming up the path" if T.guests.guests.any(func(g): return g.approach) else "Keep the fire going. Someone is on the way",
			"at": func(): return DOOR_AT if T.any_knocking() else null,
			"done": func(): return T.guests.guests.any(func(g): return g.state in ["arriving", "sitting", "fed", "asleep"]), "praise": ""},
		{"goal": func(): return "Talk to " + T.guest().data.name,
			"hint": func(): return "Let them find a seat first" if T.guest().state == "arriving" else "Look at them and press {E}. They will tell you what they would like to eat",
			"at": func(): return T.guest_at(T.guest()),
			"done": func():
				var g = T.guest()
				return g.state == "fed" or g.state == "asleep" or (g.talked and g.speech == null and not T.reading()),
			"praise": func():
				var g = T.guest()
				var d: String = g.data.likes
				var nm: String = g.data.name
				var dish: String = Recipes.RECIPES[d].name.to_lower()
				return nm + " wants " + dish + ". Bring them a bowl of it." if Recipes.unlocked_recipes().has(d) else nm + " wants " + dish + ". You can't cook that yet, so a bowl of your soup will do."},
		{"goal": func():
				var nm: String = T.guest().data.name
				if n.bowl:
					return "Hold the bowl" if n.get("sel") != "bowl" else "Give the bowl to " + nm
				if n.pot == "ready":
					return "Ladle a bowl of soup"
				if n.pot == "cooking":
					return "Add wood to the fire" if n.fire < 25.0 else "Wait for the soup to cook"
				return "Cook more soup",
			"hint": func():
				var nm: String = T.guest().data.name
				if n.bowl:
					return "Press {Q} or scroll until the bowl is in your hands" if n.get("sel") != "bowl" else "Walk up to " + nm + ", look at them and press {E}"
				if n.pot == "ready":
					return "Look at the pot over the fire and press {E}"
				if n.pot == "cooking":
					return "The pot stops cooking when the fire is low" if n.fire < 25.0 else "Almost there (%d%%). Hold {E} on the pot and stir in circles for a tastier bowl" % floori(float(n.cook) * 100.0)
				return ("Brush the board into the pot · hold {E}" if n.get("cutUp") else "Chop it on the block by the fire · {E}") if n.veg else "A potato and a carrot from the pantry, then into the pot",
			"at": func(): return T.guest_at(T.guest()) if n.bowl else (PANTRY_AT if (n.pot == "empty" and not n.veg) else (Cooking.BLOCK_AT if n.veg and not n.get("cutUp") else POT_AT)),
			"done": func(): return T.guest().state in ["fed", "asleep"],
			"praise": "Guests tip in coins and leave a review in the morning. Warm, quick and tasty earns more stars."},
	]


## 1.0 wishSteps(g, k): the walk-through for one kind of guest wish, the first time a guest has it.
static func wish(T, g, k: String) -> Array:
	var n: Dictionary = T.n()
	var nm: String = g.data.name
	var at := func(): return T.guest_at(g)
	var open := func(): return g.pending().has(k)
	match k:
		"cold":
			return [{"goal": nm + " is freezing", "hint": "Take a quilt from the chest by the door · {E}", "at": func(): return Vector3(.38, .85, 2.68),
					"done": func(): return n.blanket or not open.call()},
				{"goal": "Wrap " + nm + " in the quilt", "hint": "Look at them · {E}", "at": at, "done": func(): return not open.call()}]
		"cocoa":
			return [{"goal": "Put the kettle on", "hint": "On the hearth, left of the fire · {E}", "at": func(): return KETTLE_AT,
					"done": func(): return n.kettle != "empty" or n.cup or not open.call()},
				{"goal": "Pour the cocoa", "hint": "When it whistles, hold {E} at the kettle · let go just before the gold line", "at": func(): return KETTLE_AT,
					"done": func(): return n.cup or not open.call()},
				{"goal": "Bring the mug to " + nm, "hint": "Look at them · {E}", "at": at, "done": func(): return not open.call()}]
		"company":
			return [{"goal": nm + " is lonely", "hint": "Sit in a chair near them ({E} on a chair), or stand close a while", "at": at, "done": func(): return not open.call()}]
		"cat":
			return [{"goal": nm + " wants to meet " + T.cat_name(), "hint": "Hold {E} on her to pick her up", "at": func(): return T.cat_at(.7),
					"done": func(): return T.cat_carried() or not open.call()},
				{"goal": "Carry her to " + nm, "hint": "Look at them · {E}", "at": at, "done": func(): return not open.call()}]
		"sweet":
			return [{"goal": "Roll out cookie dough", "hint": "At the kitchen counter, by the pantry · {E}", "at": func(): return Vector3(-3.03, 1.2, -2.65),
					"done": func(): return n.dough or n.oven != "empty" or int(n.cookies) > 0 or not open.call()},
				{"goal": "Bake the cookies", "hint": "Slide the tray into the Dutch oven on the hearth · {E}", "at": func(): return Vector3(1.02, .6, -2.18),
					"done": func(): return n.oven != "empty" or int(n.cookies) > 0 or not open.call()},
				{"goal": "Take the cookies out", "hint": "Wait for the ding · {E}", "at": func(): return Vector3(1.02, .6, -2.18),
					"done": func(): return int(n.cookies) > 0 or not open.call()},
				{"goal": "Give " + nm + " a cookie", "hint": "Look at them · {E}", "at": at, "done": func(): return not open.call()}]
		"music":
			return [{"goal": "Play a record for " + nm, "hint": "Choose one from the shelf, or play the one that is on · {E}", "at": func(): return Vector3(3.55, 1.2, -2.35),
					"done": func(): return not open.call()}]
	return []


## The lesson flag a guide card's "Show me again" also clears, when the lesson's done() reads a flag other than its own key (1.0 LESSON_FLAGS).
const LESSON_FLAGS := {"decomove": "decoMoved", "shop": "shopOpened", "fishpage": "fishSeen", "lanterndown": "lanternDown", "decor": "decorated", "logbook": "logbookSeen"}

## The feature each lesson waits for (Tutorial.have): the table keeps all 1.0's lessons, the runtime skips the ones whose system is not ported yet.
const NEED := {"notebook": "notebook", "frost": "frost", "mail": "mail", "porch": "porch", "potty": "potty", "sauna": "sauna",
	"fishpage": "notebook", "lanterndown": "lantern", "logbook": "notebook"}


## 1.0 LESSONS: each waits until it matters, shows once, and is ticked off by doing it (or quietly after `max` seconds, three tries).
static func lessons(T) -> Array:
	var n: Dictionary = T.n()
	var g: Dictionary = T.g()
	var time := func(): return float(n.time)
	var learned := func(k): return bool(g.learned.get(k, false))
	return [
		{"key": "bed", "when": func(): return T.can_sleep() and not T.any_knocking(), "goal": "Go to bed",
			"hint": "Everyone is fed · the bed is by the record player · {E} to sleep until morning",
			"at": func(): return BED_AT, "done": func(): return bool(n.slept), "max": 300},
		{"key": "warm", "when": func(): return T.outside() and float(n.body) < 45.0, "goal": "Warm up",
			"hint": "You are getting cold · head in to the fire", "at": func(): return DOOR_AT if T.outside() else null,
			"done": func(): return not T.outside(), "max": 90},
		{"key": "quest", "when": func(): return T.guests.guests.any(func(x): return Quests.mark(x) != ""), "goal": "Someone needs a hand",
			"hint": "\"!\" over a head is a favour to ask · \"?\" means they are waiting for what you promised · look at them · {E}",
			"at": func():
				var q = T.guests.guests.filter(func(x): return Quests.mark(x) != "")
				return T.guest_at(q[0], 2.15) if not q.is_empty() else null,
			"done": func(): return T.convo_on() or not T.guests.guests.any(func(x): return Quests.mark(x) != ""), "max": 90},
		{"key": "fishing", "when": func(): return g.hasRod and int(g.fish.total) == 0 and T.outside() and T.near_pond(9.0), "goal": "Catch a fish",
			"hint": "At the end of the dock, look at the open water · {E} to cast", "at": func(): return Vector3(Pond.DOCK_X, 1.1, Pond.DOCK0),
			"done": func(): return int(g.fish.total) > 0, "max": 240},
		{"key": "frost", "when": func(): return false, "goal": "Clean the frosted window",
			"hint": "Look at the front window, hold the left mouse button and drag the cloth over the glass", "done": func(): return learned.call("frost"), "max": 60},
		{"key": "notebook", "when": func(): return float(time.call()) > 25.0, "goal": "Check your notebook",
			"hint": "{J} pulls it out · tonight's jobs and what your guests are hoping for", "done": func(): return learned.call("notebook"), "max": 40},
		{"key": "shop", "when": func(): return int(g.night) >= 2 and float(time.call()) > 8.0 and int(g.coins) > 0, "goal": "Spend your tips",
			"hint": "{B} opens the shop · upgrades make the inn cozier", "done": func(): return learned.call("shopOpened"), "max": 40},
		{"key": "mail", "when": func(): return false, "goal": "Carry in your supplies",
			"hint": "Hob left your order by the porch steps · pick up a crate and take it to the pantry", "done": func(): return false, "max": 60},
		{"key": "porch", "when": func(): return false, "goal": "Feed the visitor at the porch steps", "hint": "", "done": func(): return false, "max": 120},
		{"key": "potty", "when": func(): return false, "goal": "Scrub the porta-potty", "hint": "Flies mean it needs a clean · look at it and {E}", "done": func(): return false, "max": 90},
		{"key": "sauna", "when": func(): return false, "goal": "Take a sauna", "hint": "Light the sauna stove with a piece of firewood · {E}", "done": func(): return learned.call("sauna"), "max": 120},
		{"key": "fishpage", "when": func(): return int(g.fish.total) >= 2 and float(time.call()) > 15.0, "goal": "Look at your fish",
			"hint": "{J} then {6} · every fish in the pond, and Old Halvard buys them", "done": func(): return learned.call("fishSeen"), "max": 40},
		{"key": "lanterndown", "when": func(): return n.lantern and n.get("sel") == "lantern" and T.outside() and float(time.call()) > 10.0, "goal": "Set the lantern down",
			"hint": "{G} stands it where you look, still lit · {E} picks it up again", "done": func(): return learned.call("lanternDown"), "max": 30},
		{"key": "decor", "when": func(): return int(g.night) >= 3 and learned.call("shopOpened") and int(g.coins) >= 30 and float(time.call()) > 20.0, "goal": "Make the cabin yours",
			"hint": "{B} then Decorate · try new walls, floors and fabrics on the cabin before you buy", "done": func(): return learned.call("decorated"), "max": 40},
		{"key": "decomove", "when": func(): return GameState.has_up("plants") and int(g.night) >= 2 and float(time.call()) > 30.0 and not T.outside(), "goal": "Move a plant",
			"hint": "Look at a potted plant and {E} · {G} sets it down anywhere level", "done": func(): return learned.call("decoMoved"), "max": 40},
		{"key": "logbook", "when": func(): return g.logbook.size() >= 3 and float(time.call()) > 30.0, "goal": "Look through the logbook",
			"hint": "{J} then {4} · everyone you have met so far", "done": func(): return learned.call("logbookSeen"), "max": 40},
		{"key": "snow", "when": func(): return int(g.night) == 1 and T.snowed_in() > .25, "goal": "Shovel the path",
			"hint": func(): return "Take the snow shovel by the front door · {E}" if not g.hasShovel else "Outside, look down at the snow · hold {E} or click to dig",
			"at": func(): return DOOR_AT if not g.hasShovel else null, "done": func(): return T.clear_frac() > .7, "max": 70},
	]
