class_name TownFolk
## The people of Maplewood Falls (town life, docs/superpowers/specs/2026-12-12-town-life-design.md). For now the clerks:
## one per shop.gd `kind`, plus the gas station's. Each stands at `<kind>_clerk` (data/town_places.gd) while the shop is
## open. `hello` is the greeting on the keeper's first visit of the night, `again` the one line on later visits; `key`
## counts toward g.townMet (TownLife.meet). `look` is guests_data's shape (Guest._dress); indoors they wear sweaters.

const CLERKS := {
	"bakery": {"key": "bakery_clerk", "name": "Rosie Albrecht", "role": "Baker",
		"look": {"tripo": "rosie", "coat": 0xD9C3A0, "coatStyle": "sweater", "pants": 0x4A3A30, "boots": 0x5A3A26, "skin": 0xF0C8A8, "hair": 0xB0623A, "hairStyle": "bun", "scale": 0.97},
		"hello": ["Mind the flour, it gets everywhere. Even in the snow.", "The rolls came out an hour ago. Still warm, if you're quick."],
		"again": ["Back for another? I'd be worried if you weren't."]},
	"grocery": {"key": "grocery_clerk", "name": "Walt Pruitt", "role": "Grocer",
		"look": {"tripo": "walt", "coat": 0x5C7A4A, "coatStyle": "sweater", "pants": 0x3B3A4A, "boots": 0x4A3424, "skin": 0xE2B08A, "hair": 0x8A8A88, "hairStyle": "short", "mustache": true, "glasses": true, "scale": 1.02},
		"hello": ["Evening. Stocking up for the cabin?", "Baskets are by the door. The crates are heavier than they look."],
		"again": ["Forget something? Happens to me twice a day."]},
	"cafe": {"key": "cafe_clerk", "name": "June Okafor", "role": "Barista",
		"look": {"tripo": "june", "coat": 0x8E5A3C, "coatStyle": "sweater", "pants": 0x2E2E38, "boots": 0x3A2A20, "skin": 0x8A5A3C, "hair": 0x1E1612, "hairStyle": "curly", "scale": 0.98},
		"hello": ["Hi! Come in out of the cold.", "The machine's warmed up. It's the warmest thing in town."],
		"again": ["The usual? I'm learning your usual."]},
	"diner": {"key": "diner_clerk", "name": "Dot Kessler", "role": "Diner cook",
		"look": {"tripo": "dot", "coat": 0xC24A3A, "coatStyle": "sweater", "pants": 0x3B3A4A, "boots": 0x5A3A26, "skin": 0xEAC0A0, "hair": 0xD8C8A0, "hairStyle": "pony", "scale": 1.0},
		"hello": ["Sit anywhere, hon. Coffee's always on.", "Pie's cherry tonight. Don't tell the bakery it's better."],
		"again": ["Look who's back. Coffee?"]},
	"records": {"key": "records_clerk", "name": "Theo Marsh", "role": "Record seller",
		"look": {"tripo": "theo", "coat": 0x2E3A5A, "coatStyle": "sweater", "pants": 0x2A2A30, "boots": 0x2A2420, "skin": 0xD8A882, "hair": 0x3A2618, "hairStyle": "long", "beard": true, "scale": 1.03},
		"hello": ["Hey. Flip through anything you like.", "Winter records are by the window. Slow ones, for snowy nights."],
		"again": ["Something new came in. Probably. Have a look."]},
	"post": {"key": "post_clerk", "name": "Agnes Vale", "role": "Postmistress",
		"look": {"tripo": "agnes", "coat": 0x3F5E7A, "coatStyle": "sweater", "pants": 0x34343E, "boots": 0x3A2A20, "skin": 0xF2CDB0, "hair": 0xC8C8C4, "hairStyle": "bun", "glasses": true, "scale": 0.95},
		"hello": ["Good evening. Letters, parcels, or a crate for the hill?", "The mail goes up the mountain when the road allows. It usually allows."],
		"again": ["Another crate? The porch will need a bigger porch."]},
	"hardware": {"key": "hardware_clerk", "name": "Gus Brennan", "role": "Hardware man",
		"look": {"tripo": "gus", "coat": 0x8A5A2A, "coatStyle": "sweater", "pants": 0x3A4050, "boots": 0x4A3424, "skin": 0xD89C78, "hair": 0x5A3720, "hairStyle": "short", "bigBeard": true, "scale": 1.06},
		"hello": ["Evening. Whatever's broken, we've got a thing for it.", "The board's got everything for the cabin. Take your time."],
		"again": ["Back already? Good. Means it's working."]},
	"clothing": {"key": "clothing_clerk", "name": "Marnie Fields", "role": "Clothier",
		"look": {"tripo": "marnie", "coat": 0xD39A38, "coatStyle": "sweater", "pants": 0x4A5A78, "boots": 0x7A4A2C, "skin": 0xE6B48E, "hair": 0xA4522A, "hairStyle": "braid", "glasses": true, "scale": 0.98},
		"hello": ["Come in, come in. That coat's seen some winters.", "Try anything on. The mirror's honest, and I'm kind."],
		"again": ["Still cold out? Then you're still in the right place."]},
	"music": {"key": "music_clerk", "name": "Frankie Doyle", "role": "Loose Strings",
		"look": {"tripo": "frankie", "coat": 0xA83A32, "coatStyle": "sweater", "pants": 0x4A5E80, "boots": 0x26222A, "skin": 0xD9A07C, "hair": 0x33221E, "hairStyle": "long", "hat": "beanie", "hatColor": 0x5E3558, "scale": 0.99},
		"hello": ["Hey, welcome in. Everything's in tune. Mostly.", "Go on, try the one on the rug. That's what it's there for."],
		"again": ["Back for more noise? Good. It's too quiet up here."]},
	"gas": {"key": "gas_clerk", "name": "Ray Hollis", "role": "Gas station",
		"look": {"tripo": "ray", "coat": 0x9A3A2E, "trim": 0xE2C28A, "pants": 0x3A3A44, "boots": 0x3A2A20, "skin": 0xE0AC85, "hair": 0x6A4A30, "hairStyle": "short", "hat": "beanie", "scale": 1.0},
		"hello": ["Pumps are self-serve. Pay as you go.", "Open all night. Somebody's got to be."],
		"again": ["Still out driving? Careful on the pass."]},
	"garage": {"key": "garage_clerk", "name": "Dell Hollis", "role": "Mechanic",
		"look": {"tripo": "dell", "coat": 0x33507A, "trim": 0xC8442E, "pants": 0x2E4266, "boots": 0x2A2420, "skin": 0xC98E68, "hair": 0x2E2420, "hairStyle": "short", "hat": "beanie", "scale": 1.03},
		"hello": ["Dell. Ray runs the pumps, I fix what comes in on a rope."],
		"again": []},
	# the east side. Four of them also stay at the inn: `guest` is their key there (guests.gd), and that night they are off work (`staying`)
	"cinema": {"key": "cinema_clerk", "name": "Winnie Crane", "role": "Ticket lady",
		"look": {"tripo": "librarian", "coat": 0xC99A3A, "scale": 0.97},
		"hello": ["Tickets, popcorn, or a warm seat? We do all three.", "Snowed In is on again. I've seen it forty times. I still worry about the moose."],
		"again": ["Back for the ending? Don't tell me. I like to be surprised."]},
	"pets": {"key": "pets_clerk", "name": "Hilde Brunner", "role": "Dairy farmer, minding the pet store", "guest": "farmer",
		"look": {"tripo": "farmer", "coat": 0xA83A34},
		"hello": ["The cows give me the winter off, so I mind the puppies.", "You can hold a bunny. Two, if you sit down first."],
		"again": ["They remember you. The tortoises will too, by spring."]},
	"police": {"key": "police_clerk", "name": "Inspector Moss", "role": "Valley detective", "guest": "detective",
		"look": {"tripo": "detective", "coat": 0x9C8460, "scale": 1.02},
		"hello": ["Inspector Moss. If it's about the scarves, I have eleven suspects and they are all statues.", "Take a donut. That is not a trap. Probably."],
		"again": ["You again. Returning to the scene of the donut, I see."]},
	"fire": {"key": "fire_clerk", "name": "Ivy Renner", "role": "Firefighter",
		"look": {"tripo": "hardhat", "coat": 0xE0702A},
		"hello": ["Quiet night. The best kind. There's chili on, if you're brave.", "No fires. One cat, one tree. The cat won, for a while."],
		"again": ["Chimney swept? Good. Then you're only here for the chili."]},
	"burger": {"key": "burger_clerk", "name": "Nora Finch", "role": "Employee of the month",
		"look": {"tripo": "countrygirl", "coat": 0x4A6A90, "scale": 0.98},
		"hello": ["Welcome to Burger Moose! I'm Nora. I'm all of the staff.", "Employee of the month, five months running. It's a tough field. It's me."],
		"again": ["Back for the Big Antler? Three people have finished it. No pressure."]},
	"pizza": {"key": "pizza_clerk", "name": "Chef Auguste", "role": "Head chef", "guest": "auguste",
		"look": {"tripo": "chef", "coat": 0xF2F0E8, "scale": 1.04, "w": 1.12},
		"hello": ["Welcome to Summit Pies. Here, I cook. You judge. Quietly.", "The dough rests, the oven roars. Do not rush either of them."],
		"again": ["Ah, you return. Naturally. You have tasted the crust."]},
	"doctor": {"key": "doctor_clerk", "name": "Dr. Ilse Brandt", "role": "Valley doctor", "guest": "ilse",
		"look": {"tripo": "doctor", "coat": 0xEDEBE4, "scale": 0.98},
		"hello": ["Come in, sit down. Any coughs, sneezes, or cold toes?", "Hat, soup, sleep. I could close the practice if people listened."],
		"again": ["Still healthy? Good. Have a lollipop anyway."]},
}


