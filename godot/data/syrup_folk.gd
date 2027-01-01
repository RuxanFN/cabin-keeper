class_name SyrupFolk
## The two who run Birch Hill Syrup (syrup_mill.gd) and what they say. `chat` turns one script a visit, `poke` is a word out loud to someone near.

const ODILE := {"key": "odile", "name": "Odile Marchand", "role": "Sugar maker", "look": {"tripo": "syrup_odile"}}
const PERCY := {"key": "percy", "name": "Percy Marchand", "role": "Minds the counter", "look": {"tripo": "syrup_percy"}}

const ODILE_CHAT := [
	["(warm) Shut the door, dear, you'll let the steam out. There. Welcome to Birch Hill.",
		{"you": "What are you making?"}, "Syrup. Forty buckets of sap for one of these. The rest goes up through the roof.",
		"The front of the pan is yours if you want a go. Keep the fire steady, and draw it off when it's amber."],
	["My grandmother boiled on this pan. She could tell the color by the smell.", {"you": "Can you?"}, "(proud) On a good night. On a bad one I burn it like everyone else."],
	["Everybody says sap won't run in the deep winter. These old maples never listened.", {"you": "Lucky for the pancakes."}, "(laughs) Lucky for all of us."],
	["The boil doesn't wait for bedtime, so neither do I. Percy brings me soup.", {"you": "Every night?"}, "He burns it. I eat it. That's family."],
	["You keep the cabin up the mountain. Ada bought a bottle here every autumn.", {"you": "What did she put it on?"}, "(fond) Everything. Pancakes first. She said nobody ever left a plate."],
]
const ODILE_BURNT := ["Too fast a fire and it scorches. Too slow and you're here till spring.", "Dark syrup isn't bad syrup. It's stubborn syrup."]
const PERCY_HELLO := [
	"Evening! Try a maple leaf, they're free. Take two, my aunt isn't looking.",
	"Mind the barrel, the pancakes are for tasting. I've tasted nine.",
	"Every bottle on that shelf, I corked it. Every cork, I dropped at least once.",
	"Cold out? It's never cold in here. My eyebrows have forgotten what cold is.",
	"The red cans keep best. The glass ones look best. I say buy both.",
]
const ODILE_POKE := ["Steady, steady...", "Smell that? Nearly there.", "Mind the pan, it's hot.", "More wood soon."]
const PERCY_POKE := ["Hello! Come and have a look.", "Forty-one, forty-two... oh. Hello!", "Free maple leaves on the counter."]
const DONE := {
	"perfect": "(delighted) Look at that color. Three bottles, and I couldn't have done it better.",
	"good": "Good and sweet. Two bottles for your shelf.",
	"plain": "A little rough, but it's syrup. One bottle to take home.",
}
