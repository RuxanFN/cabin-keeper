class_name TownFolk
## The people of Maplewood Falls (town life, docs/superpowers/specs/2026-12-12-town-life-design.md). For now the clerks:
## one per shop.gd `kind`, plus the gas station's. Each stands at `<kind>_clerk` (data/town_places.gd) while the shop is
## open. `hello` is the greeting on the keeper's first visit of the night, `again` the one line on later visits; `key`
## counts toward g.townMet (TownLife.meet). `look` is guests_data's shape (Guest._dress); indoors they wear sweaters.

const CLERKS := {
	"bakery": {"key": "bakery_clerk", "name": "Rosie Albrecht", "role": "Baker",
		"look": {"coat": 0xD9C3A0, "coatStyle": "sweater", "pants": 0x4A3A30, "boots": 0x5A3A26, "skin": 0xF0C8A8, "hair": 0xB0623A, "hairStyle": "bun", "scale": 0.97},
		"hello": ["Mind the flour, it gets everywhere. Even in the snow.", "The rolls came out an hour ago. Still warm, if you're quick."],
		"again": ["Back for another? I'd be worried if you weren't."]},
	"grocery": {"key": "grocery_clerk", "name": "Walt Pruitt", "role": "Grocer",
		"look": {"coat": 0x5C7A4A, "coatStyle": "sweater", "pants": 0x3B3A4A, "boots": 0x4A3424, "skin": 0xE2B08A, "hair": 0x8A8A88, "hairStyle": "short", "mustache": true, "glasses": true, "scale": 1.02},
		"hello": ["Evening. Stocking up for the inn?", "Baskets are by the door. The crates are heavier than they look."],
		"again": ["Forget something? Happens to me twice a day."]},
	"cafe": {"key": "cafe_clerk", "name": "June Okafor", "role": "Barista",
		"look": {"coat": 0x8E5A3C, "coatStyle": "sweater", "pants": 0x2E2E38, "boots": 0x3A2A20, "skin": 0x8A5A3C, "hair": 0x1E1612, "hairStyle": "curly", "scale": 0.98},
		"hello": ["Hi! Come in out of the cold.", "The machine's warmed up. It's the warmest thing in town."],
		"again": ["The usual? I'm learning your usual."]},
	"diner": {"key": "diner_clerk", "name": "Dot Kessler", "role": "Diner cook",
		"look": {"coat": 0xC24A3A, "coatStyle": "sweater", "pants": 0x3B3A4A, "boots": 0x5A3A26, "skin": 0xEAC0A0, "hair": 0xD8C8A0, "hairStyle": "pony", "scale": 1.0},
		"hello": ["Sit anywhere, hon. Coffee's always on.", "Pie's cherry tonight. Don't tell the bakery it's better."],
		"again": ["Look who's back. Coffee?"]},
	"records": {"key": "records_clerk", "name": "Theo Marsh", "role": "Record seller",
		"look": {"coat": 0x2E3A5A, "coatStyle": "sweater", "pants": 0x2A2A30, "boots": 0x2A2420, "skin": 0xD8A882, "hair": 0x3A2618, "hairStyle": "long", "beard": true, "scale": 1.03},
		"hello": ["Hey. Flip through anything you like.", "Winter records are by the window. Slow ones, for snowy nights."],
		"again": ["Something new came in. Probably. Have a look."]},
	"post": {"key": "post_clerk", "name": "Agnes Vale", "role": "Postmistress",
		"look": {"coat": 0x3F5E7A, "coatStyle": "sweater", "pants": 0x34343E, "boots": 0x3A2A20, "skin": 0xF2CDB0, "hair": 0xC8C8C4, "hairStyle": "bun", "glasses": true, "scale": 0.95},
		"hello": ["Good evening. Letters, parcels, or a crate for the hill?", "The mail goes up the mountain when the road allows. It usually allows."],
		"again": ["Another crate? The porch will need a bigger porch."]},
	"hardware": {"key": "hardware_clerk", "name": "Gus Brennan", "role": "Hardware man",
		"look": {"coat": 0x8A5A2A, "coatStyle": "sweater", "pants": 0x3A4050, "boots": 0x4A3424, "skin": 0xD89C78, "hair": 0x5A3720, "hairStyle": "short", "bigBeard": true, "scale": 1.06},
		"hello": ["Evening. Whatever's broken, we've got a thing for it.", "The board's got everything for the inn. Take your time."],
		"again": ["Back already? Good. Means it's working."]},
	"gas": {"key": "gas_clerk", "name": "Ray Hollis", "role": "Gas station",
		"look": {"coat": 0x9A3A2E, "trim": 0xE2C28A, "pants": 0x3A3A44, "boots": 0x3A2A20, "skin": 0xE0AC85, "hair": 0x6A4A30, "hairStyle": "short", "hat": "beanie", "scale": 1.0},
		"hello": ["Pumps are self-serve. Pay as you go.", "Open all night. Somebody's got to be."],
		"again": ["Still out driving? Careful on the pass."]},
	"garage": {"key": "garage_clerk", "name": "Dell Hollis", "role": "Mechanic",
		"look": {"coat": 0x33507A, "trim": 0xC8442E, "pants": 0x2E4266, "boots": 0x2A2420, "skin": 0xC98E68, "hair": 0x2E2420, "hairStyle": "short", "hat": "beanie", "scale": 1.03},
		"hello": ["Dell. Ray runs the pumps, I fix what comes in on a rope."],
		"again": []},
}