## Town life PR 3: the regulars, each on a whole day over TownPlaces in sky hours (5 AM is 5, the next 5 AM 29):
## `[hour, place, activity]`, leaving the place before at `hour` and getting there a walk later (TownLife.walk_hours). "up",
## "breakfast" and "bed" (asleep) are at `home` (a house door, TownPlaces' home_*). Each place out keeps to one neighbourhood
## (`hood`) between two trips home, leaves time for every walk, and never sends anyone into a shop after hours
## (check_town_life.gd). `trait` drives their talk in PR 4.
const REGULARS: Array[Dictionary] = [
	{"key": "mara", "name": "Mara Lind", "role": "Retired teacher", "trait": "chatty", "home": "home_house14",
		"look": {"tripo": "mara", "coat": 0x7A4A6A, "trim": 0xE8D8C0, "pants": 0x3A3440, "boots": 0x4A3424, "skin": 0xF0CDB0, "hair": 0xD0D0CC, "hairStyle": "bun", "scarf": 0xD8B04A, "glasses": true, "scale": 0.94},
		"day": [[5.0, "home_house14", "bed"], [6.5, "home_house14", "up"], [7.0, "home_house14", "breakfast"], [7.75, "path_house14", "shovel"], [9.0, "post_counter", "post"], [10.5, "home_house14", "home"], [14.0, "bakery_counter", "buy"], [16.0, "bridge_rail", "watch"], [18.5, "cafe_counter", "coffee"], [20.5, "diner_counter", "supper"], [23.0, "home_house14", "home"], [24.0, "home_house14", "bed"]]},
	{"key": "elias", "name": "Elias Brandt", "role": "Ice fisher", "trait": "quiet", "home": "home_house15",
		"look": {"tripo": "elias", "coat": 0x3E5A4A, "trim": 0xC8B890, "pants": 0x34343C, "boots": 0x3A2A20, "skin": 0xD8A07A, "hair": 0x6A6660, "hairStyle": "short", "beard": true, "hat": "beanie", "hatColor": 0x8A6A3A, "scale": 1.04},
		"day": [[5.0, "home_house15", "up"], [5.25, "home_house15", "breakfast"], [6.0, "path_house15", "shovel"], [7.5, "bench_dock_1", "fish"], [10.0, "home_house15", "home"], [14.5, "bench_dock_1", "fish"], [19.0, "home_house15", "home"], [20.5, "bench_square_1", "sit"], [24.5, "home_house15", "home"], [26.0, "home_house15", "bed"]]},
	{"key": "hazel", "name": "Hazel Moss", "role": "Knitter", "trait": "kind", "home": "home_house12",
		"look": {"tripo": "hazel", "coat": 0xB0603A, "trim": 0xF0E2C8, "pants": 0x40384A, "boots": 0x5A3A26, "skin": 0xC88A64, "hair": 0x2A1A14, "hairStyle": "curly", "scarf": 0x5A7A9A, "earmuffs": true, "scale": 0.97},
		"day": [[5.0, "home_house12", "bed"], [7.0, "home_house12", "up"], [7.5, "home_house12", "breakfast"], [9.0, "path_house12", "shovel"], [10.25, "grocery_counter", "errand"], [12.0, "home_house12", "home"], [14.5, "square", "stroll"], [16.0, "bench_square_1", "knit"], [19.0, "records_counter", "browse"], [21.0, "bench_square_3", "knit"], [22.5, "home_house12", "home"], [25.5, "home_house12", "bed"]]},
	{"key": "otto", "name": "Otto Brun", "role": "Retired miller", "trait": "gruff", "home": "home_house08",
		"look": {"tripo": "otto", "coat": 0x5A4632, "trim": 0xD8C8A8, "pants": 0x3A3A44, "boots": 0x3A2A20, "skin": 0xE2B08A, "hair": 0x9A9A96, "hairStyle": "short", "bigBeard": true, "hat": "beanie", "hatColor": 0x3A4A5A, "scale": 1.05},
		"day": [[5.0, "home_house08", "up"], [5.25, "home_house08", "breakfast"], [6.5, "path_house08", "shovel"], [8.0, "bench_square_3", "sit"], [10.0, "home_house08", "home"], [15.0, "bench_overlook_1", "look"], [18.0, "home_house08", "home"], [21.0, "bench_overlook_1", "stars"], [23.5, "home_house08", "home"], [24.75, "home_house08", "bed"]]},
	{"key": "pip", "name": "Pip Pruitt", "role": "Student", "trait": "dreamy", "home": "home_house02",
		"look": {"tripo": "pip", "coat": 0x4A7AA0, "trim": 0xF0E8D8, "pants": 0x2E2E38, "boots": 0x6A3A2A, "skin": 0xF2D2B6, "hair": 0xC07A3A, "hairStyle": "braid", "scarf": 0xC0392B, "hat": "beanie", "hatColor": 0xE2C28A, "scale": 0.9},
		"day": [[5.0, "home_house02", "bed"], [9.0, "home_house02", "up"], [9.5, "home_house02", "breakfast"], [10.5, "cafe_counter", "cocoa"], [12.0, "home_house02", "home"], [14.0, "post_counter", "post"], [16.67, "grocery_counter", "errand"], [18.5, "bridge_rail", "dream"], [20.5, "cafe_counter", "cocoa"], [23.0, "home_house02", "home"], [26.0, "home_house02", "bed"]]},
	{"key": "bram", "name": "Bram Holt", "role": "Snowplough driver", "trait": "tired", "home": "home_house01",
		"look": {"tripo": "bram", "coat": 0xD08A2A, "trim": 0x3A3A3A, "pants": 0x34343E, "boots": 0x2A2420, "skin": 0x9A6A4A, "hair": 0x1E1612, "hairStyle": "short", "mustache": true, "hat": "beanie", "hatColor": 0x2E3A5A, "scale": 1.08},
		"day": [[5.0, "home_house01", "bed"], [10.0, "home_house01", "up"], [10.5, "home_house01", "breakfast"], [12.0, "bakery_counter", "buy"], [14.0, "home_house01", "home"], [16.45, "hardware_counter", "parts"], [18.0, "gas_door_out", "fuel"], [23.5, "diner_counter", "coffee"], [25.5, "home_house01", "home"], [28.0, "home_house01", "bed"]]},
	{"key": "amos", "name": "Amos Fenn", "role": "Plays in the bandstand", "trait": "tuneful", "home": "home_house01",   # only some days: `where`
		"look": {"tripo": "syrup_amos", "coat": 0x9C5432, "trim": 0xD29A34, "pants": 0x4E5566, "boots": 0x6E4A30, "skin": 0xE3B28E, "hair": 0xE2DED6, "hairStyle": "short", "mustache": true, "scale": 0.98},
		"day": [[5.0, "home_house01", "bed"], [7.0, "home_house01", "up"], [7.5, "home_house01", "breakfast"], [9.0, "bandstand", "play"], [12.5, "home_house01", "home"], [14.25, "bandstand", "play"], [20.75, "home_house01", "home"], [25.0, "home_house01", "bed"]]},
]


