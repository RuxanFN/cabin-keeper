# Every new minigame sound (Kevin, 2026-12-25: redo them all with Codex's Sound generator, none made by code): what to ask for, and
# where each take sits in its clip. One clip holds all the takes of a sound, with silence between, and cut.py cuts them apart.
# name: (takes, the longest a take may last in seconds, what it is). A loop (loop_*) is one even stretch of sound.
# Where the timing or notes came out wrong, a second clip was asked for in "sections" (the tool's own timeline), one per take; fell_fall is
# one take per clip, and the music box took a second clip for its five low notes. cut.py takes several clips of one sound.
# Run `python sounds.py <dir>` to write <dir>/jobs.json, the list Codex generates from.
# Not here: the taut fishing line and the icing bag. Neither came out right in three to four tries, so the game keeps its old hold_ice for the icing.
import json
import sys
from pathlib import Path

WOOD = {
    'axe_swing': (4, .7, 'A soft airy whoosh: a long stick swung fast through the air. Only moving air, nothing is hit, no impact, no knock'),
    'axe_miss': (4, .9, 'an axe glancing off the edge of a pine log, a dull hollow knock that does not bite'),
    'axe_good': (5, 1.2, 'one solid clean bite of a sharp axe into a dry pine log standing on a chopping block'),
    'axe_perfect': (5, 1.4, 'one perfect deep powerful chop of a sharp axe into a dry pine log on a chopping block, with a warm satisfying low thump'),
    'axe_stuck': (3, .9, 'an axe blade jamming tight in a log, a short dead wooden thunk with a small creak'),
    'axe_free': (3, 1.0, 'an axe blade being wrenched loose from a log, a wood squeak then a small knock'),
    'log_crack': (4, .9, 'a log on a chopping block cracking a little under strain without splitting, short dry wood crack'),
    'log_set': (3, .8, 'a firewood log stood upright on a wooden chopping block, wood on wood'),
    'split_pine': (3, 1.4, 'a dry pine log splitting cleanly in two under an axe'),
    'split_birch': (3, 1.4, 'a birch log splitting in two under an axe, bright crack with a papery bark tear'),
    'split_knot': (3, 1.6, 'a stubborn knotty log finally splitting, a loud deep crack with splintering fibres'),
    'halves_tumble': (3, 1.6, 'two split log halves tumbling off a chopping block, a wooden knock and soft thumps in snow'),
    'chips_snow': (4, 1.2, 'a few small wood chips pattering down onto soft snow, very light'),
    'fell_hit': (8, 1.0, 'an axe striking the trunk of a tall standing pine tree in a snowy forest'),
    'fell_deep': (6, 1.0, 'the deep low woody thump of a big standing tree trunk being struck by an axe, bass body only'),
    'fell_creak': (4, 1.4, 'A slow drawn-out creak and groan of a tall tree trunk bending in the wind, like an old wooden door opening slowly. Only creaking, no knocks'),
    'fell_crack': (3, 1.4, 'the last wood fibres of a pine trunk snapping as the tree gives way'),
    'fell_fall': (2, 3.2, 'a swelling rush of dense pine branches sweeping through the air, very quiet at first and growing louder and faster for six whole seconds, loudest at the very last moment, then cut off, no impact'),
    'fell_crash': (3, 3.0, 'a tall pine tree crashing down into deep snow, heavy muffled boom with breaking branches'),
    'fell_limbs': (4, 1.2, 'an axe chopping a branch off a fallen pine tree, one chop and the branch snapping away'),
    'fell_needles': (4, 2.2, 'pine needles and loose snow raining down softly from a shaken tree'),
    'fish_rod': (2, .8, 'a wooden fishing rod picked up in mittens, small light wooden rattle'),
    'fish_cast': (3, 1.2, 'a fishing rod cast, a quick light whip and the line running out'),
    'fish_plop': (3, 1.0, 'a small fishing float dropping into still cold water, a gentle plop'),
    'fish_nibble': (4, .5, 'a fish nibbling at a fishing float, one or two tiny watery taps'),
    'fish_splash': (3, 1.4, 'a fish pulled up breaking the surface of the water, a short lively splash'),
    'fish_land': (3, .9, 'a wet fish set down on packed snow, a soft wet thump'),
    'fish_flap': (4, 1.0, 'a small fish flapping on snow, a few quick wet slaps'),
    'fish_snap': (2, .8, 'a tight fishing line snapping, a thin quick twang'),
    'loop_reel': (1, 10, 'a fishing reel being wound at a steady speed, fine even mechanical ratchet clicks'),
}
HEARTH = {
    'cut_crunchy': (5, .6, 'a kitchen knife cutting once through a raw carrot on a wooden board, a crunchy snap'),
    'cut_crisp': (5, .6, 'a kitchen knife slicing once through a fresh onion on a wooden board, crisp and juicy'),
    'cut_dense': (5, .6, 'a kitchen knife cutting once through a raw potato on a wooden board, a dense firm thunk'),
    'cut_soft': (5, .6, 'a kitchen knife slicing once through a soft mushroom on a wooden board, gentle and quiet'),
    'cut_herb': (5, .5, 'a kitchen knife making one light quick cut through fresh leafy herbs on a wooden board'),
    'cut_perfect': (3, .9, 'one very clean knife slice with a soft pleasant blade shing, ending on a wooden board'),
    'knife_board': (4, .4, 'the tip of a kitchen knife tapping once on a wooden cutting board'),
    'basket_pick': (3, .6, 'a vegetable lifted out of a small wicker basket, a soft creak and rustle'),
    'board_scrape': (3, 1.1, 'chopped vegetables scraped off a wooden board with a knife'),
    'plop_light': (4, .8, 'a small piece of vegetable dropping into a pot of soup, a little plop'),
    'plop_heavy': (4, .9, 'a big piece of vegetable dropping into a pot of thick soup, a deep heavy plop'),
    'loop_pour': (1, 10, 'water poured steadily from a jug into an iron pot, warm and full with soft glugs'),
    'pour_drips': (3, 1.5, 'the last few drips falling into a pot of water after pouring, slowing down'),
    'spoon_in': (3, .7, 'A wooden spoon sinking into thick soup: one soft single wet glop'),
    'loop_stir': (1, 12, 'thick soup stirred slowly round and round with a wooden spoon in a pot, soft steady swirling, no knocks'),
    'spoon_pot': (4, .6, 'a wooden spoon knocking once against the inside of a cast-iron soup pot'),
    'soup_slop': (3, .9, 'soup slopping over the rim of a pot, a wet splat'),
    'salt': (4, .7, 'a pinch of coarse salt sprinkled, fine light grains'),
    'pepper': (4, .8, 'one short twist of a wooden pepper grinder'),
    'herbs': (4, .8, 'dried herbs crumbled between fingers, a light dry rustle'),
    'broth_fizz': (3, 1.0, 'A soft fizz like a tablet dropped in water: a short burst of tiny fine bubbles hissing, then fading. Only fizzing, no pop, no drop'),
    'loop_butter': (1, 10, 'butter melting and foaming gently in a warm iron skillet, soft steady bubbling'),
    'loop_sizzle': (1, 12, 'Steady gentle rain-like frying: butter sizzling softly in a pan, a smooth even hiss with tiny fine crackles, nothing touched or moved'),
    'batter': (4, 1.5, 'A loud frying hiss: wet batter poured into a hot oiled pan, sizzling strongly at once and then calming to a faint sizzle'),
    'fish_on_pan': (3, 1.5, 'a piece of fish laid in a hot skillet, a sharp sizzle that settles'),
    'pan_scrape': (3, .8, 'a cast-iron skillet sliding a short way on an iron stove top'),
    'flip_air': (4, .6, 'A light breathy swish: a silk scarf waved once through the air. A soft rush of moving air that swells and fades, no slap, no snap'),
    'flip_land': (4, 1.0, 'a pancake landing back flat in a hot skillet, a soft slap and a short sizzle'),
    'flip_flop': (3, .9, 'A heavy lump of wet clay dropped flat on a wooden floor: one dull soft splat. No water, no bubble'),
    'plate_serve': (3, 1.1, 'a pancake slid from a pan onto a stoneware plate, a soft landing and a light plate clink'),
    'fork_on': (3, .6, 'Biting into crusty toast: one short dry bread crunch, crisp crumbs breaking. No metal'),
    'loop_toast': (1, 12, 'bread and cheese toasting quietly beside a small fire, faint steady crackle and a little fat hissing'),
    'toast_catch': (3, 1.2, 'A small flame flaring up: a soft breathy whoosh of fire that swells and flutters away to nothing. Only fire and air, no bang, no thump'),
    'toast_blowout': (3, .9, 'A person blowing out a candle: one short soft breath of air. Only air, no click, no pop, no voice'),
    'toast_done': (2, 1.0, 'a long metal toasting fork tapped gently on a stone hearth'),
}
SWEETS = {
    'dough_push': (4, .8, 'hands pushing down once into soft bread dough on a floured wooden table'),
    'dough_fold': (4, .8, 'soft stretchy bread dough folded over on itself once'),
    'dough_turn': (4, .8, 'A soft dusty slide: a hand sweeping a lump of dough round on a floured table, a smooth short brushing. No pop, no knock'),
    'flour_puff': (3, .8, 'A soft powdery puff: a handful of fine flour thrown lightly through the air and settling, a gentle breathy hush. No tap, no knock'),
    'loop_shape': (1, 10, 'a hand rubbing in steady quick circles on a floured wooden table without ever lifting, a constant soft dusty brushing'),
    'bread_score': (4, .7, 'a sharp blade scoring once across the top of raw bread dough'),
    'crust_crackle': (3, 2.5, 'the crust of a fresh hot loaf crackling quietly as it cools, tiny delicate ticks'),
    'pie_strip': (4, .7, 'a soft strip of pastry laid down on a pie, gentle pat'),
    'pie_crimp': (5, .5, 'a fork pressed once into the pastry edge of a pie'),
    'pie_berry': (4, .6, 'one ripe berry squished, small and juicy'),
    'pie_slip': (3, .6, 'a pastry strip slipping and dropping onto a wooden table, a soft dull pat'),
    'loop_roll': (1, 10, 'a heavy smooth wooden cylinder rolling in one direction without ever stopping across a floured wooden table, a constant low rumbling roll of wood on wood'),
    'cookie_cut': (4, .6, 'a tin cookie cutter pressed through dough onto a wooden board'),
    'cookie_peel': (3, .8, 'cookie dough peeled up off a floured board, soft and sticky'),
    'cookie_place': (4, .6, 'a raw cookie set down on a metal baking tray, soft light pat'),
    'sprinkles': (4, 1.0, 'sugar sprinkles pattering onto cookies on a metal tray'),
    'kettle_lid': (3, .8, 'a copper kettle lid rattling lightly as the kettle is tipped'),
    'loop_cocoa': (1, 10, 'A thin warm stream of milk poured into a mug already half full, smooth and gentle liquid trickling'),
    'mallow_take': (3, .5, 'a marshmallow picked out of a paper bag, a tiny soft rustle'),
    'mallow_plop': (4, .6, 'a marshmallow dropped into a mug of cocoa, a tiny soft plop'),
    'beans_in': (3, 1.4, 'a scoop of coffee beans poured into a wooden hand grinder'),
    'loop_grind': (1, 10, 'coffee beans ground steadily in an old wooden hand-cranked grinder'),
    'bean_crack': (4, .4, 'a single coffee bean cracking in a hand grinder'),
    'coffee_drawer': (2, 1.0, 'the small wooden drawer of a coffee grinder pulled open'),
    'loop_coffee': (1, 10, 'a thin steady stream of hot water poured over coffee grounds in a paper filter'),
    'coffee_bloom': (3, 1.6, 'Fine foam fizzing softly: hot water soaking into fresh coffee grounds, a quiet bubbling hiss that slowly fades. No tap, no knock'),
    'coffee_drip': (4, .5, 'one drop of coffee dripping into a mug that is nearly full'),
    'pick_look': (3, .3, 'a tiny light tap on wood, very short'),
    'pick_take': (3, .6, 'a small wooden kitchen thing picked up off a wooden board'),
    'pad_open': (2, .9, 'a small wooden board and a cloth laid out on a table, soft and welcoming'),
    'pad_close': (2, .8, 'a small wooden board and a cloth put away, soft'),
}
# Outside the minigames (Kevin, 2026-12-25): doors, the shop bell, the sled run, eating, water, wind chimes, the pond and the cinema's popcorn.
LIFE = {
    'door_open': (4, 1.6, 'an old heavy wooden cabin door opening: the iron latch lifts with a click, then a short warm hinge creak'),
    'door_shut': (4, 1.0, 'an old heavy wooden cabin door closing gently: a soft solid wooden thump and the iron latch clicking home'),
    'shop_open': (3, 1.2, 'a small shop\'s wood and glass front door being pushed open: a soft handle click and a light swish. No bell'),
    'shop_shut': (3, 1.0, 'a small shop\'s wood and glass front door easing shut: a soft padded thump with a slight rattle of the glass. No bell'),
    'shed_open': (3, 1.0, 'a light plank door of a little wooden outhouse swinging open: a thin dry squeaky hinge'),
    'shed_shut': (3, .8, 'a light plank door of a little wooden outhouse closing: a light hollow wooden clap and a small bolt sliding'),
    'shop_bell': (4, 1.8, 'the little brass bell on a spring over a shop door, jingling two or three times as a customer comes in, bright, friendly and soft'),
    'sled_push': (3, .9, 'boots pushing off in packed snow and a wooden sled starting to slide, a crunch then a short swish'),
    'loop_sled': (1, 12, 'a long steady soft hiss of dry powder snow sliding continuously down a smooth slope, like fine sand poured evenly and without end, always the same loudness'),
    'sled_air': (3, .8, 'a soft rush of cold wind past the ears as a sled leaves the ground. Only moving air, no impact'),
    'sled_land': (4, .9, 'a loaded wooden sled landing in deep packed snow, a soft heavy crunchy thump with a small wood rattle'),
    'sled_stop': (1, 1.5, 'a wooden sled braking in deep snow, boot heels ploughing in, a long crunchy scrape that slows and stops'),
    'bowl_spoon': (6, .6, 'a wooden spoon knocking and scraping softly once inside a wooden soup bowl, small, round and woody'),
    'eat_soup': (5, .8, 'one small polite sip of hot soup off a wooden spoon, soft and cozy, not wet or gross'),
    'eat_soft': (4, .9, 'a hand tearing a small piece off a soft bread roll, then one very quiet soft muffled chew. Dry, no swallowing, no wet mouth noise'),
    'eat_crunch': (4, 1.0, 'one bite of a crisp cookie and two crunchy chews with a closed mouth'),
    'eat_drink': (4, 1.0, 'one careful sip of hot cocoa from a mug and a small swallow'),
    'eat_straw': (3, 1.0, 'one short sip of a cold drink through a paper straw, with a little ice moving'),
    'bowl_down': (3, .6, 'an empty wooden bowl with a wooden spoon in it set down on a wooden table'),
    'swim_in': (1, 1.8, 'a person falling into a cold lake: one big deep splash, then water closing over and a few bubbles'),
    'swim_stroke': (5, 1.0, 'one slow arm stroke of a person swimming in a calm lake, a soft swish and trickle of water'),
    'swim_out': (1, 1.8, 'a person climbing out of a lake, water pouring off heavy clothes and then dripping'),
    'chime_soft': (6, 3.0, 'bamboo and thin metal wind chimes on a porch stirred by a light breeze, two or three soft mellow notes ringing out'),
    'chime_gust': (3, 4.0, 'metal wind chimes on a porch in a gust of wind, a loose flurry of eight or so mellow notes that settles and rings out'),
    'fish_bait': (3, .8, 'fingers picking a hook out of a small tin tackle box, a tiny light metal rattle'),
    'fish_drip': (4, 1.2, 'three or four water drops falling from a fish on a line onto ice'),
    'loop_popcorn': (1, 14, 'a cinema popcorn machine at work: kernels popping briskly and evenly in a metal kettle, light and lively'),
    'popcorn_scoop': (3, 1.0, 'a metal scoop digging into fresh popcorn and pouring it into a paper tub, light dry rustle'),
}

