class_name MorningTally
extends RefCounted
## 1.0 showMorning() without the screen: settles the night's money through `Guests.settle()`, then adds the bonus
## challenge, trust and the cat's news, the guest-book milestone, the next plan (the forecast), a letter from an old guest,
## each guest's memory and review. Returns what MorningScreen shows. Other systems add lines to the night's news by
## appending `[tag, text]` to `GameState.n.news` before the morning (fish, arcs, keepsakes, the peddler).
## Left to later PRs: favours and the peddler's sale (the shop), the fish pail, arcs and keepsakes (story).

const D := preload("res://data/guests_data.gd")
const MILESTONES := [[10, "Ten guests fed. Word is getting around."], [25, "25 guests fed. The valley knows you."],
	[50, "50 guests fed. Ada would be amazed."], [100, "100 guests fed. You're on the signpost."],
	[200, "200 guests. Your cabin is legend."]]
const CAT_GIFTS := ["a felt mouse", "a pinecone", "a single mitten (not yours)", "a crow feather", "a very proud stick"]
const STORY_LETTERS := {
	"hollis": "Ice is thick on the lake this year. I keep a perch in the snow for you, in case you come down. — H.",
	"wren": "Two lights on the ridge every night now. I don't need them, but I look anyway. — Wren",
	"opal": "Another pair of mittens is on its way. Do not argue. — Opal",
	"teodor": "I played the cabin song at a wedding. The bride cried. So did the goat. — T.",
	"barty": "Your bell rang true all the way down the pass. I could hear it in my sleep. — B. Cobb",
	"linnea": "Nine shooting stars from the observatory tonight. Not one of them as good as your porch. — Linnea",
	"mags": "The starter misses you. We fed it your name. Tobin says hello. — Mags",
	"pip": "Marmalade, I mean Biscuit, is she eating enough? Tell her I said hi. Draw me a picture of her. — Pip",
}
const LETTER_GIFTS := ["coins", "stock", "card"]


static func _pick(a: Array) -> Variant:
	return a[randi() % a.size()]


static func star_str(s: float) -> String:
	return "*".repeat(int(floor(s))) + ("+" if fmod(s, 1.0) > 0.0 else "")


static func _dish_word(g: Guest) -> String:
	if Treats.KINDS.has(g.dish_key):
		return String(Treats.KINDS[g.dish_key].many).to_lower()
	return String(Recipes.RECIPES[g.dish_key].name).to_lower() if Recipes.RECIPES.has(g.dish_key) else "supper"


