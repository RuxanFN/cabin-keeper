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
}