## Town life PR 5: the background crowd's looks (town_crowd.gd), `look` in guests_data's shape.
const OUTFITS: Array[Dictionary] = [
	{"tripo": "crowd1", "coat": 0x3D5A80, "trim": 0xE8D8C0, "pants": 0x3B3A4A, "boots": 0x3A2A20, "skin": 0xE0AC85, "hair": 0x5A3720, "hairStyle": "short", "hat": "beanie", "hatColor": 0x8E3B35, "scale": 1.02},
	{"tripo": "crowd2", "coat": 0x7A4E2D, "trim": 0xE8D8C0, "pants": 0x34343E, "boots": 0x3A2A20, "skin": 0xF0CDB0, "hair": 0xC07A3A, "hairStyle": "pony", "scarf": 0x3F5E7A, "scale": 0.96},
	{"tripo": "crowd3", "coat": 0x8E3B35, "trim": 0xE8D8C0, "pants": 0x2E2E38, "boots": 0x3A2A20, "skin": 0x8A5A3C, "hair": 0x1E1612, "hairStyle": "curly", "earmuffs": true, "scale": 0.98},
	{"tripo": "crowd4", "coat": 0x4F6B5A, "trim": 0xE8D8C0, "pants": 0x3A3440, "boots": 0x3A2A20, "skin": 0xF2CDB0, "hair": 0x8A8A88, "hairStyle": "short", "beard": true, "glasses": true, "scale": 1.04},
	{"tripo": "crowd5", "coat": 0xC9822E, "trim": 0xE8D8C0, "pants": 0x3A4050, "boots": 0x3A2A20, "skin": 0xD89C78, "hair": 0x3A2618, "hairStyle": "bun", "scarf": 0x7A4A6A, "scale": 0.93},
	{"tripo": "crowd6", "coat": 0x5B4A7A, "trim": 0xE8D8C0, "pants": 0x34343C, "boots": 0x3A2A20, "skin": 0xE2B08A, "hair": 0x2A1A14, "hairStyle": "long", "hat": "beanie", "hatColor": 0xE2C28A, "scale": 1.0},
	{"tripo": "crowd7", "coat": 0x2F6F73, "trim": 0xE8D8C0, "pants": 0x40384A, "boots": 0x3A2A20, "skin": 0xC88A64, "hair": 0x1E1612, "hairStyle": "braid", "scarf": 0xD8B04A, "scale": 0.95},
	{"tripo": "crowd8", "coat": 0xB0473A, "trim": 0xE8D8C0, "pants": 0x3B3A4A, "boots": 0x3A2A20, "skin": 0xEAC0A0, "hair": 0xD8C8A0, "hairStyle": "short", "mustache": true, "hat": "beanie", "hatColor": 0x3A4A5A, "scale": 1.06},
	{"tripo": "crowd9", "coat": 0xD9A53A, "trim": 0xE8D8C0, "pants": 0x2A2A30, "boots": 0x3A2A20, "skin": 0x9A6A4A, "hair": 0x1E1612, "hairStyle": "short", "backpack": true, "scale": 1.01},
	{"tripo": "crowd10", "coat": 0x6C8EBF, "trim": 0xE8D8C0, "pants": 0x3A3A44, "boots": 0x3A2A20, "skin": 0xF2D2B6, "hair": 0xB0623A, "hairStyle": "long", "earmuffs": true, "scarf": 0xC0392B, "scale": 0.91},
	{"tripo": "crowd11", "coat": 0x4A4A52, "trim": 0xE8D8C0, "pants": 0x2E2E38, "boots": 0x3A2A20, "skin": 0xD8A882, "hair": 0xC8C8C4, "hairStyle": "bun", "scarf": 0x5A7A4A, "glasses": true, "scale": 0.94},
	{"tripo": "crowd12", "coat": 0x6B3F5A, "trim": 0xE8D8C0, "pants": 0x34343E, "boots": 0x3A2A20, "skin": 0xE2B08A, "hair": 0x6A4A30, "hairStyle": "short", "bigBeard": true, "scale": 1.07},
	{"tripo": "crowd13", "coat": 0x2E4A3A, "trim": 0xE8D8C0, "pants": 0x4A3A30, "boots": 0x3A2A20, "skin": 0xF0C8A8, "hair": 0x5A3720, "hairStyle": "pony", "hat": "beanie", "hatColor": 0xC24A3A, "scale": 0.89},
]