## Town life PR 3: the regulars, each on a day over TownPlaces in sky hours (14 to 30; 30 is 6 AM): `[hour, place,
## activity]`, leaving the place before at `hour` and getting there a walk later (TownLife.walk_hours). Before their first
## entry they're at `home` (indoors: a house door, TownPlaces' home_*), and an entry at the start of the afternoon (14) means
## already there. Each day keeps to one neighbourhood (`hood`) except the walks to and from home, leaves time for every walk,
## and never sends anyone into a shop after hours (check_town_life.gd). `trait` drives their talk in PR 4.
const REGULARS: Array[Dictionary] = [
	{"key": "mara", "name": "Mara Lind", "role": "Retired teacher", "trait": "chatty", "home": "home_house14",
		"look": {"coat": 0x7A4A6A, "trim": 0xE8D8C0, "pants": 0x3A3440, "boots": 0x4A3424, "skin": 0xF0CDB0, "hair": 0xD0D0CC, "hairStyle": "bun", "scarf": 0xD8B04A, "glasses": true, "scale": 0.94},
		"day": [[14.0, "bakery_counter", "buy"], [16.0, "bridge_rail", "watch"], [18.5, "cafe_counter", "coffee"], [20.5, "diner_counter", "supper"], [23.0, "home_house14", "home"]]},
	{"key": "elias", "name": "Elias Brandt", "role": "Ice fisher", "trait": "quiet", "home": "home_house15",
		"look": {"coat": 0x3E5A4A, "trim": 0xC8B890, "pants": 0x34343C, "boots": 0x3A2A20, "skin": 0xD8A07A, "hair": 0x6A6660, "hairStyle": "short", "beard": true, "hat": "beanie", "hatColor": 0x8A6A3A, "scale": 1.04},
		"day": [[14.5, "bench_dock_1", "fish"], [19.5, "home_house15", "home"], [20.5, "bench_square_1", "sit"], [24.5, "home_house15", "home"]]},
	{"key": "hazel", "name": "Hazel Moss", "role": "Knitter", "trait": "kind", "home": "home_house12",
		"look": {"coat": 0xB0603A, "trim": 0xF0E2C8, "pants": 0x40384A, "boots": 0x5A3A26, "skin": 0xC88A64, "hair": 0x2A1A14, "hairStyle": "curly", "scarf": 0x5A7A9A, "earmuffs": true, "scale": 0.97},
		"day": [[14.5, "square", "stroll"], [16.0, "bench_square_1", "knit"], [19.0, "records_counter", "browse"], [21.0, "bench_square_3", "knit"], [22.5, "home_house12", "home"]]},
	{"key": "otto", "name": "Otto Brun", "role": "Retired miller", "trait": "gruff", "home": "home_house08",
		"look": {"coat": 0x5A4632, "trim": 0xD8C8A8, "pants": 0x3A3A44, "boots": 0x3A2A20, "skin": 0xE2B08A, "hair": 0x9A9A96, "hairStyle": "short", "bigBeard": true, "hat": "beanie", "hatColor": 0x3A4A5A, "scale": 1.05},
		"day": [[15.0, "bench_overlook_1", "look"], [18.0, "home_house08", "home"], [21.0, "bench_overlook_1", "stars"], [23.5, "home_house08", "home"]]},
	{"key": "pip", "name": "Pip Pruitt", "role": "Student", "trait": "dreamy", "home": "home_house02",
		"look": {"coat": 0x4A7AA0, "trim": 0xF0E8D8, "pants": 0x2E2E38, "boots": 0x6A3A2A, "skin": 0xF2D2B6, "hair": 0xC07A3A, "hairStyle": "braid", "scarf": 0xC0392B, "hat": "beanie", "hatColor": 0xE2C28A, "scale": 0.9},
		"day": [[14.0, "post_counter", "post"], [16.0, "grocery_counter", "errand"], [18.5, "bridge_rail", "dream"], [20.5, "cafe_counter", "cocoa"], [23.0, "home_house02", "home"]]},
	{"key": "bram", "name": "Bram Holt", "role": "Snowplough driver", "trait": "tired", "home": "home_house01",
		"look": {"coat": 0xD08A2A, "trim": 0x3A3A3A, "pants": 0x34343E, "boots": 0x2A2420, "skin": 0x9A6A4A, "hair": 0x1E1612, "hairStyle": "short", "mustache": true, "hat": "beanie", "hatColor": 0x2E3A5A, "scale": 1.08},
		"day": [[16.5, "hardware_counter", "parts"], [18.0, "gas_door_out", "fuel"], [23.5, "diner_counter", "coffee"], [25.5, "home_house01", "home"]]},
]