# The arcade's cabinets and claw (Kevin, 2026-12-25: "for the sounds, ask codex"): old arcade machine sounds, played by arcade.gd.
ARCADE = {
    'arc_print': (1, 1.6, 'an arcade machine printing out a strip of paper tickets, a quick soft mechanical chatter'),
    'arc_drop': (2, .8, 'the button of a claw machine pressed, a plastic click and a small electric relay clunk'),
    'loop_claw': (1, 12, 'a small electric gear motor already running at a steady speed, an even soft low whirr. It never starts, stops or clicks'),
}

# The rest of the game (Kevin, 2026-12-25): yard, guests, driving, town and menus.
# crash_* take the place of the baked ones of the same name (tools/bake_crash_sfx.py).
WORLD = {
    'loop_bonfire': (1, 14, 'an outdoor bonfire burning steadily, a soft low roar with fine even crackling'),
    'fire_light': (2, 2.2, 'a stacked campfire catching light: a soft breathy whoosh of flame, then a few dry crackles'),
    'fire_pop': (5, .7, 'one dry log popping in a campfire, a small sharp crackle and a sprinkle of embers'),
    'fire_snow': (3, 1.4, 'a small lump of snow falling into a campfire, a short soft hiss of steam that fades'),
    'fox_yip': (3, .9, 'a wild fox giving one short soft yip outdoors, natural animal recording'),
    'bear_huff': (3, 1.4, 'a big friendly polar bear huffing and sniffing once through its nose, deep and soft, natural animal recording'),
    'yeti_hum': (3, 1.6, 'a huge gentle furry creature giving one low soft shy rumble in its throat, kind and warm, no words'),
    'deer_snort': (3, .9, 'a deer giving one soft breathy snort through its nose, natural animal recording'),
    'critter_nibble': (4, 1.2, 'a small wild animal nibbling dry seeds and carrot, light quick crunching'),
    'kitten_mew': (6, .6, 'a very young kitten giving one tiny high mew, natural animal recording'),
    'kitten_purr': (2, 3.0, 'a tiny kitten purring, very soft, light and quick, natural animal recording'),
    'cat_chirp': (4, .6, 'a cat chirping at a bird through a window, one short soft chattering trill, natural animal recording'),
    'cat_yawn': (3, 1.2, 'a cat yawning, one tiny squeaky breath, natural animal recording'),
    'bird_dee': (5, 1.4, 'a black-capped chickadee calling chick-a-dee-dee-dee once, natural bird recording'),
    'bird_flutter': (4, .7, 'a small songbird taking off, a quick light flutter of wings'),
    'bird_peck': (4, .5, 'a small bird pecking twice at seeds in a wooden feeder, tiny dry ticks'),
    'pigeon_coo': (4, 1.8, 'one street pigeon cooing softly once, natural bird recording'),
    'pigeon_burst': (3, 1.8, 'a small flock of pigeons bursting into flight from the pavement, a clatter of wings that fades'),
    'moose_grunt': (3, 1.2, 'a moose giving one low nasal grunt, natural animal recording'),
    'deer_bells': (3, 1.6, 'a few small sleigh bells on a reindeer harness jingling softly as it walks'),
    'hoof': (6, .4, 'one hoof of a large deer stepping on packed snow and gravel, a dull soft clop'),
    'toy_toss': (3, .8, 'a small knitted toy mouse tossed onto a wooden floor, a soft light woolly pat'),
    'toy_squeak': (4, .5, 'a tiny squeaky pet toy pressed once, a short soft high squeak'),
    'toy_scamper': (3, 1.2, 'a small cat scampering a few quick steps on a wooden floor, very light soft paw pats'),
    'cat_bell': (4, .7, 'one tiny bell on a cat collar giving a single light soft jingle'),
    'cat_knead': (3, 1.6, 'cat paws kneading a woollen blanket, slow soft fabric presses with a faint pluck of claws'),
    'sauna_steam': (3, 3.0, 'a ladle of water thrown on hot sauna stones: a strong hiss of steam that slowly fades'),
    'sauna_creak': (3, 1.2, 'the dry wooden boards of a hot sauna ticking and creaking once, small and close'),
    'drip_snow': (5, .5, 'a single drop of meltwater falling on wet snow, one tiny soft tick'),
    'bough_whump': (4, 1.3, 'a load of snow sliding off a pine branch and landing in deep snow, a soft muffled whump'),
    'loop_soup': (1, 12, 'a pot of thick soup simmering gently, slow soft round bubbles, even and quiet'),
    'loop_sleet': (1, 12, 'freezing rain ticking steadily on window glass, heard from inside a wooden cabin, fine and even'),
    'lamp_out': (2, 1.4, 'old electric lamps flickering and going out: a faint electric buzz that stutters and dies with a soft click'),
    'lamp_on': (2, 1.2, 'old electric lamps coming back on: a soft click and a faint warm hum that fades'),
    'knock_shy': (3, 1.2, 'two very soft shy knuckle knocks on a heavy wooden door'),
    'knock_loud': (3, 1.4, 'three strong confident knuckle knocks on a heavy wooden door'),
    'knock_tune': (3, 1.8, 'a cheerful playful rhythm of five knuckle knocks on a heavy wooden door'),
    'yawn_f': (3, 1.8, 'a woman giving one soft sleepy yawn, no words'),
    'yawn_m': (3, 1.8, 'a man giving one soft sleepy yawn, no words'),
    'laugh_f': (3, 1.2, 'a woman giving one short warm quiet chuckle, no words'),
    'laugh_m': (3, 1.2, 'a man giving one short warm quiet chuckle, no words'),
    'sneeze_f': (2, 1.0, 'a woman giving one small polite sneeze, no words'),
    'sneeze_m': (2, 1.0, 'a man giving one small muffled sneeze, no words'),
    'shiver_f': (3, 1.2, 'a woman shivering from cold, one short shaky breath out, no words'),
    'shiver_m': (3, 1.2, 'a man shivering from cold, one short shaky breath out, no words'),
    'mmm_f': (3, .9, 'a woman humming one short content mmm after tasting good food, no words'),
    'mmm_m': (3, .9, 'a man humming one short content mmm after tasting good food, no words'),
    'snore_f': (3, 2.4, 'a woman asleep, one light quiet snore, breathing in and out'),
    'snore_m': (3, 2.6, 'a man asleep, one low gentle snore, breathing in and out'),
    'guest_coat': (3, 1.2, 'a heavy winter coat shaken off and hung on a peg, soft thick cloth'),
    'guest_boots': (3, 1.4, 'boots stamped twice on a doormat to knock the snow off'),
    'loop_heater': (1, 12, 'the heater fan of an old station wagon blowing warm air, heard from the driver seat, a soft even airy hum'),
    'trinket': (5, .8, 'little charms hanging from a car mirror jingling once on a bump, tiny wood and brass ticks'),
    'engine_tick': (5, .4, 'one small metallic tick of a hot car engine cooling down'),
    'crash_light': (3, 1.0, 'an old car bumping softly into a snowbank and a wooden post at walking pace: a dull thump of sheet metal'),
    'crash_medium': (3, 1.6, 'an old station wagon hitting a tree at moderate speed: a solid crunch of bending sheet metal and a rattle of trim'),
    'crash_hard': (3, 2.4, 'an old station wagon crashing hard into a tree: a heavy deep impact, crumpling metal, then a few parts settling'),
    'crash_glass': (3, 1.6, 'a car headlamp and window glass shattering, bright shards tinkling down onto a frozen road'),
    'loop_street': (1, 16, 'the soft distant murmur of a few people chatting on a small town street in winter, no clear words, even and quiet'),
    'sign_creak': (4, 1.4, 'a wooden shop sign on iron hooks swinging once in the wind, a small slow rusty creak'),
    'signal_click': (3, .4, 'the relay inside a traffic light switching once, a small dull electric click'),
    'loop_fryer': (1, 14, 'a deep fryer in a burger restaurant cooking french fries, a lively steady bubbling sizzle of hot oil'),
    'fry_basket': (3, 1.8, 'a wire basket of fries lifted out of a deep fryer and shaken twice, metal rattle and dripping oil'),
    'fry_drop': (3, 1.8, 'a wire basket of frozen fries lowered into hot oil, a sudden strong rush of bubbling'),
    'loop_grill': (1, 14, 'burger patties sizzling on a flat diner grill, an even warm sizzle'),
    'order_bell': (3, 1.4, 'a small counter bell in a diner tapped once, a clear soft ding'),
    'loop_bakery': (1, 12, 'the low warm hum of a bakery oven and its fan, even and quiet'),
    'book_page': (4, .9, 'one page of an old book turned slowly in a quiet library'),
    'ui_hover': (3, .25, 'the lightest possible fingertip tap on thin wood, tiny and soft'),
    'ui_press': (4, .3, 'a small wooden button pressed, one short soft woody click'),
    'ui_back': (3, .5, 'a sheet of thick paper slid back onto a small stack, short and soft'),
    'ui_no': (3, .5, 'two quick dull muted taps on a thick wooden board'),
    'shutter': (3, .9, 'an old film camera taking one photo: a crisp mechanical shutter click and a short film wind'),
    'pick_glass': (3, .5, 'a small glass jar picked up off a wooden table, a tiny clink'),
    'pick_metal': (3, .5, 'a small iron tool picked up off a wooden table, a short light metal clink'),
    'pick_cloth': (3, .6, 'a folded woollen blanket picked up, a soft short rustle'),
    'pick_paper': (3, .5, 'a paper letter picked up off a table, one short light rustle'),
}