## The crowd's households, one per OUTFITS look.
## `home`, and the hours they get `up` and go to `bed`; their errands in between are TownCrowd's.
const CAST: Array[Dictionary] = [
	{"home": "home_house01", "up": 6.5, "bed": 23.0}, {"home": "home_house01", "up": 7.0, "bed": 23.5},
	{"home": "home_house03", "up": 8.0, "bed": 22.5}, {"home": "home_house03", "up": 6.0, "bed": 21.5},
	{"home": "home_house04", "up": 9.0, "bed": 24.5}, {"home": "home_house04", "up": 10.0, "bed": 26.0},
	{"home": "home_house06", "up": 7.5, "bed": 22.0}, {"home": "home_house06", "up": 11.0, "bed": 29.0},
	{"home": "home_house08", "up": 6.0, "bed": 22.0}, {"home": "home_house08", "up": 8.0, "bed": 23.0},
	{"home": "home_house02", "up": 10.0, "bed": 27.0},
	{"home": "home_house14", "up": 11.0, "bed": 29.0},
	{"home": "home_house15", "up": 9.0, "bed": 28.5},
]

## Each clerk's home (TownFolk.CLERKS). Ray and Dell Hollis share house 09.
const CLERK_HOMES := {"bakery": "home_house06", "grocery": "home_house02", "cafe": "home_house12", "diner": "home_house14",
	"records": "home_house15", "post": "home_house03", "hardware": "home_house04", "clothing": "home_house08", "music": "home_house04", "gas": "home_house09", "garage": "home_house09",
	"cinema": "home_lot15", "pets": "home_lot15", "police": "home_lot22", "fire": "home_lot22", "burger": "home_lot17", "pizza": "home_lot18", "doctor": "home_lot17"}