## Town life PR 5: the background crowd's looks (town_crowd.gd), `look` in guests_data's shape.
const OUTFITS: Array[Dictionary] = [
	{"coat": 0x3D5A80, "trim": 0xE8D8C0, "pants": 0x3B3A4A, "boots": 0x3A2A20, "skin": 0xE0AC85, "hair": 0x5A3720, "hairStyle": "short", "hat": "beanie", "hatColor": 0x8E3B35, "scale": 1.02},
	{"coat": 0x7A4E2D, "trim": 0xE8D8C0, "pants": 0x34343E, "boots": 0x3A2A20, "skin": 0xF0CDB0, "hair": 0xC07A3A, "hairStyle": "pony", "scarf": 0x3F5E7A, "scale": 0.96},
	{"coat": 0x8E3B35, "trim": 0xE8D8C0, "pants": 0x2E2E38, "boots": 0x3A2A20, "skin": 0x8A5A3C, "hair": 0x1E1612, "hairStyle": "curly", "earmuffs": true, "scale": 0.98},
	{"coat": 0x4F6B5A, "trim": 0xE8D8C0, "pants": 0x3A3440, "boots": 0x3A2A20, "skin": 0xF2CDB0, "hair": 0x8A8A88, "hairStyle": "short", "beard": true, "glasses": true, "scale": 1.04},
	{"coat": 0xC9822E, "trim": 0xE8D8C0, "pants": 0x3A4050, "boots": 0x3A2A20, "skin": 0xD89C78, "hair": 0x3A2618, "hairStyle": "bun", "scarf": 0x7A4A6A, "scale": 0.93},
	{"coat": 0x5B4A7A, "trim": 0xE8D8C0, "pants": 0x34343C, "boots": 0x3A2A20, "skin": 0xE2B08A, "hair": 0x2A1A14, "hairStyle": "long", "hat": "beanie", "hatColor": 0xE2C28A, "scale": 1.0},
	{"coat": 0x2F6F73, "trim": 0xE8D8C0, "pants": 0x40384A, "boots": 0x3A2A20, "skin": 0xC88A64, "hair": 0x1E1612, "hairStyle": "braid", "scarf": 0xD8B04A, "scale": 0.95},
	{"coat": 0xB0473A, "trim": 0xE8D8C0, "pants": 0x3B3A4A, "boots": 0x3A2A20, "skin": 0xEAC0A0, "hair": 0xD8C8A0, "hairStyle": "short", "mustache": true, "hat": "beanie", "hatColor": 0x3A4A5A, "scale": 1.06},
	{"coat": 0xD9A53A, "trim": 0xE8D8C0, "pants": 0x2A2A30, "boots": 0x3A2A20, "skin": 0x9A6A4A, "hair": 0x1E1612, "hairStyle": "short", "backpack": true, "scale": 1.01},
	{"coat": 0x6C8EBF, "trim": 0xE8D8C0, "pants": 0x3A3A44, "boots": 0x3A2A20, "skin": 0xF2D2B6, "hair": 0xB0623A, "hairStyle": "long", "earmuffs": true, "scarf": 0xC0392B, "scale": 0.91},
	{"coat": 0x4A4A52, "trim": 0xE8D8C0, "pants": 0x2E2E38, "boots": 0x3A2A20, "skin": 0xD8A882, "hair": 0xC8C8C4, "hairStyle": "bun", "scarf": 0x5A7A4A, "glasses": true, "scale": 0.94},
	{"coat": 0x6B3F5A, "trim": 0xE8D8C0, "pants": 0x34343E, "boots": 0x3A2A20, "skin": 0xE2B08A, "hair": 0x6A4A30, "hairStyle": "short", "bigBeard": true, "scale": 1.07},
	{"coat": 0x2E4A3A, "trim": 0xE8D8C0, "pants": 0x4A3A30, "boots": 0x3A2A20, "skin": 0xF0C8A8, "hair": 0x5A3720, "hairStyle": "pony", "hat": "beanie", "hatColor": 0xC24A3A, "scale": 0.89},
]