SWEEP = {   # the broom, waking the inn
    'broom_push': (6, .9, 'one long firm stroke of a big straw broom pushed forward over dry wooden floorboards, many soft bristles whisking, fine dust sliding along, swelling and then ending in a light flick'),
    'broom_leaves': (5, .9, 'a few dry autumn leaves pushed along a wooden floor by a broom, light papery scraping and tumbling'),
    'broom_grit': (4, .8, 'a small handful of crumbs and grit skittering over wooden floorboards and coming to rest, tiny light dry ticks'),
    'broom_tap': (3, .7, 'the bristles of a straw broom knocked twice on a wooden floor to shake the dust out, two soft dull thumps'),
    'sweep_clear': (3, 1.8, 'one single soft warm note on a wooden kalimba, gently plucked, ringing out'),
    'dust_out': (2, 4.0, 'a winter gust rushing across a wooden room and out through an open door, carrying dry leaves with it, airy swell with papery leaves tumbling, then fading away outside'),
    'cat_sneeze': (3, .7, 'a tiny kitten sneezing once, small and cute'),
}

SKI = {   # the old ski hill's chairlift (ski_hill.gd, ski_lift.gd)
    'ski_clunk': (5, .7, 'a steel cable clamp rolling over the iron wheels of an old ski lift tower, one short double clunk, heavy and dull'),
    'ski_lever': (3, .9, 'a big old iron lever on a machine pulled over and dropping into its notch, one solid heavy clack'),
    'ski_cough': (3, 2.6, 'an old small tractor diesel engine trying to start: it turns over three or four times, coughs and dies'),
    'ski_clip': (3, .7, 'an old steel cable ski binding snapped shut over a leather boot, one firm metal clack'),
    'ski_land': (5, .8, 'two wooden skis landing flat together on packed snow after a jump, one soft heavy slap with a puff of snow'),
    'ski_gate': (1, 1.6, 'one bright clear warm note on a small brass handbell, short and cheerful'),
    'loop_carve': (1, 12, 'a steady soft hiss of dry snow spraying off a wooden ski edge held against packed snow, perfectly constant like a shower of fine sand, no swishes and no waves'),
    'loop_lift': (1, 14, 'an old small tractor diesel engine idling at an even slow chug, warm and low, with a big iron wheel turning quietly beside it'),
}