## A shop clerk's day after up (5) and breakfast: [leave for work, leave for the meal break, where, leave for work again,
## bed]; home at closing. A clerk with a `sweep_*` place sweeps there for the first SWEEP hours of the day. Ray and Dell have no shop to shut: [leave for work, leave for home, bed].
const CLERK_DAYS := {
	"bakery": [6.0, 12.0, "cafe_counter", 13.0, 26.0], "grocery": [7.5, 11.0, "diner_counter", 12.0, 27.0],
	"cafe": [6.0, 13.0, "bridge_rail", 14.0, 28.0], "diner": [5.5, 14.5, "home_house14", 15.25, 27.0],
	"records": [7.75, 12.5, "bench_square_2", 13.5, 26.0], "post": [7.75, 13.0, "cafe_counter", 14.0, 26.5],
	"hardware": [5.5, 12.0, "bridge_rail", 12.75, 27.0],
	"clothing": [6.75, 13.0, "home_house08", 14.5, 27.25],
	"cinema": [7.5, 13.0, "burger_counter", 14.0, 26.5], "pets": [6.5, 12.0, "home_lot15", 13.0, 26.75],
	"police": [5.75, 12.0, "burger_counter", 13.0, 27.0], "fire": [5.5, 13.5, "home_lot22", 14.25, 26.5],
	"burger": [6.0, 14.75, "pizza_counter", 15.25, 27.5], "pizza": [6.5, 10.75, "burger_counter", 12.0, 27.0],
	"doctor": [7.0, 13.0, "pizza_counter", 14.25, 27.75],
	"music": [7.0, 11.75, "clothing_counter", 12.75, 28.4],
	"gas": [5.75, 19.0, 27.5], "garage": [6.0, 19.5, 27.75],
}


