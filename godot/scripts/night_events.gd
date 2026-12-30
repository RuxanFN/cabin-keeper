class_name NightEvents
extends RefCounted
## 1.0's "Each night's plan" (EVENTS, CHALLENGES, makePlan, challengeDone) as data and pure functions. What an event does
## during the night is night_flow.gd's job (power cut, drift, late traveler) or already other systems' (Fire.storm(), the
## porch snow rate and the fog arrivals read `GameState.n.event`).

const EVENTS := {
	"blizzard": {"name": "A blizzard", "art": "w_blizzard", "tip": "Chop extra wood, and stay off the road.", "fore": "A blizzard is coming. Chop far more wood than you think you need, and stay off the road if you can.", "start": "A real blizzard tonight. Feed the fire, watch the door, and do not stay out in it for long."},
	"drift": {"name": "Drifting snow", "art": "w_drift", "tip": "Snow will pile up at the door. Keep it shovelled.", "fore": "Strong winds tomorrow. Snow may drift against the door.", "start": "The wind is piling snow against the house."},
	"late": {"name": "A late traveler", "art": "w_late", "tip": "A guest may turn up after everyone else. Save some supper.", "fore": "Someone in the valley set out late. They may need a bed.", "start": ""},
	"coldsnap": {"name": "A cold snap", "art": "w_coldsnap", "tip": "The cabin cools fast and guests arrive frozen. Keep the fire high.", "fore": "A cold snap is coming. The cabin will lose heat quickly, and guests will arrive frozen.", "start": "Bitter cold tonight. Keep the cabin warm."},
	"calm": {"name": "A calm night", "art": "w_clear", "tip": "Nothing to worry about.", "fore": "Clear skies tomorrow. A quiet, easy night.", "start": "A calm night. The stars are out."},
	"fog": {"name": "Freezing fog", "art": "w_fog", "tip": "Guests will be slow to find the door. Some may get lost.", "fore": "Freezing fog tomorrow. Travelers will be slow to find the door, and lost ones need company.", "start": "Fog has rolled up the pass. You can barely see the woodpile."},
	"wind": {"name": "A howling wind", "art": "w_drift", "tip": "The fire burns through wood faster. Look for drafts.", "fore": "A howling wind tomorrow. The fire will pull hard, and drafts will find every crack.", "start": "The wind is howling round the cabin. Watch for drafts."},
	"outage": {"name": "A power cut", "art": "w_light", "tip": "The power may go out. Keep the fire going.", "fore": "Freezing rain tomorrow. Ice on the lines: the power may go out.", "start": "Freezing rain is ticking on the windows. The lights keep flickering."},
	"clear": {"name": "A clear, bitter night", "art": "w_clear", "tip": "Good for stargazing, but very cold. Keep the fire high.", "fore": "Clear skies and a sharp cold tomorrow. A good night for the stars, if you can keep the cabin warm.", "start": "Not a cloud. Every star is out, and the cold has teeth."},
	"reunion": {"name": "A reunion", "art": "w_late", "tip": "Old friends are coming back to stay.", "fore": "Word is, some old friends are walking up the pass tomorrow.", "start": "Lanterns on the road below. Old friends are coming back to the cabin tonight."},
	"solstice": {"name": "The winter solstice", "art": "w_solstice", "tip": "Old friends are coming to celebrate, and tips are bigger.", "fore": "Tomorrow is the winter solstice, the longest night. Old friends are coming back for the festival.", "start": "The winter solstice. Old friends are coming up the mountain to celebrate. Tips are generous tonight."},
}

## Each night's bonus: what to do, its picture and coins, and how the ledger says it was `did`.
const CHALLENGES := {
	"warm": {"text": "Never let the fire drop below a third", "art": "flame", "did": "The fire never burned low", "bonus": 10},
	"favs": {"text": "Serve every guest their favorite dish", "art": "bowl", "did": "Every guest got their favorite dish", "bonus": 12},
	"needs": {"text": "Grant every guest's wishes", "art": "chat", "did": "Every guest got what they wished for", "bonus": 12},
	"quick": {"text": "Feed everyone within a minute and a half of sitting down", "art": "bowl", "did": "Nobody waited long for supper", "bonus": 10},
	"cozy": {"text": "Keep the cabin cozy most of the night", "art": "house", "did": "The cabin stayed cozy most of the night", "bonus": 10},
	"pets": {"text": "Pet the cat three times", "art": "cat", "did": "You petted the cat three times", "bonus": 5},
}

const SNOW_WORDS := ["Light snow", "Steady snow", "Heavy snow", "Blowing snow", "A real blizzard"]


## 1.0 word(): picks from `words` by where `v` (0-100) falls.
static func word(v: float, words: Array) -> String:
	return words[mini(words.size() - 1, int(floor(v / (100.0 / words.size()))))]


## 1.0 makePlan(): {night, event, challenge}, event and challenge null when there is none. `prev` is the plan before, so the
## same weather rarely comes twice running.
static func make_plan(night: int, prev = null, rng := RandomNumberGenerator.new()) -> Dictionary:
	var final := GameState.FINAL_NIGHT
	if night == final:
		return {"night": night, "event": "solstice", "challenge": "needs"}
	var event = null
	if night == 4:
		event = "blizzard"   # it takes the power line down: its own story, with Wren in it; night 3 has one too, and no weather (story_nights.gd)
	elif night == LostTrail.NIGHT:
		event = "clear"   # moonlight on the snow, for reading tracks by (lost_cat.gd)
	elif night > final and (night - final) % 7 == 0:
		event = "reunion"   # in the endless winter, old friends come back every week
	elif night >= 4 and rng.randf() < (0.7 if night > final else 0.6):
		var pool := ["blizzard", "drift", "late", "coldsnap", "calm", "clear", "blizzard"]
		pool.append_array(["fog", "fog", "wind", "wind", "outage"])
		if night >= 9:
			pool.append_array(["clear", "coldsnap"])
		var again: bool = prev is Dictionary and prev.get("event") != null
		while true:
			event = pool[rng.randi() % pool.size()]
			if not (again and prev.event == event and rng.randf() < 0.7):
				break
	var challenge = null
	if night >= 2:
		var pool := ["warm", "favs", "quick", "cozy", "pets"]
		if night >= 3:
			pool.append_array(["needs", "needs"])
		challenge = pool[rng.randi() % pool.size()]
	return {"night": night, "event": event, "challenge": challenge}


## 1.0 challengeDone(): did tonight's bonus challenge come off. `guests` are Guest nodes.
static func challenge_done(guests: Array) -> bool:
	var n: Dictionary = GameState.n
	var c: String = n.get("challenge", "")
	var served := guests.filter(func(g): return g.state == "fed" or g.state == "asleep")
	match c:
		"warm":
			return float(n.get("minFire", 100.0)) >= 33.0
		"favs":
			return not guests.is_empty() and served.size() == guests.size() and served.all(func(g): return g.liked)
		"needs":
			return not guests.is_empty() and guests.all(func(g): return g.state != "none" and g.needs.values().all(func(v): return v.done))
		"quick":
			return not guests.is_empty() and served.size() == guests.size() and served.all(func(g): return g.fed_at - g.seated_at < 90.0)
		"cozy":
			return float(n.get("cozyT", 0.0)) >= float(n.get("time", 0.0)) * 0.75
		"pets":
			return int(n.get("petCount", 0)) >= 3
	return false


## 1.0 powerOn(): false while the iced line is down.
static func power_on() -> bool:
	var o = GameState.n.get("outage")
	return not (o is Dictionary and o.out) and not WakeState.asleep()