HOUSE = {   # Kevin, 2026-12-28: the last sounds made by code, all recorded again. Where a clip of several takes failed, one sound per clip worked
    'creak': (3, 1.0, 'an old heavy timber door creaking slowly on its hinge, low and woody'),
    'creak_small': (5, .6, 'one small short creak of an old wooden plank taking weight'),
    'beam': (3, 1.6, 'a log cabin roof beam settling in the cold at night, one slow low creak ending in a soft dull pop'),
    'thud': (5, .6, 'a full sack of flour set down on a wooden floor, one soft heavy muffled thud'),
    'wood': (5, .5, 'a small piece of firewood set down on a wooden plank, one light dry knock'),
    'thock': (4, .4, 'a small wooden gate latch clicking shut, one short soft hollow clack'),
    'pickup': (6, .4, 'a small thing picked up off a table by a hand in a wool mitten, a quick soft brush of wool and a tiny tap'),
    'page_up': (4, .6, 'one page of a thick paper notebook turned, a soft quick papery swish'),
    'page_down': (4, .6, 'one page of a thick paper notebook laid back down flat, a soft papery flop'),
    'flip': (4, .5, 'a stiff paper card flipped over, one light quick flick'),
    'scribble': (4, .9, 'a pencil writing one short word on paper, a few soft quick strokes'),
    'purr': (3, 3.0, 'a happy cat purring up close, a warm soft steady rumble in and out'),
    'mrrp': (4, .7, 'a friendly cat greeting with one short soft trill, mrrp'),
    'meow': (5, 1.0, 'a small gentle cat meowing once, sweet and soft'),
    'meow_long': (3, 1.7, 'a small cat asking for food with one long drawn-out plaintive meow, sweet, not harsh'),
    'whistle': (2, 2.6, 'a stovetop kettle starting to whistle, a gentle breathy steam whistle that swells and settles, never shrill'),
    'serve': (4, .9, 'a full stoneware bowl of soup set down gently on a wooden table, a soft knock with a small spoon clink'),
    'ladle': (4, .9, 'a wooden ladle dipping into thick soup and pouring it into a bowl, short, warm and wet'),
    'tummy': (2, 1.6, 'a hungry stomach growling once, a funny soft low gurgle that bends and trails off'),
}
OUTDOORS = {
    'owl_near': (3, 2.8, 'an owl hooting softly in a tree near a cabin at night, a few low round hoots'),
    'owl_far': (3, 2.6, 'an owl hooting far away in a snowy forest at night, heard faintly through a cabin wall, soft and muffled'),
    'owl_hoot': (3, 3.0, 'an owl hooting far across a snowy valley at night, a few low hoots with a faint natural echo'),
    'wolf': (3, 5.5, 'one lone wolf howling very far away across snowy mountains at night, long, beautiful and lonely, with a faint natural echo'),
    'gust_in': (2, 4.5, 'a gust of winter wind pressing on a log cabin, heard from inside, low and muffled, slowly swelling and fading'),
    'gust_out': (2, 6.5, 'a gust of winter wind passing through pine trees, soft and airy, slowly swelling and fading'),
    'lap': (2, .9, 'one small wave of lake water lapping against wood, gentle and quiet'),
    'whoosh': (4, .6, 'a snowball thrown past, one short soft airy whoosh'),
    'chop': (4, .9, 'an axe splitting a dry round of firewood outdoors, one clean chop and the halves falling'),
    'nail': (3, .3, 'a miner striking hard rock once with a small steel pickaxe, a clear stony chink with a few crumbs falling'),
    'wrench': (4, .5, 'a steel wrench turning a wheel nut, one short ratchety metal clink'),
    'static': (2, .6, 'an old car radio between stations, a short soft burst of static'),
    'honk': (4, .4, 'a small vintage 1950s car horn tooted once, short, round and friendly'),
    'fair_burner': (2, 3.2, 'a hot air balloon burner fired once, a deep roaring rush of flame that starts at once and dies away'),
    'bell_strike': (3, 7.0, 'one single strike of a big old bronze church bell, warm, low and round, ringing out for a long time'),
}
REWARDS = {   # they reward the player: rich, warm and satisfying
    'coins': (4, .6, 'three or four old brass coins put down on a wooden counter, a short light clink'),
    'coins_in': (5, .9, 'a small handful of gold coins pouring quickly into a leather purse, bright, rich and juicy, with one warm happy bell note on top at the end. Very satisfying'),
    'coins_big': (2, 1.7, 'a big generous shower of gold coins cascading into a wooden chest, rich and heavy, rising in excitement and ending in a warm sparkling two-note bell chime. Extremely satisfying'),
    'ledger_pay': (3, 1.9, 'an old brass cash register: a chunky key press, the drawer springing open with a warm bell ring, and a rich cascade of gold coins. Extremely satisfying'),
    'extra_tip': (3, 1.0, 'two big gold coins flipped onto a wooden counter, spinning and ringing, with a bright warm chime. Very satisfying'),
    'gift': (3, 1.5, 'a happy little reward: three quick rising notes on a warm music box with a soft sparkle of tiny bells, C major'),
    'ding': (1, .8, 'one clear friendly ring of a small brass fairground bell'),
    'jackpot': (2, 2.6, 'a fairground grand prize: a brass bell rung fast and a joyful rising run of warm glockenspiel notes, C major, ending in a bright sparkle'),
}
LOOPS = {
    'loop_jet': (1, 10, 'a fairground water pistol spraying a steady jet of water onto a wooden board, soft and even'),
}