## Each clerk's home, where they walk after closing (TownFolk.CLERKS). The gas station never closes.
const CLERK_HOMES := {"bakery": "home_house06", "grocery": "home_house02", "cafe": "home_house12", "diner": "home_house14",
	"records": "home_house15", "post": "home_house03", "hardware": "home_house04", "gas": "", "garage": ""}


## Everyone on a timetable: the regulars, and the clerks (at the counter from opening (wake-up) while their shop is
## open, then home). A clerk's `kind` is their shop.
static func everyone() -> Array:
	var out: Array = REGULARS.duplicate()
	for kind in CLERKS:
		var c: Dictionary = CLERKS[kind].duplicate()
		c.kind = kind
		c.home = CLERK_HOMES[kind]
		c.day = [[TownPlaces.OPENS, kind + "_clerk", "work"]]
		if CLERK_HOMES[kind] != "":   # the gas station and its garage never close
			c.day.append([TownPlaces.DINER_CLOSE if kind == "diner" else TownPlaces.SHOPS_CLOSE, c.home, "home"])
		out.append(c)
	return out


## Where `f` (an everyone() entry) is at sky hour `hour`, from the timetable alone: {place, walking, from, to, t (0-1 of the
## walk)}; `place` is where they are or, walking, where they're headed. `walk_hours(from, to) -> float` (TownLife.walk_hours).
static func where(f: Dictionary, hour: float, walk_hours: Callable) -> Dictionary:
	var day: Array = f.day
	var i := -1
	while i + 1 < day.size() and float(day[i + 1][0]) <= hour:
		i += 1
	if i < 0:
		return {"place": f.home, "walking": false, "from": f.home, "to": f.home, "t": 1.0}
	var to: String = day[i][1]
	var from: String = f.home if i == 0 else day[i - 1][1]
	var h0 := float(day[i][0])
	if h0 > TownPlaces.OPENS:
		var wh := float(walk_hours.call(from, to))
		if wh > 0.0 and hour - h0 < wh:
			return {"place": to, "walking": true, "from": from, "to": to, "t": (hour - h0) / wh}
	return {"place": to, "walking": false, "from": from, "to": to, "t": 1.0}


## Walks start from a clerk's door, not from behind the counter (the island counters close off the space behind them).
static func walk_from(place: String) -> String:
	return place.trim_suffix("_clerk") + "_door_out" if place.ends_with("_clerk") else place