## Run once per night. `guests` is the Guests node. Everything it changes is in GameState.g / n.
static func run(guests: Guests) -> Dictionary:
	var G_: Dictionary = GameState.g
	var N_: Dictionary = GameState.n
	var list: Array = guests.guests
	var before: int = G_.guestsServed
	var fed_before := Rank.fed(G_)
	var money := guests.settle()
	var earned: int = money.earned
	var served: int = money.served
	var challenge: String = N_.get("challenge", "")
	var bonus := 0
	if challenge != "" and NightEvents.challenge_done(list):
		bonus = NightEvents.CHALLENGES[challenge].bonus
	N_.bonusWon = bonus
	G_.trust = minf(1.0, float(G_.trust) + 0.03)
	var cat_news := ""
	if int(G_.kittens) < 2 and G_.night >= 13 and G_.trust >= 0.55 and G_.night < GameState.FINAL_NIGHT:
		G_.kittens = int(G_.kittens) + 2   # beside the one of night 7 (lost_cat.gd)
		cat_news = "%s had two kittens in the night!" % G_.catName
	elif G_.trust >= 0.35 and randf() < 0.3:
		cat_news = "%s left you %s." % [G_.catName, _pick(CAT_GIFTS)]
	earned += bonus
	G_.coins += bonus
	G_.earned += bonus
	var skiers := SkiHill.tickets(String(N_.get("event", "")))
	earned += skiers
	G_.earned += skiers
	var milestone := ""
	for m in MILESTONES:
		if before < m[0] and G_.guestsServed >= m[0]:
			milestone = m[1]
			G_.milestones.append(m[0])
			break
	var ups := Rank.settle(G_)
	G_.plan = NightEvents.make_plan(G_.night + 1, G_.plan)
	G_.sale = null
	G_.morningPick = null
	var letter := _letter(G_)
	var memories := {}
	for g in list:
		memories[g] = _memory(g)
	var quotes := _reviews(list, memories)
	# the ledger
	var rows: Array = []
	for g in list:
		rows.append(_row(g, quotes.get(g, "")))
	var news: Array = []
	if milestone != "":
		news.push_front(["Milestone", milestone])
	var extras: Array = []   # what else paid, under the guests: with their tips it comes to `earned`
	if bonus:
		var ch: Dictionary = NightEvents.CHALLENGES[challenge]
		extras.append({"art": ch.art, "who": "Bonus", "sub": String(ch.did).replace("the cat", G_.catName), "tip": bonus})
	if cat_news != "":
		news.append(["Cat", cat_news])
	if skiers:
		extras.append({"art": "w_clear", "who": "Ski hill", "sub": "Lift tickets", "tip": skiers})
	for r in ups:
		earned += int(Rank.LIST[r].coins)
		extras.append({"art": "star", "who": "Bonus", "sub": Rank.LIST[r].name, "tip": Rank.LIST[r].coins})
	news.append_array(N_.get("news", []))
	if int(N_.turnedAway) > 0:
		var t: int = N_.turnedAway
		var tip := " Buy a guest cot." if not GameState.has_up("cot") else (" Buy a fireside bench." if not GameState.has_up("bench") else (" Buy a sleeping loft." if not GameState.has_up("loft") else ""))
		news.append(["Passed by", ("One traveler" if t == 1 else "%d travelers" % t) + " left: no free seats." + tip])
	var final: bool = G_.night == GameState.FINAL_NIGHT
	GameState.save_game()
	return {"night": G_.night, "final": final, "rows": rows, "extras": extras, "empty": list.is_empty(), "earned": earned, "coins": G_.coins, "served": served,
		"news": news, "letter": letter, "plan": {} if final else G_.plan, "rank": Rank.progress(G_, Rank.fed(G_) - fed_before), "ups": ups, "story": _story(list)}


## The story guest's note and gift, if one was fed.
static func _story(list: Array) -> Dictionary:
	for g in list:
		if g.data.get("isStory", false) and (g.state == "fed" or g.state == "asleep"):
			var gift: Dictionary = g.data.get("gift", {})
			return {"note": g.data.get("note", "Thank you for the soup."), "gift": gift.get("name", ""), "effect": gift.get("effect", "")}
	return {}


## A guest's row: what they wrote, their stars and tip, and `bad`, the one thing that would have pleased them more.
static func _row(g: Guest, quote: String) -> Dictionary:
	if g.state == "none":
		return {"who": g.data.name, "look": g.data.get("look", {}), "quote": "", "bad": "Never made it to the door", "stars": "", "tip": 0}
	var fed: bool = g.state == "fed" or g.state == "asleep"
	return {"who": g.data.name, "look": g.data.get("look", {}), "quote": quote, "bad": _bad(g, fed), "stars": star_str(g.stars), "tip": g.tip, "dish": g.dish_key if fed else ""}


static func _bad(g: Guest, fed: bool) -> String:
	if not fed:
		return "Went to bed hungry"
	if g.allergic and g.avoid:
		return "Can't eat %s, and got it anyway" % g.avoid.word
	for k in g.needs:
		if k != "food" and g.needs[k].failed:
			return "Never got " + String(D.NEEDS[k].what)
	if g.fed_at - g.seated_at >= 140.0:
		return "Waited too long for food"
	if g.warm_n > 0.0 and g.warm_sum / g.warm_n < 40.0:
		return "The cabin was too cold"
	if g.loo_yuck:
		return "The porta-potty was dirty"
	if g.lukewarm:
		return "The soup had gone cold"
	if g.arrive_snow > 0.55:
		return "Snow blocked the door"
	if g.stars < 4.0 and not g.liked and Recipes.RECIPES.has(g.data.get("likes", "")):
		return "Wanted " + String(Recipes.RECIPES[g.data.likes].name).to_lower()
	return ""