# squeak and mitten_wipe since 2027-01-01: three strokes of one Astra take, "Window cleaning in winter. Three generous wipes of a slush-covered pane with a chamois. Close detailed crackly ice grains pushed through water followed by a thick smooth glass squeak. Realistic LOUD full-bodied close-miked Foley, inches from contact. One person, natural rhythm, short quiet pause between strokes. Isolated, no room noise, music or voice."
# (the best of five kinds by ear: 8 of 10), cut by hand. The prompts below are the older ones.
SNOW_GLASS = {   # Kevin, 2026-12-28: the shovel and the wiping of windows, again
    'shovel_dig': (8, .6, 'a shovel pushed once into deep fresh snow: a soft rounded crunch, dense and muffled like a boot sinking into snow. Only the push into the snow, no throw, no scrape, no metal'),
    'shovel_toss': (5, .7, 'a shovelful of loose snow thrown off a shovel through the air, a short soft powdery whoosh. No impact, no metal'),
    'shovel_scrape': (5, .6, 'the edge of a snow shovel scraped once over wooden porch boards under a thin layer of snow, a short dry rasp, not shrill'),
    'snow_thump': (6, .6, 'a clump of loose snow dropping onto a snowbank, one soft powdery flump with a little snow scattering, each of a different size'),
    'squeak': (6, .6, 'one quick stroke of a damp cotton cloth rubbed across a cold frosted window pane, a soft wet swish on smooth glass with a few fine crumbs of frost brushing away. Close and satisfying. No high squeal, no tap, no scratching'),   # the cabin's windows. Kevin, 2027-01-01: new ones, for this and mitten_wipe the best three each of about 50 strokes, picked one by one by ear (Codex) and cut by hand, not by cut.py
    'mitten_wipe': (4, .8, 'one stroke of a thick wool mitten wiping wet mist off the inside of a cold car window, a soft padded rub with a little water smearing on the glass, easing off by itself. No high squeal, no tap, no pop at the end'),   # the car's
    'snow_brush': (5, .6, 'one stroke of a soft-bristled brush sweeping powdery snow off a car, bristles swishing through light snow'),
}