## Town life PR 4: what a regular says, by their trait and how many nights you've met them (tier). `known` lines may use
## {name} (their first name) and {doing} (DOING for the current entry, after "I'm").
const LINES := {
	"chatty": {
		"stranger": ["Oh, a new face! You're the one with the inn up the hill?", "I taught half this town to read. Come find me, I talk."],
		"hello": ["There you are again! I was just telling somebody about the snow."],
		"known": ["Call me {name}, everyone does. Well, everyone who passed my class.", "I'm {doing}. Walk with me and I'll tell you about the winter of the big drifts."]},
	"quiet": {
		"stranger": ["Evening.", "Cold one."],
		"hello": ["You again. Good."],
		"known": ["It's {name}. You've earned that much.", "I'm {doing}. You can stay, if you don't scare the fish."]},
	"kind": {
		"stranger": ["Hello, love. You look frozen. Do you have a proper scarf?"],
		"hello": ["Nice to see you again. Keeping warm up there?"],
		"known": ["It's your {name}. I've been saving a smile for you.", "I'm {doing}. Sit a minute, it's better with company."]},
	"gruff": {
		"stranger": ["Hm. Innkeeper, are you? Don't let the pipes freeze."],
		"hello": ["Still here, then. Most don't last past the first big snow."],
		"known": ["{name}. Say it right and I might even answer.", "I'm {doing}. Don't make a fuss about it."]},
	"dreamy": {
		"stranger": ["Oh! Sorry, I was watching the snow come down."],
		"hello": ["Hi again. Did you see the sky tonight? It's doing the thing."],
		"known": ["I'm {name}, in case the snow covered it up.", "I'm {doing}. Or I was, before I started thinking about stars."]},
	"tired": {
		"stranger": ["Mm? Sorry. Long night of ploughing."],
		"hello": ["Road's clear up to yours. Mostly."],
		"known": ["{name}. I'd shake your hand, but mine's still thawing.", "I'm {doing}. Then bed. Probably."]},
}

## activity (a day entry) -> [on the way there, there]
const DOING := {
	"buy": ["off to the bakery", "picking up bread"], "watch": ["off to the bridge", "watching the river"],
	"coffee": ["off for a coffee", "having a coffee"], "supper": ["off to supper", "having supper"],
	"home": ["heading home", "at home"], "fish": ["off to the dock", "fishing"],
	"sit": ["off to my bench", "sitting a while"], "knit": ["off to my bench", "knitting"],
	"browse": ["off to the record shop", "looking for a record"], "stroll": ["off to the square", "taking the air"],
	"look": ["off to the overlook", "looking out over the valley"], "stars": ["off to see the stars", "counting stars"],
	"post": ["off to the post office", "posting a letter"], "errand": ["off to the grocery", "running an errand"],
	"dream": ["off to the bridge", "daydreaming"], "cocoa": ["off for a cocoa", "having a cocoa"],
	"parts": ["off to the hardware shop", "after a part for the plough"], "fuel": ["off to the gas station", "fuelling up"],
	"work": ["off to work", "working"],
}


static func tier(met: int) -> String:
	return "stranger" if met <= 0 else ("hello" if met < 3 else "known")


static func talk_lines(f: Dictionary, met: int, doing: String) -> Array:
	var names := {"name": String(f.name).get_slice(" ", 0), "doing": doing}
	return LINES[f.trait][tier(met)].map(func(l): return String(l).format(names))


## The activity of the entry they're on at `hour` ("home" before the first).
static func activity(f: Dictionary, hour: float) -> String:
	var a := "home"
	for e in f.day:
		if float(e[0]) <= hour:
			a = e[2]
	return a


## activity -> what they hold while they're at it (town_hold.gd). A cup goes with them when they leave.
const PROPS := {"fish": "rod", "knit": "knit", "coffee": "mug", "cocoa": "mug", "supper": "mug"}


## The activity of the entry before the one they're on at `hour`: what they're walking away from.
static func left_off(f: Dictionary, hour: float) -> String:
	var a := ["home", "home"]
	for e in f.day:
		if float(e[0]) <= hour:
			a.append(e[2])
	return a[-2]
