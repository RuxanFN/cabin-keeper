class_name Menus
## What every food place in town sells, and how its menu reads (scripts/food_counter.gd, menu_page.gd). An item's `id` is its
## clay model in food.glb (town_food.gd holds and eats it). `say` is what the keeper orders with, `line` what they think of it
## once it is gone. `stock` marks a box to take home: it fills the pantry once it is carried there.

const PLACES := {
	"diner": {"motto": "Coffee's always on", "ask": "What can I get you, hon? Menu's on the counter.", "served": "Coming right up, hon.", "off": "the kitchen",
		"paper": 0xF6EBD0, "ink": 0x4A2A22, "accent": 0xB3382C,
		"items": [
			{"id": "dinercoffee", "name": "Cup of coffee", "price": 1, "desc": "Hot, black, bottomless-ish", "say": "A cup of coffee, please.", "line": "This is a damn fine cup of coffee."},
			{"id": "pancakes", "name": "Pancakes", "price": 4, "desc": "Three high, butter, maple syrup", "say": "The pancakes, please. All the syrup.", "line": "Syrup all the way through. I may need a nap."},
			{"id": "grilledcheese", "name": "Grilled cheese", "price": 3, "desc": "Cut corner to corner", "say": "One grilled cheese, please.", "line": "Crisp outside, a whole avalanche of cheese inside."},
			{"id": "pieslice", "name": "Cherry pie", "price": 3, "desc": "A slice, with cream on top", "say": "A slice of the cherry pie, please.", "line": "Dot's right. Don't tell the bakery."},
			{"id": "pie", "name": "A pie to go", "price": 7, "desc": "Boxed, for the cabin", "say": "Could I get a whole pie to go?", "stock": 1},
			{"id": "pies", "name": "Three pies", "price": 18, "desc": "Tied with string, for a full cabin", "say": "Three pies to go, please. Full house tonight.", "stock": 3}]},
	"cafe": {"motto": "The warmest machine in town", "ask": "What can I make you? Have a look at the menu.", "served": "One second. This is the good part.", "off": "the back room",
		"paper": 0xF6EBD0, "ink": 0x3E2A1E, "accent": 0x7A4E30,
		"items": [
			{"id": "cafecoffee", "name": "Cup of coffee", "price": 2, "desc": "Dark roast, big mug", "say": "Just a coffee, please.", "line": "Strong and hot. Just what the cold called for."},
			{"id": "cappuccino", "name": "Cappuccino", "price": 3, "desc": "With a heart in the foam", "say": "A cappuccino, please.", "line": "Warm foam on a snowy day. Lovely."},
			{"id": "cocoa", "name": "Hot chocolate", "price": 3, "desc": "Marshmallows, obviously", "say": "A hot chocolate, please. With marshmallows.", "line": "Almost as good as the one at the cabin. Almost."},
			{"id": "muffin", "name": "Blueberry muffin", "price": 2, "desc": "Baked this morning", "say": "One of those blueberry muffins, please.", "line": "More blueberry than muffin. As it should be."},
			{"id": "pastries", "name": "Box of pastries", "price": 8, "desc": "A mixed box, for the cabin", "say": "A box of pastries to take home, please.", "stock": 1}]},
	"bakery": {"motto": "Out of the oven, into your mittens", "ask": "What'll it be? It's all on the menu there.", "served": "Careful, it's still warm.", "off": "the ovens",
		"paper": 0xF6EBD0, "ink": 0x5A2E28, "accent": 0xB0524A,
		"items": [
			{"id": "cinnamonroll", "name": "Cinnamon roll", "price": 2, "desc": "Iced while it's warm", "say": "A cinnamon roll, please.", "line": "Still warm from the oven. Worth the drive."},
			{"id": "croissant", "name": "Croissant", "price": 2, "desc": "A hundred buttery layers", "say": "A croissant, please.", "line": "I'm wearing half of it. No regrets."},
			{"id": "donut", "name": "Maple donut", "price": 2, "desc": "Glazed, with sprinkles", "say": "A maple donut, please.", "line": "Maple all the way round. Clever, that."},
			{"id": "loaf", "name": "Loaf of bread", "price": 4, "desc": "Crusty, for the cabin's soup", "say": "A loaf of bread to take home, please.", "stock": 1},
			{"id": "cookies", "name": "Box of cookies", "price": 9, "desc": "A dozen, for the cabin", "say": "A box of cookies for the cabin, please.", "stock": 2}]},
	"icecream": {"motto": "Yes, we're open in winter", "ask": "Ice cream? In this weather? I like you. Menu's right there.", "served": "One brave order, coming up.", "off": "the freezer",
		"paper": 0xFFF8EA, "ink": 0x3E4A48, "accent": 0xB3324A,
		"items": [
			{"id": "cone", "name": "Soft-serve cone", "price": 2, "desc": "Vanilla, swirled high", "say": "A soft-serve cone, please.", "line": "Ice cream in a snowstorm. No regrets."},
			{"id": "sundae", "name": "Hot fudge sundae", "price": 4, "desc": "Whipped cream and a cherry", "say": "The hot fudge sundae, please.", "line": "Hot fudge, cold hands. Perfect."},
			{"id": "shake", "name": "Maple shake", "price": 3, "desc": "From the trees out front", "say": "A maple milkshake, please.", "line": "Thick enough to stand a spoon in. Tastes like the trees out front."},
			{"id": "pint", "name": "Pint to go", "price": 5, "desc": "For the cabin. It won't melt", "say": "A pint to take home, please.", "stock": 1}]},
	"burger": {"motto": "No moose in anything", "ask": "Welcome to Burger Moose! What can I get you?", "served": "Order up!", "off": "the grill",
		"paper": 0xF6EBD0, "ink": 0x4A2C1A, "accent": 0xC2521A,
		"items": [
			{"id": "burger", "name": "Lil Antler", "price": 3, "desc": "The burger. Still no moose", "say": "One Lil Antler burger, please.", "line": "Two hands, three napkins. No moose were bothered."},
			{"id": "fries", "name": "Fries", "price": 2, "desc": "Hot and salty", "say": "Some fries, please.", "line": "Hot, salty, gone."},
			{"id": "float", "name": "Root beer float", "price": 2, "desc": "A scoop on top", "say": "A root beer float, please.", "line": "Fizz up the nose, ice cream on the chin. Ten out of ten."},
			{"id": "sack", "name": "Sack of burgers", "price": 10, "desc": "To go, for a hungry cabin", "say": "A sack of burgers to go, please.", "stock": 2}]},
	"pizza": {"motto": "Piled as high as the pass", "ask": "Hungry? Menu's on the counter.", "served": "Fresh out of the oven. Mind the cheese.", "off": "the oven",
		"paper": 0xF6EBD0, "ink": 0x33401F, "accent": 0xB3382C,
		"items": [
			{"id": "slice", "name": "Slice of Avalanche", "price": 2, "desc": "Four cheeses, all sliding", "say": "A slice of the Avalanche, please.", "line": "The cheese just kept going. So did I."},
			{"id": "knots", "name": "Garlic knots", "price": 2, "desc": "Buttered, a basket of them", "say": "A basket of garlic knots, please.", "line": "Nobody at the cabin is going to stand near me. Worth it."},
			{"id": "pizzabox", "name": "Avalanche to go", "price": 8, "desc": "A whole pie, for the cabin", "say": "A whole Avalanche to go, please.", "stock": 1},
			{"id": "pizzaboxes", "name": "Three to go", "price": 21, "desc": "Pizza night at the cabin", "say": "Three pies to go, please. It's pizza night.", "stock": 3}]},
	"cinema": {"motto": "Snowed In, all winter long", "ask": "Tickets or snacks? It's all on the card.", "served": "Here you go. Enjoy the picture.", "off": "the projection booth",
		"paper": 0xF6EBD0, "ink": 0x4A1E28, "accent": 0x8A2433,
		"items": [
			{"id": "ticket", "name": "Matinee ticket", "price": 3, "desc": "Snowed In, front row", "say": "One for the matinee, please.", "line": "Front row for Snowed In. The moose steals every scene.", "watch": true},
			{"id": "popcorn", "name": "Tub of popcorn", "price": 4, "desc": "Buttered to the bottom", "say": "A tub of popcorn, please.", "line": "Buttered to the very bottom. That's how you know they care."},
			{"id": "soda", "name": "Soda", "price": 2, "desc": "Fizzy, with a straw", "say": "And a soda, please.", "line": "All fizz and ice. The slurp at the end is the best bit."},
			{"id": "caramels", "name": "Box of caramels", "price": 5, "desc": "To take home to the cabin", "say": "A box of caramels to take home, please.", "stock": 1}]},
	"gas": {"motto": "Open all night", "ask": "Something for the road? It's all on the board there.", "served": "That's the good stuff. Well. It's hot.", "off": "the storeroom",
		"paper": 0xF6EBD0, "ink": 0x263A48, "accent": 0x35688A,
		"items": [
			{"id": "papercoffee", "name": "Road coffee", "price": 1, "desc": "It has been on since noon", "say": "A coffee for the road, please.", "line": "Burnt, bitter and hot. Exactly right on a cold road."},
			{"id": "slush", "name": "Cherry slush", "price": 1, "desc": "Same as the weather, but red", "say": "A cherry slush, please. I know, I know.", "line": "Brain freeze in a snowstorm. Worth it."},
			{"id": "hotdog", "name": "Hot dog", "price": 2, "desc": "Off the roller, mustard on", "say": "One hot dog, please. Mustard's fine.", "line": "I won't ask how long it was on the roller. It was good."},
			{"id": "snackbag", "name": "Road snacks", "price": 4, "desc": "A big bag, for the cabin", "say": "A bag of road snacks, please.", "stock": 1}]},
	"fair": {"motto": "Eat it before the wheel, not on it", "ask": "What'll it be? Everything's hot but the apples.", "served": "There you are. Mind the drips!", "off": "the fryer",
		"paper": 0xF6EBD0, "ink": 0x4A2220, "accent": 0xB3382C,
		"items": [
			{"id": "corndog", "name": "Corn dog", "price": 3, "desc": "Dipped, fried, mustard on", "say": "One corn dog, please.", "line": "Crisp outside, hot all the way in. Fairs were invented for this."},
			{"id": "funnelcake", "name": "Funnel cake", "price": 4, "desc": "Buried in powdered sugar", "say": "A funnel cake, please. All the sugar.", "line": "I look like I walked through a snowdrift. A delicious one."},
			{"id": "cottoncandy", "name": "Cotton candy", "price": 2, "desc": "A pink cloud on a stick", "say": "A cotton candy, please.", "line": "One bite and it's gone, like it was never there. So I had another."},
			{"id": "candyapple", "name": "Candy apple", "price": 2, "desc": "Red, shiny, very loud", "say": "A candy apple, please.", "line": "It took a while to get in. Worth the work."},
			{"id": "pretzel", "name": "Soft pretzel", "price": 2, "desc": "Warm, with big salt", "say": "One of the pretzels, please.", "line": "Warm, chewy and salty. My mittens smell wonderful."},
			{"id": "cider", "name": "Hot cider", "price": 2, "desc": "Apple, cinnamon, steam", "say": "A hot cider, please.", "line": "Apple and cinnamon, right down to the toes."}]},
	"popcart": {"motto": "Listen for the pop", "ask": "Butter or sugar? Two kinds, both the best.", "served": "Straight out of the kettle.", "off": "the kettle",
		"paper": 0xF6EBD0, "ink": 0x4A1E28, "accent": 0x8A2433,
		"items": [
			{"id": "popcorn", "name": "Tub of popcorn", "price": 4, "desc": "Buttered to the bottom", "say": "A tub of popcorn, please.", "line": "Buttered to the very bottom. That's how you know they care."},
			{"id": "kettlecorn", "name": "Kettle corn", "price": 3, "desc": "Sweet, salty, still warm", "say": "The kettle corn, please.", "line": "Sweet, then salty, then all gone."}]},
}


## The one item of any menu with this id.
static func item(id: String) -> Dictionary:
	for k in PLACES:
		for it in PLACES[k].items:
			if it.id == id:
				return it
	return {}