# Takes Codex heard a fault in, by their place in the clip: left out by cut.py.
FIRST_NIGHT = {   # the tutorial: Biscuit's list, waking the inn, the grocery's basket and till
    'helper_meow': (4, .7, 'a small friendly young cat giving one short soft curious mew, sweet and quiet'),
    'paw_stamp': (4, .6, 'a rubber stamp pressed firmly once onto a sheet of paper on a wooden desk, a soft padded thump'),
    'matchbox': (3, .8, 'a small cardboard matchbox slid open, a light papery slide with a few matches rattling'),
    'match_strike': (3, 1.4, 'one wooden match struck on a matchbox, a quick scratch and a small soft flare of flame'),
    'fire_catch': (2, 2.4, 'kindling in a stone fireplace catching light, a gentle breathy whoosh then a few cozy crackles'),
    'broom': (5, .9, 'one stroke of a straw broom sweeping dust across a wooden floor, a dry soft brushing swish'),
    'basket_drop': (4, .6, 'a small paper-wrapped grocery set down inside a wicker basket, a soft thud and a little creak'),
    'basket_down': (3, .8, 'a full wicker basket set down on a wooden shop counter, a creak and a soft knock'),
    'bag_open': (2, 1.0, 'a brown paper grocery bag shaken open once, crisp paper rustle'),
    'bag_in': (4, .7, 'a small packet put into a brown paper grocery bag, a short soft paper crinkle'),
    'shelf_put': (4, .6, 'a jar set down gently on a wooden pantry shelf, a small soft wooden tap'),
    'paper': (3, .8, 'one sheet of thick letter paper unfolded by hand, a soft rustle'),
    'till': (2, 1.4, 'the cash drawer of an old brass shop till sliding open, a spring clunk with coins shifting'),
    'till_key': (3, .5, 'one key pressed on an old mechanical brass cash register, a chunky short clack'),
    'till_ding': (2, 1.4, 'one clear warm ring of the small bell inside an old brass cash register'),
    'sparkle': (3, 1.4, 'a tiny gentle glassy shimmer, a few very soft small bells brushed once'),
}
DROP = {'crystal_chime': [1], 'roof_slide': [0, 1], 'above_bed': [0, 1, 3], 'above_cough': [0], 'puppy': [1, 4], 'cup_saucer': [0], 'cave_drip': [3], 'shovel_far': [0, 1, 2, 4, 5],
        'knock_shy': [2], 'knock_loud': [0], 'knock_tune': [0],   # their raps must land with the arm (guest.gd KNOCKS)
        'axe_miss': [0], 'axe_perfect': [2], 'fell_deep': [0], 'cut_crisp': [1], 'batter': [2, 4], 'coffee_bloom': [0], 'pan_scrape': [2], 'pie_berry': [3, 4], 'beans_in': [3], 'pick_take': [4],
        'sled_push': [2], 'sled_stop': [1], 'bowl_spoon': [1, 3], 'eat_soup': [0, 1], 'swim_stroke': [0, 1], 'swim_out': [0, 1],
        'arc_print': [1], 'shovel_toss': [2],
        'wood': [3], 'thock': [2], 'flip': [3], 'purr': [0], 'page_down': [0, 3], 'extra_tip': [2], 'ledger_pay': [2], 'meow_long': [1], 'creak_small': [2],
        'rocket_up': [2], 'jar_smash': [1], 'gold_knock': [0]}   # two knocks a whole second apart: her arm knocks quicker (guest.gd KNOCKS)
SKIP = {'fuse_fizz': .7, 'fw_crackle': .15}   # s off the front of each take: the fuse catching (the match is heard already) and the burst before the crackle (fw_boom is that)
CELLAR = {   # the hidden trapdoor and what is under it (Kevin, 2026-12-31; scripts/cellar.gd)
    'book_tip': (2, 1.4, 'a thick old leather book pulled by its spine and tipped out of a tightly packed wooden shelf, leather sliding, ending in one clear small metal click of a hidden latch'),
    'secret_gears': (2, 3.0, 'old iron clockwork hidden inside a wooden bookcase coming to life: gears ratcheting, a chain running over a wheel, a heavy counterweight sinking, muffled by wood, ending in a firm clunk'),
    'hatch_drop': (2, 1.2, 'a hidden section of heavy wooden floorboards unlatching and dropping one finger width, a deep satisfying wooden thunk with a puff of dust and grit'),
    'hatch_open': (2, 2.6, 'a heavy old wooden trapdoor swinging slowly up on iron hinges, one long low creak, ending in a soft solid bump of wood against wood'),
    'hatch_shut': (2, 2.2, 'a heavy wooden trapdoor lowered shut overhead, a low creak and then a deep closing thud heard from the cellar beneath it, with a latch clicking home'),
    'cask_fill': (2, 2.8, 'apple juice poured from a jug into an oak barrel through its bung hole, a hollow glugging that rises in pitch as it fills, ending with a wooden bung knocked in'),
    'cask_tap': (1, 3.4, 'cider running in one steady thin stream from a wooden barrel tap into an empty clay jug for three whole seconds, a liquid trickling and gurgling whose pitch rises as the jug fills, then a last few drips'),
}
TUNNEL = {   # the pump cart under the woods (Kevin, 2026-12-31; scripts/cellar_tunnel.gd)
    'loop_cart': (1, 12, 'a small heavy iron rail cart rolling steadily along old rails in a narrow stone tunnel, a low even rumble of iron wheels with soft regular clicks of the rail joints, always the same speed and loudness'),
    'cart_pump': (4, .9, 'one single stroke of the pump handle of an old hand-pumped railway cart: a short dry wooden creak and then one solid iron clunk as the crank goes over'),
    'cart_stop': (2, 1.9, 'a small iron rail cart braking to a stop, a low soft squeal of iron on iron that sinks in pitch and ends in one gentle bump against a wooden buffer'),
    'ice_burst': (2, 2.8, 'a curtain of long thick icicles smashed through all at once, one big bright crash of breaking ice and then many pieces tinkling and skittering down onto stone'),
    'trunk_open': (2, 1.8, 'an old wooden travelling trunk opened: two iron latches snapping up one after the other, then the heavy lid creaking slowly back'),
}
CAR = {   # the wagon will not start, and is put right under the hood (Kevin, 2026-12-31; scripts/car_trip.gd)
    'stall_crank': (2, 1.6, 'an old 1950s station wagon with a weak battery, heard from the driver\'s seat: the starter motor turns the engine over, rur-rur-rur-rur, and only at the very end does it catch. (Astra could not do one that never starts: the takes are the turning over, cut off before it catches)'),
    'hood_work': (5, .9, 'a hand working on an old car engine under the open hood: a socket ratchet clicking a few times on a bolt, with a small metal clank of the wrench on the engine'),
    'stall_start': (2, 2.6, 'an old 1950s station wagon starting at last: the starter motor turns over twice, then the engine catches, revs up once, warm and healthy, and settles to an idle'),
}

