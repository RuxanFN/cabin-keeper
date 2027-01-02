class_name NightSave
extends RefCounted
## The night in progress, kept in the save beside `g` (game_state.gd save_game): {night, clock, n}. `n` is GameState.n as
## Godot's own bytes in base64 (numbers, vectors and INF come back as they were, never an object), with the guests under
## `saved` and the keeper under `at`. `GameState.begin_night` puts it back; the cabin's parts read `n` when they are built.
## Some moments cannot be put back (`blocked`): the save then keeps the last good picture of the same night.

const LEAVE := ["live", "convoOn", "nbOpen", "clickUsed", "tutRunning", "lastHour", "ending", "saved", "at"]   ## of this very moment, not of the night
const GUEST := ["needs", "avoid", "knock_at", "seated_at", "fed_at", "warm_sum", "warm_n", "liked", "allergic", "tier", "dish_key", "well_made", "chef",
	"lukewarm", "full_recipe", "cocoa", "cocoa_perfect", "cookie", "cookie_tip", "treats", "treat_tip", "pet_near", "talked", "talked_pref", "arrive_snow",
	"comp_t", "cat_t", "wait_needs", "queue", "loo_want", "loo_done", "loo_yuck", "sauna", "sauna_want", "tub_want", "shawl", "waited", "eat_total"]
const NEAR := 25.0   ## m from the cabin within which the keeper comes back where they stood; from further off, by the hearth


## True while the night cannot be written down: the first night's lessons, a talk, somebody lost outside, the way to bed.
static func blocked(tree: SceneTree) -> bool:
	var n: Dictionary = GameState.n
	if not n.get("planned", false) or n.get("over", false) or n.get("morningDone", false) or n.get("convoOn", false) or GameState.tut_active():
		return true
	var mgr := tree.get_first_node_in_group("guests_mgr") as Guests
	var flow := tree.get_first_node_in_group("night_flow") as NightFlow
	return mgr == null or flow == null or mgr.seating or not flow.cine.is_empty() or mgr.convo.on or StoryNights.out_there() \
		or mgr.guests.any(func(g): return g.state == "lost")


## What goes in the save. `old`: what the last one had.
static func take(tree: SceneTree, old: Dictionary) -> Dictionary:
	var n: Dictionary = GameState.n
	var night := int(GameState.g.night)
	if blocked(tree):
		return {} if n.get("morningDone", false) or int(old.get("night", -1)) != night else old
	var mgr := tree.get_first_node_in_group("guests_mgr") as Guests
	var out := {}
	for k in n:
		if not k in LEAVE and not n[k] is Object:
			out[k] = _plain(n[k])
	var waiting: Guest = null   # the one the storm will lose later tonight: picked again
	if StormLost.inst and StormLost.stage() == StormLost.Lost.WAIT:
		waiting = StormLost.inst.who
		out.erase("stormLost")
	out.saved = {"now": mgr.now, "seq": mgr.guest_seq, "used": mgr._used.duplicate(), "helped": mgr._helped,
		"guests": mgr.guests.map(func(g): return _guest(g, mgr.now, StormLost.inst._due if g == waiting else -1.0))}
	var p := tree.get_first_node_in_group("player") as Node3D
	if p and not p.seated and p.visible and p.global_position.distance_to(mgr.global_position) < NEAR and p.global_position.y > -0.5:
		out.at = [p.global_position, p.rotation.y]
	return {"night": night, "clock": NightClock.clock_text(), "n": Marshalls.variant_to_base64(out)}


## `night` from the save over a fresh `n`; {} when it is not this night's, or is damaged.
static func back(night: Dictionary) -> Dictionary:
	if int(night.get("night", -1)) != int(GameState.g.night) or not night.get("n") is String:
		return {}
	var n = Marshalls.base64_to_variant(night.n)
	return n if n is Dictionary and n.get("planned", false) and n.get("saved") is Dictionary else {}


static func _plain(v: Variant) -> Variant:
	match typeof(v):
		TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID:
			return null
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				d[k] = _plain(v[k])
			return d
		TYPE_ARRAY:
			var a := []
			for x in v:
				a.append(_plain(x))
			return a
	return v


static func _guest(g: Guest, now: float, due: float) -> Dictionary:
	var d := {"data": _plain(g.data), "seat": g.seat, "state": g.state, "car": g.car != null, "bed": "", "meta": {}}
	for k in GUEST:
		d[k] = _plain(g.get(k))
	if g.course != null:
		d.queue.push_front(_plain(g.course))   # from the start of it
	for k in g.get_meta_list():
		if not g.get_meta(k) is Object:
			d.meta[String(k)] = _plain(g.get_meta(k))
	if g.state in ["knocking", "arriving"] or g.approach:   # on their way in: they come up to the door again
		d.state = "none"
		d.knock_at = now
		d.car = false
	elif due >= 0.0:
		d.knock_at = due
	if g.in_loft or g.anim == "toloft":
		d.bed = "loft"
	elif g.outside or g.anim == "tosnow":
		d.bed = "snow"
	elif g.lying or g.anim == "tobed":
		d.bed = "cot"
	return d


## The saved guests, each built again and put where they were.
static func seat(mgr: Guests, saved: Dictionary) -> void:
	mgr._own = saved.now
	mgr.now = saved.now
	mgr.guest_seq = saved.seq
	mgr._used = saved.used
	mgr._helped = saved.helped
	for d in saved.guests:
		var g := mgr.add_guest(d.data, d.seat)
		for k in GUEST:
			if d.has(k):
				g.set(k, d[k])
		g.needs.erase("company")   # a night from before the lonely wish went
		for k in d.meta:
			g.set_meta(k, d.meta[k])
		if d.state == "none":
			continue
		g.state = d.state
		g.waited = true
		g.visible = true
		var s: Dictionary = mgr.seat(g.seat)
		g.position = Vector3(s.p.x, 0.02, s.p.z)
		g.rotation.y = s.ry
		g.attach_carry()
		g.set_down_carry()
		g.pose_sit(true, s.h)
		if d.car:
			mgr.to_park.append(g)
		if d.get("eating", false):   # a night from before guests had a queue
			g.queue = [{"k": "meal", "item": g.dish_key, "total": g.eat_total}]
		if d.state in ["sitting", "fed"]:
			g._next_course()
		elif d.state == "asleep":
			g.doze_k = 1.0
			match d.bed:
				"loft": g.lie_in_loft()
				"cot": g.lie_down()
				"snow":
					g.stand_still()
					g.position = Guest.SNOW_BED[-1]
					g.rotation.y = 0.35
					g.outside = true