const SWEEP := 1.75
const SWEEP_FAR := {"cafe": 3.0}   ## June walks in from across the lake road


## Everyone on a timetable: the regulars, and the clerks. A clerk's `kind` is their shop. A shop keeps its hours while its
## clerk is out; the player can still buy (shop.gd).
static func everyone() -> Array:
	var out: Array = REGULARS.duplicate()
	for kind in CLERKS:
		var c: Dictionary = CLERKS[kind].duplicate()
		var home: String = CLERK_HOMES[kind]
		var work: String = kind + "_clerk"
		var d: Array = CLERK_DAYS[kind]
		c.kind = kind
		c.home = home
		c.day = [[5.0, home, "up"], [5.25, home, "breakfast"]]
		if TownPlaces.PLACES.has("sweep_" + kind):
			c.day += [[d[0], "sweep_" + kind, "sweep"], [d[0] + SWEEP_FAR.get(kind, SWEEP), work, "work"]]
		else:
			c.day += [[d[0], work, "work"]]
		if d.size() == 3:
			c.day += [[d[1], home, "home"], [d[2], home, "bed"]]
		else:
			c.day += [[d[1], d[2], "lunch"], [d[3], work, "work"],
				[TownPlaces.DINER_CLOSE if kind == "diner" else TownPlaces.SHOPS_CLOSE, home, "home"], [d[4], home, "bed"]]
		out.append(c)
	return out