# Not here: an electric hum for the lamps and the telephone wires (mostly hiss: Kevin heard static, taken out), library pages (book_page), and the casks (cask_creak is creak_small's takes 1 and 2, copied): their own did not
# pass by ear in five to fifteen tries. Nor did a hush for falling snow; children playing came out wrong once and the tool then refused them, so there are none.
RANK = {   # the cabin gets a new name (Kevin, 2027-01-01; ui/rank_screen.gd). They reward the player: loud, rich and deeply satisfying
    'rank_fill': (1, 1.0, 'one warm wooden marimba note with a soft coin-like sparkle on top, as a bar fills up by one step, satisfying'),
    'rank_up': (1, 4.5, 'a triumphant cozy fanfare for reaching a big milestone: a deep warm drum hit, then a joyful rising run of glockenspiel, sleigh bells and warm French horns in C major, ending on one big glowing chord that rings out'),
    'rank_land': (4, 1.3, 'something wonderful set down in place by magic: a deep soft satisfying thump in snow with a bright rising sparkle of small bells right after it'),
    'rank_prize': (1, 1.2, 'a prize card flipped over onto a wooden table, a crisp weighty tap with a short happy two-note bell in C major'),
}
ZIP = {   # the zipline from the lookout tower home (Kevin, 2027-01-01; scripts/zipline.gd)
    'loop_zip': (1, 12, 'a two-wheeled steel trolley running fast along a long steel cable high in the open air, heard from right under it: an even singing metal whirr with a light steady hum of the cable, always the same speed and loudness'),
    'zip_clamp': (3, 1.1, 'a heavy steel cable clamp being tightened with a wrench: two quick ratchet clicks and then one firm solid metal clunk as it bites'),
    'loop_winch': (1, 10, 'an old iron hand winch cranked round at an even slow pace, heavy pawl clicking over its teeth, a steel cable creaking as it winds on to the drum'),
    'zip_taut': (1, 3.2, 'a very long steel cable pulled tight all at once: one deep powerful twang that sings away along the wire into the distance, with soft snow shaken off it pattering down. Satisfying and big'),
    'zip_stop': (2, 1.8, 'a steel cable trolley braking to a stop against a rope buffer: a short soft metal squeal falling in pitch and then one gentle wooden bump'),
}
KENNEL = {   # the husky kennel and the dog sled (Kevin, 2027-01-01; scripts/kennel.gd, dog_sled.gd)
    'husky_bark': (4, .8, 'a friendly grown Siberian husky giving one or two short happy barks outdoors in the snow, natural animal recording, warm and never harsh'),
    'husky_howl': (2, 4.0, 'one friendly Siberian husky howling a long wavering woo-woo, happy and musical, outdoors, natural animal recording'),
    'husky_eager': (3, 2.0, 'two excited sled dogs before a run, yipping and whining with joy, harness jingling, outdoors, natural recording'),
    'loop_paws': (1, 12, 'a team of four sled dogs running steadily over packed snow, quick soft paw beats and light panting, with a wooden sled hissing behind them, always the same pace and loudness'),
}
AMBIENT = {   # life around the keeper (Kevin, 2026-12-31; scripts/ambient_life.gd). Each says for itself how near it is
    'clock_tick': (6, .35, 'one single soft tick of an old wooden pendulum wall clock, a small warm wooden tock, close'),
    'roof_slide': (1, 3.2, 'a sheet of snow slowly sliding off a wooden cabin roof, a long soft hush that grows, then one deep muffled thump as it lands in deep snow, heard from inside the cabin'),
    'above_steps': (3, 5.0, 'slow footsteps in socks crossing the wooden floor of the room overhead, heard muffled through the ceiling: five or six soft dull thuds, evenly paced, complete'),
    'above_bed': (1, 1.8, 'someone turning over in an old wooden bed in the room above, a soft low creak of the bed frame heard muffled through the ceiling'),
    'above_cough': (2, 1.2, 'a person coughing twice gently in another room, very muffled through a wooden wall'),
    'stove_tick': (4, 2.5, 'a few small metal tinks, like a hot steel pan and an iron stove plate contracting as they cool: tink, tink-tink, tink, unevenly spaced, loud and clear, close microphone, silent room'),
    'mouse_wall': (2, 3.0, 'a mouse scratching inside a hollow wooden wall: quick light claws on dry wood, in short bursts, silent background'),
    'ice_sing': (4, 4.5, 'the ice of a big frozen lake singing on a very cold night: one long eerie falling note, like a distant whale, echoing across the lake and dying away'),
    'raven': (4, 1.4, 'one raven far off over a snowy forest giving two low croaks, natural bird recording, outdoors at a distance'),
    'woodpecker': (3, 2.0, 'a woodpecker hammering its beak on a hollow dry tree trunk, one fast drum roll of about fifteen knocks, loud and clear, echoing in a winter forest'),
    'geese': (2, 10.0, 'a flock of about ten wild geese flying over, all honking over one another without a break, coming nearer, passing overhead and fading into the distance'),
    'loop_river': (1, 16, 'a small mountain river running under a skin of ice in winter, hollow soft gurgling and trickling, steady, close'),
    'plow_far': (1, 12.0, 'a snowplow truck far down a valley: low diesel engine and the long dull scrape of its blade, swelling slowly and fading away completely before the end. Muffled by distance, no beeper needed'),
    'library_cough': (2, 3.0, 'an old man coughing once politely into his hand on the far side of a hushed library. A real human cough'),
    'loop_fridge': (1, 16, 'a grocery store cooler humming: low soft steady motor drone, warm, perfectly even'),
    'puppy': (5, 1.0, 'a small puppy in a pet shop giving one short soft playful yip, sweet, never shrill, natural animal recording'),
    'puppy_whine': (1, 3.0, 'a sleepy little puppy giving one soft whimper and a tiny sniff'),
    'cutlery': (4, 3.0, 'a diner guest eating at the next table: knife and fork touching a china plate two or three times, light, soft, natural, no ringing'),
    'cup_saucer': (3, .9, 'a coffee cup set down on its saucer at the next table of a small diner, one small china clink'),
    'shovel_far': (1, 3.0, 'someone shovelling a snowy sidewalk around the corner of a quiet street: one long scrape, a pause and a soft toss, distant, outdoors'),
    'cave_drip': (6, 2.0, 'a single drop of water falling into a still pool in a huge cavern, one clear plink with a long soft echo'),
    'loop_cave': (1, 16, 'the air of a huge deep cavern: a very low soft steady breath, hollow and calm, no wind whistle, no drips'),
    'crystal_chime': (1, 8.0, 'a giant crystal ringing very faintly by itself, one soft pure glassy tone that swells gently and fades away, deep in a cave'),   # the aurora's too, low and slow. Its ring runs on through the clip: one take, played at several notes
    'cellar_drip': (4, 3.0, 'one drop of water falling into a small puddle on a stone cellar floor: a small soft wet plip with a short stone echo'),
}

DAWN = {   # the night goes by and you wake (Kevin, 2027-01-02; scripts/night_flow.gd). Gentle: it plays under the ledger for as long as it is open
    'loop_dawn': (1, 30, 'calm mountain air over snow at sunrise, a very soft low warm breath of air moving through distant pine woods, smooth and even like a slow sigh, dark and mellow, nothing rattles, nothing clicks, no birds'),
    'loop_night': (1, 30, 'a still winter night in the mountains outside a log cabin: deep soft hushed air over snow, very low and smooth, far pines barely moving, no whistling wind, no hiss, no animals, no insects'),
    'dawn_birds': (3, 5.0, 'a chickadee some way off in quiet snowy pine woods at sunrise, singing its slow sweet two-note whistle, fee-bee, the second note lower, clear and round, with the soft echo of the woods, then silence'),
    'wake_up': (2, 3.0, 'a thick soft quilt being slowly pushed back on a wooden bed: warm heavy cotton rustling and folding over, close and clear, unhurried, then one tiny creak of the bed. No breathing, no voice'),
}

