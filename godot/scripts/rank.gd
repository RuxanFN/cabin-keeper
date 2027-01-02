class_name Rank
## What the cabin is known as (Kevin, 2027-01-01): eight names in place of 1.0's reputation tiers. Guests fed bring the next one (a critic
## counts two more) and it never goes down (`g.rank`, set by MorningTally). Each pays coins, sends a new guest (QuestsData UNIQUES `minTier`) and puts
## something real in the yard, which is empty the day you arrive. The fence is always there: it is no reward.
## Anything earned is handed to `own()`, which hides it and lets go of its colliders until its rank. Pictures: assets/ui/rank (tools/cabin_art).

const LIST := [
	{"name": "Forgotten Cabin", "need": 0, "coins": 0, "yard": "", "sub": "", "guest": ""},
	{"name": "Warm Stop", "need": 3, "coins": 20, "yard": "Lanterns", "sub": "Down the path", "guest": "ike"},
	{"name": "Friendly Hearth", "need": 7, "coins": 35, "yard": "Rocking chair", "sub": "On the porch", "guest": "nell"},
	{"name": "Local Favorite", "need": 13, "coins": 60, "yard": "String lights", "sub": "And a snowman", "guest": "auguste"},
	{"name": "Talk of the Valley", "need": 19, "coins": 100, "yard": "Yard swing", "sub": "Take a seat", "guest": "cass"},
	{"name": "Mountain Gem", "need": 27, "coins": 150, "yard": "Grand gate", "sub": "With garlands", "guest": "elspeth"},
	{"name": "Famous for Miles", "need": 37, "coins": 220, "yard": "Fire circle", "sub": "And a doghouse", "guest": "grigor"},
	{"name": "Legend of the Pass", "need": 48, "coins": 300, "yard": "Golden star", "sub": "And aurora nights", "guest": "sven"},
]

static var hold := _asked()   ## the yard shown as of this rank whatever the save says; -1: the save's


## `-- --rank 4` for pictures. The checks have the whole yard to look at.
static func _asked() -> int:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--rank")
	if i >= 0 and i + 1 < args.size():
		return clampi(int(args[i + 1]), 0, LIST.size() - 1)
	return LIST.size() - 1 if "--check" in args or Array(args).any(func(a): return a.begins_with("--bake")) else -1


## A cabin scene starts: the title's full yard is over.
static func unhold() -> void:
	hold = _asked()


static func at() -> int:
	return hold if hold >= 0 else int(GameState.g.get("rank", 0))


static func fed(g: Dictionary) -> int:
	return int(g.get("guestsServed", 0)) + int(g.get("critics", 0)) * 2


static func of(guests: int) -> int:
	var r := 0
	for i in LIST.size():
		if guests >= LIST[i].need:
			r = i
	return r


## Raises the save to the rank its guests have earned and pays for it. The new ranks, lowest first.
static func settle(g: Dictionary) -> Array:
	var ups := []
	for r in range(int(g.get("rank", 0)) + 1, of(fed(g)) + 1):
		g.rank = r
		g.coins += LIST[r].coins
		g.earned += LIST[r].coins
		ups.append(r)
	return ups


## For the ledger: the name now and the next, `share` (0-1) of the way from one to the other, `was` the share before tonight's `served`.
static func progress(g: Dictionary, served := 0) -> Dictionary:
	var r := int(g.get("rank", 0))
	var out := {"rank": r, "name": LIST[r].name, "next": "", "share": 1.0, "was": 1.0, "more": 0, "served": served, "fed": fed(g)}
	if r < LIST.size() - 1:
		var from: float = LIST[r].need
		var to: float = LIST[r + 1].need
		out.next = LIST[r + 1].name
		out.more = maxi(1, int(to) - fed(g))
		out.share = clampf((fed(g) - from) / (to - from), 0.0, 1.0)
		out.was = clampf((fed(g) - served - from) / (to - from), 0.0, 1.0)
	return out


## `n` is there from rank `r` on, or with `until` only before it.
static func own(n: Node, r: int, until := false) -> void:
	if r <= 0:
		return
	n.set_meta("rank", r)
	n.set_meta("until", until)
	n.add_to_group("ranked")
	_show(n)


static func _show(n: Node) -> void:
	var on: bool = (at() >= int(n.get_meta("rank"))) != bool(n.get_meta("until"))
	n.set("visible", on)
	for b: CollisionObject3D in n.find_children("*", "CollisionObject3D", true, false) + ([n] if n is CollisionObject3D else []):
		b.disable_mode = CollisionObject3D.DISABLE_MODE_REMOVE   # the loading screen makes every body stay in the physics, seen or not
	n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED   # a disabled body is out of the physics too


## The yard as the cabin's rank has it now.
static func refresh(tree: SceneTree) -> void:
	for n in tree.get_nodes_in_group("ranked"):
		_show(n)