## 1.0's guest-book memory: from what happened to them tonight, only for a 3.5-star stay.
static func _memory(g: Guest) -> String:
	if g.state == "none" or g.stars < 3.5:
		return ""
	var N_: Dictionary = GameState.n
	var cat: String = GameState.g.catName
	var m: Array = []
	if g.get("cat_helped") and not g.needs.has("cold"):
		m.append(cat + " curled up against my boots when I came in frozen. I will never forget that cat.")
	if g.liked:
		m.append(_pick(["They remembered I love %s. Nobody remembers." % _dish_word(g), "The %s. I am still thinking about the %s." % [_dish_word(g), _dish_word(g)]]))
	if g.chef:
		m.append("You could taste that someone stood and stirred that pot properly.")
	if g.cocoa_perfect:
		m.append("There was a GOLDEN marshmallow in my cocoa. I am telling everyone." if g.get("gold_mallow") else "Cocoa with marshmallows, poured just so.")
	if g.get("mediated"):
		m.append("I was a grump. The keeper sorted it out kindly. I owe them a pie.")
	if g.shawl:
		m.append("Someone tucked a tartan quilt over my knees. I nearly cried.")
	if N_.get("bellRung", false):
		m.append("There is a supper bell by the door. When it rang, everyone cheered.")
	if int(N_.get("stars", 0)) > 0:
		m.append("The keeper saw a shooting star from the yard. I made a wish too. Not telling.")
	if g.arrive_snow < 0.15:
		m.append("Someone had shovelled the whole path. Little things.")
	match N_.get("event", ""):
		"blizzard": m.append("Outside, the mountain was ending. Inside, it was warm.")
		"fog": m.append("I was lost in the fog until I saw the porch light.")
		"clear": m.append("I have never seen so many stars as from that window.")
	if g.get("saw_aurora"):
		m.append("We stood in the snow in our coats and watched the sky turn green. I will tell my grandchildren.")
	if g.data.get("companion") or g.data.get("partner"):
		m.append("We had the good chairs by the fire, together. Forty winters, and that was one of the best nights.")
	return _pick(m) if m else ""


## Everyone's line in the guest book: their memory, or something to match their stars that nobody else said tonight.
static func _reviews(list: Array, memories: Dictionary) -> Dictionary:
	var G_: Dictionary = GameState.g
	var quotes := {}
	for g in list:
		if g.state == "none":
			continue
		var q: Array
		if g.stars >= 4.5:
			q = ["Best night on the mountain.", "I would walk through a blizzard to come back.", "Felt like coming home."]
		elif g.stars >= 3.5:
			q = ["A warm, kind little place.", "Good soup, good fire. I slept well.", "Exactly what a cold night needs."]
		elif g.stars >= 2.5:
			q = ["Decent enough shelter from the storm.", "Not bad. A few rough edges.", "It kept the snow off."]
		else:
			q = ["I have had warmer nights in a snowbank.", "I will be finding somewhere else next time.", "Not my favourite night."]
		var fresh := q.filter(func(l): return l not in quotes.values())
		quotes[g] = memories[g] if memories[g] != "" else _pick(fresh if fresh else q)
		G_.reviews.push_front({"night": G_.night, "name": g.data.name, "role": g.data.role, "stars": g.stars,
			"quote": quotes[g], "good": g.good.slice(0, 3), "bad": g.bad.slice(0, 2)})
	G_.reviews = G_.reviews.slice(0, 40)
	return quotes


## A letter from someone who stayed before, now and then, waiting in the mailbox by the porch path (Driveway.take_mail).
static func _letter(G_: Dictionary) -> String:
	if G_.night < 3 or G_.mail.size() >= 3 or randf() >= 0.7:
		return ""
	var pool: Array = []
	for k in G_.journal:
		var j: Dictionary = G_.journal[k]
		if int(j.get("last", G_.night)) < G_.night and float(j.best) >= 3.5:
			pool.append(k)
	if pool.is_empty():
		return ""
	var key: String = _pick(pool)
	var j: Dictionary = G_.journal[key]
	var base := key.trim_suffix("-sol")
	var dish: String = String(Recipes.RECIPES[j.likes].name).to_lower() if Recipes.RECIPES.has(j.likes) else "soup"
	var text: String = STORY_LETTERS.get(base, _pick(["I made it down the pass. I still think about the %s. Nobody in the valley makes it like you do." % dish,
		"I told everyone where I work about your cabin. Expect company. I put a little something in the envelope.",
		"I found this postcard of the mountain and thought of your fire. Pin it somewhere warm.",
		"I dreamed about your cat last night. That is all. That is the whole letter."]) + " — " + j.name)
	G_.mail.append({"from": j.name, "text": text, "gift": _pick(LETTER_GIFTS)})
	return j.name