PAYOFFS = {   # the tip jar, the golden guest and the fireworks (Kevin, 2027-01-02). Money and prizes loud and punchy
    'tip_clink': (5, .9, 'one brass coin tossed into a big glass jar that already holds some coins: a bright glass clink and a tiny rattle as it settles'),
    'jar_rattle': (3, 1.2, 'a big glass jar brim full of brass coins given a little shake, rich heavy jingling against thick glass'),
    'jar_smash': (3, 2.6, 'a big thick glass jar full to the brim with hundreds of heavy brass coins is smashed: one hard punchy bright glass burst, and in the same moment a loud dense rush of coins pouring out over a wooden counter for two full seconds, jingling, as loud as the glass, a few last coins spinning to rest'),
    'jar_set': (2, .9, 'an empty heavy glass jar set down on a wooden counter, a solid hollow glassy thunk'),
    'coins_sweep': (3, 1.4, 'a big heap of brass coins swept together over a wooden counter by a hand, rich heavy rattling slide'),
    'gold_knock': (2, 3.0, 'two slow deep stately knocks half a second apart on a heavy wooden cabin door, each followed by a soft warm shimmer of tiny golden bells'),
    'gold_enter': (1, 4.0, 'a warm magical swell of small golden bells and soft harp, rising gently and glittering away'),
    'gold_pay': (3, 1.8, 'a heavy bag bursting with hundreds of gold coins caught in the hand, just once: a loud dense bright jingling crunch of many coins that rings out and settles'),
    'rocket_plant': (3, .9, 'a thin wooden stick pushed firmly down into packed snow, a short crunchy squeak'),
    'fuse_fizz': (2, 4.2, 'a firework fuse catching and then burning for four seconds, a lively close fizzing hiss with tiny crackles, never stopping till the end'),
    'rocket_up': (4, 2.2, 'a small firework rocket launching: a fierce rushing hiss of burning powder that starts at full strength and lasts for two whole seconds, with a thin rising whistle in it, growing steadily fainter as it climbs far away into the sky. It only flies away: no pop, no bang, no impact, no explosion'),
    'fw_boom': (5, 4.0, 'a big firework shell bursting high over a mountain valley at night, one deep round chest-thumping boom with a long soft echo rolling off the mountains'),
    'fw_crackle': (4, 2.6, 'hundreds of tiny firework stars crackling and popping high in the night sky, a glittering shower that thins out to nothing'),
}

WHOLE = ['stove_tick', 'mouse_wall', 'woodpecker', 'geese', 'plow_far', 'above_steps', 'library_cough', 'puppy_whine', 'cutlery', 'cellar_drip', 'dawn_birds', 'wake_up', 'jar_smash', 'gold_enter', 'gold_knock', 'fw_boom', 'fuse_fizz', 'gold_pay', 'rocket_up']   # one take to a clip, as many clips as takes: side by side in one clip they came out thin or ran together. Codex listened to each and kept the good ones
HOT_TUB = {   # the tub behind the cabin (Kevin, 2027-01-02; scripts/hot_tub.gd)
    'tub_ready': (1, 2.5, 'one warm soft low chime, like a small bronze bell ringing under a thick blanket, round and glowing, fading slowly, cozy and deeply satisfying'),
    'loop_tub': (1, 12, 'warm bath water moving in a deep wooden tub, the microphone right above the surface: full, clear, round sloshes and laps against the boards one after another, with soft plopping bubbles, rich and close, plainly heard'),
}
HITS = ['jar_smash', 'gold_knock', 'gold_pay', 'fw_boom', 'rocket_up']   # of those, the ones cut right at the hit

ALL = {**WOOD, **HEARTH, **SWEETS, **LIFE, **ARCADE, **WORLD, **FIRST_NIGHT, **SWEEP, **SNOW_GLASS, **HOUSE, **OUTDOORS, **REWARDS, **LOOPS, **SKI, **CELLAR, **TUNNEL, **CAR, **RANK, **ZIP, **KENNEL, **AMBIENT, **DAWN, **PAYOFFS, **HOT_TUB}
NOTES = [523.25, 587.33, 659.26, 783.99, 880.0, 1046.5, 1174.66, 1318.51, 1567.98, 1760.0, 2093.0]
FIRST = .5   # seconds before the first take


def step(name):
    """Seconds from one take to the next."""
    return max(1.5, round(ALL[name][1] + (1.6 if name in AMBIENT else .8), 1))


def job(name):
    takes, long, what = ALL[name]
    if name.startswith('loop_'):
        if name in AMBIENT or name in DAWN:
            return {'name': name, 'seconds': float(long), 'description':
                    f'One continuous recording: {what}. It starts at once, keeps the same loudness from the first moment to the last, with no pauses, '
                    'no fade in, no fade out and no single loud event. Natural recording. No music, no voices.'}
        return {'name': name, 'seconds': float(long), 'description':
                f'One continuous recording: {what}. It starts at once, keeps the same loudness and pace from the first moment to the last, with '
                'no pauses, no fade in, no fade out and no single loud event. Close, dry, natural recording. No music, no voices, no background ambience.'}
    at = ', '.join(f'{FIRST + k * step(name):.1f}' for k in range(takes))
    many = (f'{takes} separate sounds, each slightly different, one every {step(name)} seconds, starting at {at} seconds, with complete '
            'silence between them.' if takes > 1 else f'One single sound, starting at {at} seconds, then silence.')
    if name in WHOLE:
        return {'name': name, 'clips': takes, 'seconds': long + 1.0, 'description':
                f'One sound, starting at 0.3 seconds: {what}. Natural outdoor or indoor field recording, gentle, never harsh. No music, no speech.'}
    if name in AMBIENT:
        return {'name': name, 'seconds': round(FIRST + takes * step(name), 1), 'description':
                f'{many} Each one is: {what}. Natural recording for a cozy winter cabin game, gentle and never harsh. No music, no speech, nothing else in the background.'}
    if name in ARCADE or name in RANK:
        return {'name': name, 'seconds': round(FIRST + takes * step(name), 1), 'description':
                f'{many} Each one is: {what}. Clean, dry and warm, never harsh or shrill. No voices, no background ambience, no backing music.'}
    return {'name': name, 'seconds': round(FIRST + takes * step(name), 1), 'description':
            f'{many} Each one is: {what}. Close, dry, natural recording for a cozy winter cabin game, warm and never harsh. '
            'No music, no voices, no background ambience.'}


if __name__ == '__main__':
    jobs = [job(n) for n in ALL]
    Path(sys.argv[1], 'jobs.json').write_text(json.dumps(jobs, indent=1), 'utf8')
    print(len(jobs), 'clips,', sum(v[0] for v in ALL.values()), 'takes,', round(sum(j['seconds'] for j in jobs)), 'seconds')