## The keeper's car has crash damage: Dell waits at the garage for it, whatever the hour.
static func car_damaged() -> bool:
	var d = GameState.g.get("dents", {})
	return d is Dictionary and d.values().any(func(v): return int(v) > 0)


## A clerk's inn self (`guest`) is among tonight's guests there: they can't be in two places.
static func staying(guest: String) -> bool:
	var mgr := (Engine.get_main_loop() as SceneTree).get_first_node_in_group("guests_mgr") as Guests
	return mgr != null and mgr.guests.any(func(g): return g.data.get("key", "") == guest)


## Where `f` (an everyone() entry) is at sky hour `hour`, from the timetable alone: {place, walking, from, to, t (0-1 of the
## walk)}; `place` is where they are or, walking, where they're headed. `walk_hours(from, to) -> float` (TownLife.walk_hours).
static func where(f: Dictionary, hour: float, walk_hours: Callable) -> Dictionary:
	if f.key == "garage_clerk" and car_damaged():
		return {"place": "garage_clerk", "walking": false, "from": "garage_clerk", "to": "garage_clerk", "t": 1.0}
	if f.key == "police_clerk" and StoryPhone.expected():   # he said any hour
		return {"place": "police_clerk", "walking": false, "from": "police_clerk", "to": "police_clerk", "t": 1.0}
	if f.has("guest") and staying(f.guest):
		return {"place": f.home, "walking": false, "from": f.home, "to": f.home, "t": 1.0}
	if f.key == TownBusker.KEY and not TownBusker.out():
		return {"place": f.home, "walking": false, "from": f.home, "to": f.home, "t": 1.0}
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
		var wh := float(walk_hours.call(from, to, h0))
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
		"stranger": ["Oh, a new face! You're the one with the cabin up the hill?", "I taught half this town to read. Come find me, I talk."],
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
		"stranger": ["Hm. Cabin keeper, are you? Don't let the pipes freeze."],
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
	"tuneful": {
		"stranger": ["Evening, friend. Pull up a bit of railing.", "I play most days, when my fingers agree to it and the wind doesn't."],
		"hello": ["Back again? Then I must be doing something right.", "Any you'd like to hear, just hum it. I know the old ones."],
		"known": ["{name} Fenn, forty years on the river boats and never once in tune with the whistle.", "This old thing has crossed more mountains than your car has.", "I'm {doing}. Stay for the next one."]},
}

## What a regular says about the snow when stopped with the shovel in their hands, by trait: [any morning, after a blizzard].
const SHOVEL_LINES := {
	"chatty": ["Every winter I say I'll hire someone. Every winter, here I am.", "Up to my knees this morning! I measured it with the shovel."],
	"quiet": ["Good snow. Light.", "Heavy one. The fish can wait."],
	"kind": ["Just clearing a way for whoever comes by. Mind your step, love.", "Look at it all! Did your roof hold up there?"],
	"gruff": ["Snow falls, I move it. That's the whole arrangement.", "Shovelled this walk yesterday. Look at it. Look at it!"],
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
	"work": ["off to work", "working"], "lunch": ["off for a bite", "having a bite to eat"],
	"up": ["getting up", "just up"], "breakfast": ["heading home for breakfast", "having breakfast"],
	"bed": ["off to bed", "asleep"], "play": ["off to the bandstand", "playing a few old songs"],
	"shovel": ["off to clear the walk", "clearing the walk"], "sweep": ["off to work", "sweeping the step"],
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
const PROPS := {"fish": "rod", "knit": "knit", "coffee": "mug", "cocoa": "mug", "supper": "mug", "shovel": "shovel", "sweep": "broom"}


## The activity of the entry before the one they're on at `hour`: what they're walking away from.
static func left_off(f: Dictionary, hour: float) -> String:
	var a := ["home", "home"]
	for e in f.day:
		if float(e[0]) <= hour:
			a.append(e[2])
	return a[-2]
