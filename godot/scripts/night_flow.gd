class_name NightFlow
extends Node
## 1.0's "Night flow" (startNight, sleep, endNight, startCine/updateCine, nextNight), the night's events (power cut, snow
## drifting against the door, the late traveler) and the door sign. Add one to a scene that has the inn (`Inn`), the
## `Player` and a `Guests` node (mountain_inn); `NightSky` and the clock run on their own.
##
## The night's plan is `GameState.g.plan` ({night, event, challenge}); `apply_plan()` copies it into `GameState.n` once per
## night (`n.planned`), so travelling to the road and back does not roll it again. The clock's `GameState.dawn` (or the
## bed) calls `end_night()`: the cinematic plays over `NightClock.hold` / `NightSky.cloud_hold`, then the morning tally
## (morning_tally.gd) opens on `MorningScreen`, and its button starts the next night.
## shortcut: no hot mug in the keeper's hands at dawn (the cocoa PR adds the mug to `Hands.carried`), no stove-pipe or
## porch lamps in the power cut (only the string lights), no aurora and no solstice tree yet (outside and decor PRs).

const SIGN_AT := Vector3(0.55, 1.24, 0.062)            ## in the door hinge's space, under the wreath
const BED_AT := Vector3(3.35, 0.5, 0.55)
const DRIFT_AT := Vector3(2.0, 0.0, 3.45)
const START_AT := Vector3(0.6, 0.0, 1.3)               ## where the keeper wakes each night
const CINE_YARD := Vector3(2.6, 1.6, 11.2)
const STARS_AT := Vector3(2.3, 1.3, 9.9)               ## the night: the sky over the roof, tilting up as the stars wheel
const CINE_HIGH := Vector3(4.0, 9.0, 19.0)             ## sunrise: from over the gate ...
const CINE_OVER := Vector3(2.3, 8.0, 9.5)              ## ... bending over the gate's roof ...
const CINE_DAWN := Vector3(2.0, 1.75, 9.3)             ## ... down to the whole front, clear of the mailbox, the trees and the string lights
const CINE_DARK := 0.4                                 ## s with your eyes shut
const CINE_NIGHT := 2.6                                ## s under the stars
const CINE_DOWN := 3.4                                 ## s coming down
const CINE_REST := 0.6                                 ## s on the front before the ledger
const BED_PACE := 1.5                                  ## getting into bed, this much quicker than BedClimb's own clock
const CINE_FRONT := Vector3(0.3, 2.3, 1.5)             ## what it looks at there
const H_END := 29.0                                    ## the hour the time-lapse ends on (5 AM: the next day starts there)
const FADE_RATE := 1.7
const DAY_LAPSE := 4.0                                 ## seconds the sky takes from the morning to the next afternoon

var inn: Node3D
var guests: Guests
var player: Node3D
var morning: MorningScreen
var rank_up: RankScreen              ## before it, when the cabin has a new name
var bed: BedClimb                    ## getting into bed, while it plays
var cine := {}                       ## empty when no cinematic; see _cine_update
var tally := {}                      ## what the morning shows, for tests
var skip_cine := false               ## tests: go straight from end_night() to the morning
var _sign: Node3D
var _ask: CanvasLayer                ## "Go to bed?", while the bed asks
var _flip := 0.0
var _drift: MeshInstance3D
var _fade: ColorRect
var _cam: Camera3D
var rise: BedClimb                   ## getting up again, while it plays
var _skip: Label
var _skip_t := 0.0
var _sunrise: OmniLight3D            ## on the cabin's front at the end of the night; goes with _cam
var _bulbs: Array = []               ## [material, emission energy] of the string lights, for the power cut
var _fade_to := 0.0
var _force := -1.0
var _day_lapse := {}                 ## the day going by after the morning ledger (next_night), empty when none
var _open_lapse := {}                ## the day skipping on to 5 PM after the sign is flipped to Open, empty when none
const OPEN_LAPSE := 5.0              ## seconds the open time-lapse takes (plus a fade either side)


func _ready() -> void:
	add_to_group("night_flow")
	if inn == null:
		inn = get_parent().find_child("Inn", true, false)
	if player == null:
		player = get_parent().get_node_or_null("Player")
	var layer := CanvasLayer.new()
	layer.layer = 50
	_fade = Veil.new(Color(0.03, 0.03, 0.06, 0.0))
	layer.add_child(_fade)
	_skip = PixelUi.label("Esc to skip", "PxSubName")
	_skip.modulate.a = 0.0
	_skip.position = Vector2(10, 8) * PixelUi.px()
	layer.add_child(_skip)
	add_child(layer)
	morning = MorningScreen.new()
	morning.next_night.connect(next_night)
	morning.has_shop = true
	morning.shop.connect(_morning_shop)   # 1.0 "Visit the shop": the general store over the ledger
	morning.restart.connect(func():   # 1.0: a new winter from the ending
		GameState.g = GameState.fresh_game()
		morning.close()
		start_night(true)
		if Wake.inst:   # and its first night, from the cold hearth on
			Wake.inst.free()
		inn.add_child(Wake.new(inn)))
	add_child(morning)
	rank_up = RankScreen.new()
	rank_up.arrived.connect(show_yard)
	rank_up.done.connect(_ledger)
	add_child(rank_up)
	_build_sign()
	_build_bed()
	_build_drift()
	GameState.dawn.connect(_on_dawn)
	if not GameState.n.get("planned", false):
		start_night.call_deferred(false)   # after the guests node is up
	elif GameState.n.get("over", false) and not GameState.n.get("morningDone", false):
		end_night.call_deferred(false)     # the night ran out while we were on the road
	_find_bulbs.call_deferred()
	var args := OS.get_cmdline_user_args()
	if "--dawn-shots" in args:
		_dawn_shots.call_deferred(args[args.find("--dawn-shots") + 1])
	if "--night-shots" in args:
		_shots.call_deferred(args[args.find("--night-shots") + 1])


## The sign hangs on the door, not under this node: left behind, its prompt would ask a freed night (the check builds and frees one).
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_sign):
		_sign.queue_free()


func _exit_tree() -> void:
	if GameState.dawn.is_connected(_on_dawn):
		GameState.dawn.disconnect(_on_dawn)
	NightClock.hold = -1.0
	NightSky.cloud_hold = -1.0
	Film.cine = false
	Sfx.calm = 0.0
	if is_instance_valid(_sign):   # it hangs on the door, not on this: left behind, its prompt would call what is gone
		_sign.queue_free()


func _toast(text: String) -> void:
	get_tree().call_group("hud", "note", text)


## Say `text` after `secs`, if it is still the same night and nothing has ended it.
func _later(secs: float, text: String) -> void:
	var n := GameState.n
	await get_tree().create_timer(secs).timeout
	if is_same(GameState.n, n) and not n.get("over", false) and not cine:
		_toast(text)


# ---------------------------------------------------------------- the plan and the start of a night

## 1.0 startNight(). `fresh` rebuilds `n` (every night after the first load); the first call after loading only applies the plan.
func start_night(fresh: bool) -> void:
	end_cine()
	if fresh:
		if player and player.seated:
			player.stand(inn.to_global(START_AT))
		GameState.n = GameState.fresh_night()
	apply_plan()
	guests = guests if guests else get_parent().get_node_or_null("Guests") as Guests
	if fresh:
		if guests:
			guests.reset_guests()
		if player:
			player.global_position = inn.to_global(START_AT)
			player.rotation.y = 0.0
			player.cam.rotation.x = -0.05
		var fire := inn.get_node_or_null("Fire")
		if fire:
			fire.set_door(false)
	get_tree().call_group("snow", "reset_snow")   # after the weather is known: only a blizzard brings the snow back
	GameState.save_game()
	var n: Dictionary = GameState.n
	var night: int = GameState.g.night
	var fin := GameState.FINAL_NIGHT
	var st := Fire.storm()
	var intro := "Night 1. The snow is just starting." if night == 1 else "Night %d%s. %s tonight.%s" % [night, " of %d" % fin if night <= fin else "",
		NightEvents.word(st * 100.0, NightEvents.SNOW_WORDS), (" %d travelers coming." % guests.guests.size()) if guests and guests.guests.size() > 1 else ""]
	_toast(intro)
	if n.event != "" and NightEvents.EVENTS[n.event].start != "":
		_later(2.2, NightEvents.EVENTS[n.event].start)
	if n.challenge != "":
		var ch: Dictionary = NightEvents.CHALLENGES[n.challenge]
		_later(6.5, "Bonus: %s (+%d coins)" % [String(ch.text).replace("the cat", GameState.g.catName), ch.bonus])
	if not n.open and not Wake.on():
		_later(2.6, "Flip the door sign to Open when ready."
			if float(n.day) < 19.5 else "Light the fire, then flip the sign.")


## The plan for tonight into `n`: event, challenge, the weather number the sky and the guests read, the sign.
func apply_plan() -> void:
	var g: Dictionary = GameState.g
	var n: Dictionary = GameState.n
	if not (g.plan is Dictionary and int(g.plan.night) == g.night):
		g.plan = NightEvents.make_plan(g.night, g.plan)
	if int(g.night) == 4 and g.plan.event == "outage":   # a plan saved before Wren's night was a blizzard
		g.plan.event = "blizzard"
	n.planned = true
	n.event = g.plan.event if g.plan.event else ""
	n.challenge = g.plan.challenge if g.plan.challenge else ""
	n.storm = Fire.storm()
	n.open = GameState.tut_active() and (Wake.did("open") or not Wake.on())   # the first night you turn the sign once the inn is awake
	_door_in = 50.0 + randf() * 40.0
	n.signLate = GameState.has_up("innsign") and randf() < 0.45   # the lantern sign draws a late traveler about every other night
	if n.event == "drift":
		n.driftAt = 70.0 + randf() * 90.0
	_flip = 1.0 if n.open else 0.0


# ---------------------------------------------------------------- the night

func _process(dt: float) -> void:
	if guests == null:
		guests = get_parent().get_node_or_null("Guests") as Guests
	_fade.color.a = move_toward(_fade.color.a, _fade_to, dt * FADE_RATE)
	_update_sign(dt)
	_skip_t = maxf(0.0, _skip_t - dt)
	_skip.modulate.a = clampf(_skip_t * 2.0, 0.0, 1.0)
	if rise:
		_rise_update(dt)
	if cine:
		_cine_update(dt)
	elif _open_lapse:
		_open_lapse_update(dt)
	elif _day_lapse:
		_day_lapse_update(dt)
	var n: Dictionary = GameState.n
	if not n.get("planned", false) or n.get("over", false) or not n.get("live", false):
		_update_drift(dt)
		return
	_power_cut()
	_update_drift(dt)
	if GameState.ui_open:
		return
	_storm_door(dt)
	var t := float(n.time)
	if n.event == "late" and not n.lateDone and t > 170.0:
		n.lateDone = true
		_add_late_guest()
	if n.get("signLate", false) and not n.lateDone and t > 215.0 and guests and guests.guests.size() < guests.available_seats().size():
		n.lateDone = true
		_add_late_guest()
		_later(1.5, "Your sign drew a late traveler.")


## 1.0 addLateGuest(): a freezing traveler for a free seat, knocking in 14 seconds.
func _add_late_guest() -> void:
	if guests == null:
		return
	var free: Array = guests.available_seats().filter(func(s): return not guests.guests.any(func(g): return g.seat == s))
	if free.is_empty():
		_toast("No free seat. A traveler passed by.")
		return
	var g := guests.add_guest(guests.generic_guest(), free[0])
	g.needs.cold = {"t": 60.0, "max": 60.0, "done": false, "failed": false}
	g.knock_at = guests.now + 14.0
	g.set_meta("late", true)


## 1.0 powerCut() (event 'outage'): partway through the night the line comes down and the mains lights go dark; the
## guests get `needs.cold`. The lights come back before dawn.
func _power_cut() -> void:
	var n: Dictionary = GameState.n
	if not n.event in ["outage", "blizzard"]:
		return
	if not n.has("outage"):   # a blizzard takes the line down now and then
		n.outage = {"at": 80.0 + randf() * 90.0 if n.event == "outage" or randf() < 0.4 else INF, "out": false, "done": false}
	var o: Dictionary = n.outage
	if not o.out and not o.done and float(n.time) >= o.at:
		cut_power()
	if o.out and NightClock.sky_hour() > 28.6:
		power_back("The power is back.")


## A squall now and then throws the door open, and it stands open until you shut it. Only with you near enough to notice.
var _door_in := 60.0

func _storm_door(dt: float) -> void:
	var n: Dictionary = GameState.n
	if n.event != "blizzard" or not n.open or n.doorOpen or cine or StoryNights.out_there():
		return
	_door_in -= dt
	if _door_in > 0.0 or SkyLook.squall < 0.7 or float(n.get("drift", 0)) > 0.0 or player == null or player.global_position.distance_to(inn.global_position) > 25.0:
		return
	_door_in = 150.0 + randf() * 90.0
	get_tree().call_group("fire", "set_door", true)
	n.fire = maxf(0.0, float(n.fire) - 6.0)
	Sfx.play("gust_in", null, 1.5, 1.0, "Ambience")
	_toast("The door blew open! Shut it.")


func power_back(say: String) -> void:
	GameState.n.outage.out = false
	GameState.n.outage.done = true
	Sfx.play("lamp_on")
	_toast(say)
	_apply_power()


func cut_power() -> void:
	GameState.n.outage.out = true
	Sfx.play("lamp_out")
	_toast("%s cut the power!" % ("The storm" if GameState.n.event == "blizzard" else "Ice"))
	if guests:
		for g in guests.guests:
			if (g.state == "sitting" or g.state == "fed") and not g.needs.has("cold"):
				g.needs.cold = {"t": 60.0, "max": 60.0, "done": false, "failed": false}
				g.face.emote("cold", 4.0)
	_later(3.5, "Keep the fire high. Quilts help.")
	_apply_power()


func _find_bulbs() -> void:
	var root := inn.find_child("StringLights", true, false)
	if root == null:
		return
	var seen := {}
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mat := (m as MeshInstance3D).material_override as StandardMaterial3D
		if mat and mat.emission_enabled and not seen.has(mat):
			seen[mat] = true
			_bulbs.append([mat, mat.emission_energy_multiplier])
	_apply_power()


func _apply_power() -> void:
	var on := NightEvents.power_on()
	for b in _bulbs:
		b[0].emission_energy_multiplier = b[1] * Wake.power() if on else 0.0


# ---------------------------------------------------------------- the drift against the door

func _build_drift() -> void:
	_drift = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 1.0
	s.is_hemisphere = true
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("EEF3FA")
	m.roughness = 1.0
	s.material = m
	_drift.mesh = s
	_drift.position = DRIFT_AT
	_drift.scale = Vector3(0.9, 0.75, 0.5)
	_drift.visible = false
	inn.add_child(_drift)
	var u := Usable.new()
	u.position = DRIFT_AT + Vector3(0, 0.4, 0.3)
	u.radius = 2.0
	u.pick_radius = 0.9
	u.label = func(): return "E: dig" if float(GameState.n.get("drift", 0)) > 0.0 else ""
	u.used.connect(func(_p): dig_drift(1))
	inn.add_child(u)


## 1.0 digDrift(): one scoop. (The shovel's hold-to-dig comes with the snow-clearing polish; E is one scoop each.)
func dig_drift(scoops: int) -> void:
	var n := GameState.n
	if float(n.get("drift", 0)) <= 0.0:
		return
	n.drift = maxf(0.0, float(n.drift) - scoops)
	if n.drift == 0.0:
		_toast("Door cleared.")


func _update_drift(dt: float) -> void:
	var n: Dictionary = GameState.n
	if n.get("event", "") == "drift" and float(n.get("driftAt", 0)) > 0.0 and float(n.time) >= float(n.driftAt) and not GameState.ui_open:
		n.driftAt = 0.0
		n.drift = 4.0
		var fire := inn.get_node_or_null("Fire")
		if n.doorOpen and fire:
			fire.set_door(false)
		_toast("Snow blocks the door. Dig it out.")
	var d := float(n.get("drift", 0))
	_drift.visible = d > 0.0
	if d > 0.0:
		_drift.scale.y = lerpf(_drift.scale.y, 0.12 + d * 0.16, minf(1.0, dt * 8.0))


# ---------------------------------------------------------------- the door sign and the bed

func _build_sign() -> void:
	var hinge := inn.find_child("DoorHinge", true, false)
	if hinge == null:
		push_error("NightFlow: no door hinge")
		return
	_sign = Node3D.new()
	_sign.name = "OpenSign"
	_sign.position = SIGN_AT
	hinge.add_child(_sign)
	_sign.add_child(InnDress.bit("Item_opensign"))
	_update_sign(1.0)
	var u := Usable.new()
	# on the board itself, riding the door (it was a fixed point mid-doorway, so the prompt only came when staring through the door)
	var bb := AABB()
	for mi in _sign.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = Hands._rel(mi as Node3D, _sign) * (mi as MeshInstance3D).get_aabb()
		bb = b if bb.size == Vector3.ZERO else bb.merge(b)
	u.position = bb.get_center()
	u.radius = 1.7
	u.boxes = [[_sign, bb.grow(0.1)]]   # the board and a margin round it, nothing more: a cone round its middle took the door's whole lower half
	u.priority = 1
	u.label = func(): return "" if GameState.n.get("open", false) or not _on_porch() or Wake.not_ready() else "E: open the cabin"
	u.used.connect(func(_p): if _on_porch(): open_for_the_night())
	_sign.add_child(u)


## The sign hangs on the outside of the door: only the porch side can reach it, never through the door from indoors.
func _on_porch() -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	return p != null and inn.to_local(p.global_position).z > 3.0   # the front wall's outer face is z 3.1; 3.0 also covers standing in the open doorway


## 1.0 openForTheNight().
func open_for_the_night() -> void:
	if GameState.n.get("open", false) or Wake.not_ready():
		return
	GameState.n.open = true
	if Wake.on() and not Wake.did("open"):
		Wake.finish("open")
	Sfx.play("wood")
	if not GameState.tut_active(): _toast("OPEN FOR THE NIGHT. Travelers will start coming up the road.")
	if float(GameState.n.day) < NightClock.OPEN_HOUR and not GameState.tut_active() and player and not skip_cine:
		_start_open_lapse()


## Flipped to Open before 5 PM: a short cutscene from the yard, the sun running down the sky to 5 PM, then back on the porch
## with the day skipped on (the dusk then falls as it always did once you open).
func _start_open_lapse() -> void:
	_day_lapse = {}
	_open_lapse = {"t": 0.0, "h0": NightClock.sky_hour(), "cut": false}
	GameState.ui_open = true   # the keeper stands still and the clock waits; the sky follows NightClock.hold
	Film.cine = true
	_fade_to = 1.0


func _open_lapse_update(dt: float) -> void:
	var o := _open_lapse
	o.t += dt
	var t: float = o.t
	var fade := 1.0 / FADE_RATE
	if t < fade:
		return   # fading out on the porch
	if not o.cut:   # in the yard, looking back at the cabin and the sign
		o.cut = true
		_cam = Camera3D.new()
		_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved every frame, as the arms are
		_cam.fov = float(GameState.settings.get("fov", 68.0))
		add_child(_cam)
		_cam.make_current()
		_hands_visible(false)
		for h in get_tree().get_nodes_in_group("hud"):
			h.visible = false
		_fade_to = 0.0
	var k := clampf((t - fade) / OPEN_LAPSE, 0.0, 1.0)
	NightClock.hold = lerpf(float(o.h0), NightClock.OPEN_HOUR, _ease(k))
	_cam.global_position = inn.to_global(CINE_YARD + Vector3(-k * 1.4, k * 0.6, k * 1.0))
	_look(Vector3(0.4 - k * 0.6, 2.4 + k * 1.2, 0.0))
	if k >= 1.0 and _fade_to == 0.0:
		_fade_to = 1.0
	if t < fade * 2.0 + OPEN_LAPSE:
		return
	GameState.n.day = maxf(float(GameState.n.day), NightClock.OPEN_HOUR)
	_open_lapse = {}
	end_cine()   # the player's camera, the HUD and the hands back, the fade lifts
	GameState.ui_open = false


## 1.0 updateOpenSign(): CLOSED faces the porch when shut, OPEN once flipped; it lifts off the door as it turns.
func _update_sign(dt: float) -> void:
	if _sign == null:
		return
	var want := 1.0 if GameState.n.get("open", false) else 0.0
	if _force >= 0.0:
		want = _force
		_flip = _force
	_flip += (want - _flip) * minf(1.0, dt * 6.0)
	var mid := sin(_flip * PI)
	_sign.rotation = Vector3(0, (1.0 - _flip) * PI, mid * 0.12)
	_sign.position = SIGN_AT + Vector3(0, 0, mid * 0.19)


func _build_bed() -> void:
	var u := Usable.new()
	u.position = BED_AT
	u.radius = 1.7
	u.pick_radius = 0.9
	u.label = _bed_label
	u.used.connect(func(_p): ask_sleep())
	inn.add_child(u)
	BedClimb.prepare(_bed_node())


func _bed_node() -> MeshInstance3D:
	return inn.find_child("Item_bed", true, false) as MeshInstance3D


## 1.0 canSleep(): everyone has been fed and it is past 9:30 PM.
func can_sleep() -> bool:
	return guests != null and not cine and still_to_do() == ""


## Why you cannot go to bed yet: a guest not here or not fed, or a job open on Biscuit's list (not the small lessons, nor the notebook's favours). "" when all is done.
func still_to_do() -> String:
	var gs: Array = guests.guests if guests else []
	if gs.any(func(g): return g.state == "none" or g.state == "knocking"):
		return "Someone is still on the way"
	if gs.any(func(g): return g.state == "arriving"):
		return "Someone is just coming in"
	if gs.any(func(g): return g.state != "fed" and g.state != "asleep"):
		return "A guest is still hungry"
	var tut := get_tree().get_first_node_in_group("tutorial") as Tutorial
	return "Biscuit's list isn't finished" if tut != null and tut.guests == guests and tut.main_left else ""


func _bed_label() -> String:
	if cine or GameState.n.get("over", false) or Wake.on() and not Wake.did("open"):   # no sleep in a cold, empty inn
		return ""
	if StoryNights.out_there():
		return ""
	var left := still_to_do()
	return "E: sleep" if left == "" else left


## The bed asks first, so a stray E never ends the night (Kevin, 2026-12-29). Esc or "Not yet" leaves you up.
func ask_sleep() -> void:
	if _ask or GameState.ui_open or not can_sleep():
		return
	GameState.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.play("ui_book")
	_ask = CanvasLayer.new()
	_ask.layer = 20
	add_child(_ask)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = PixelUi.theme()
	_ask.add_child(root)
	root.add_child(UiStyle.veil())
	var cc := PixelUi.on_grid(CenterContainer.new())
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var sheet := PixelUi.panel()
	cc.add_child(sheet)
	var col := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 8)
	sheet.add_child(col)
	var say := TextureRect.new()   # in the buttons' own lettering
	say.texture = PixelUi.letters("Go to bed?", false, true, PixelUi.page_px())
	say.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	var head := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 5)
	head.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	head.add_child(PixelUi.fit(MoonAndStars.new(), Vector2(27, 19)))
	head.add_child(say)
	col.add_child(head)
	var row := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 6)
	col.add_child(row)
	var yes := MenuBtn.main("Yes")
	yes.pressed.connect(_answer_sleep.bind(true))
	row.add_child(yes)
	var no := MenuBtn.quiet("Not yet")
	no.pressed.connect(_answer_sleep.bind(false))
	row.add_child(no)
	yes.grab_focus.call_deferred()


## A half moon with two small stars beside it that brighten and dim in turn, in whole art pixels.
class MoonAndStars extends Control:
	const STARS := [[Vector2(3, 5), 0.0], [Vector2(6, 15), 2.1]]   ## where, and how far behind
	var _t := 0.0

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var k := PixelUi.px()
		draw_texture(PixelUi.icon("half_moon"), Vector2(8, 0) * k)
		for s: Array in STARS:
			var on := 0.5 + 0.5 * sin(_t * 1.5 + s[1])
			draw_rect(Rect2(s[0] * k, Vector2(k, k)), Color(PixelUi.CREAM_HI, 0.55 + 0.45 * on))
			for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				draw_rect(Rect2((s[0] + d) * k, Vector2(k, k)), Color(PixelUi.GOLD_HI, 0.75 * on))


func _answer_sleep(yes: bool) -> void:
	if _ask == null:
		return
	_ask.queue_free()
	_ask = null
	GameState.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.play("ui_press" if yes else "ui_back")
	if yes:
		sleep()


func _unhandled_input(e: InputEvent) -> void:
	if _ask and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_answer_sleep(false)


## 1.0 sleep(), once everyone is fed and the night's jobs are done (Christian, 2026-12-28; it worked any time before). Dawn ends the night all the same.
func sleep() -> void:
	if cine or GameState.n.get("over", false) or StoryNights.out_there() or not can_sleep():
		return
	var g := GameState.g
	g.learned.bed = true
	GameState.n.slept = true
	end_night(true)


# ---------------------------------------------------------------- the end of the night, the cinematic, the morning

func _on_dawn() -> void:
	end_night(false)


## 1.0 endNight(): stop the night and play the cinematic. The `over` flag stops the clock, `convoOn` freezes the guests.
func end_night(to_bed: bool) -> void:
	var n: Dictionary = GameState.n
	if cine or n.get("morningDone", false) or not n.get("planned", false):
		return
	if _day_lapse:   # in bed straight after waking: the night's time-lapse starts from the live hour, not the passing day
		_day_lapse = {}
		NightClock.hold = -1.0
	if GameState.tut_active():   # to bed, or dawn came first: either way that was the tutorial
		GameState.g.tutDone = true
		GameState.g.tutReplay = false
	if GameState.g.get("shelves") != null:
		Pantry.open_all()
		get_tree().call_group("cooking", "show_shelves")
	n.over = true
	n.convoOn = true
	n.ending = true
	Film.cine = true
	GameState.ui_open = true
	if skip_cine:
		_morning()
		return
	for h in get_tree().get_nodes_in_group("hud"):
		h.visible = false
	if to_bed and player and player.hands:
		player.hands.set_shown(false, true)   # whatever you hold is put away
	else:
		_hands_visible(false)
	if player and player.seated:
		player.stand(player.global_position)
	_cam = Camera3D.new()
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved every frame, as the arms are
	_cam.fov = float(GameState.settings.get("fov", 68.0))
	add_child(_cam)
	_cam.global_transform = player.cam.global_transform if player else Transform3D.IDENTITY
	_cam.make_current()
	var cl := clampf(NightSky.cloud(), 0.0, 1.0)
	cine = {"t": 0.0, "bed": to_bed, "h0": NightClock.sky_hour(), "fire0": float(n.fire), "cl0": cl, "p0": _cam.global_position, "q0": _cam.global_basis.get_rotation_quaternion(), "cut": 0}
	NightClock.hold = cine.h0
	NightSky.cloud_hold = cl
	if to_bed:
		get_tree().call_group("cat", "make_room")
		bed = BedClimb.new()
		bed.start(_bed_node(), player, _cam.global_transform)
	else:
		_fade_to = 1.0


func _hands_visible(on: bool) -> void:
	if player and player.hands:
		for c in player.hands.get_children():
			if c is CanvasLayer:
				c.visible = on


func end_cine() -> void:
	_bed_done()
	if _cam:
		_cam.queue_free()
		_cam = null
		if player:
			player.cam.make_current()
	if rise:
		rise.stop()
		rise = null
	cine = {}
	Film.cine = false
	Sfx.calm = 0.0
	_fade_to = 0.0
	_fade.color.a = 0.0
	NightClock.hold = -1.0
	NightSky.cloud_hold = -1.0
	_day_lapse = {}
	_open_lapse = {}
	_hands_visible(true)
	for h in get_tree().get_nodes_in_group("hud"):
		h.visible = true


func _bed_done() -> void:
	if bed:
		bed.stop()
		bed = null


static func _ease(k: float) -> float:
	return k * k * (3.0 - 2.0 * k)


func _look(target: Vector3) -> void:
	_cam.look_at(inn.to_global(target), Vector3.UP)


## Into bed (BedClimb) or a fade where you stand, then the stars over the roof as the night goes by (only from the bed), and the
## sunrise from over the trees, coming down to the front of the cabin. It stays there under the ledger.
func _cine_update(dt: float) -> void:
	var c := cine
	if bed and c.cut < 1:
		if not bed.step(dt * BED_PACE, _cam):
			return
		_bed_done()   # your eyes are shut: the dark stays while the bed is put back
		_fade.color.a = 1.0
		_fade_to = 1.0
		c.t = 0.0
	c.t += dt
	var t: float = c.t
	var t0 := CINE_DARK
	var t1: float = t0 + (CINE_NIGHT if c.bed else 0.0)
	var n := GameState.n
	if t < t0:
		return
	if t < t1:
		c.cut = 1
		var k := (t - t0) / (t1 - t0)
		NightClock.hold = lerpf(c.h0, maxf(c.h0, 27.0), _ease(k))
		NightSky.cloud_hold = lerpf(c.cl0, minf(c.cl0, 0.12), _ease(k))   # the snow eases off towards morning
		n.fire = lerpf(c.fire0, minf(c.fire0, 35.0), k)   # the windows sink to a low glow, still warm at dawn
		_cam.global_position = inn.to_global(STARS_AT)
		_look(Vector3(0.3, lerpf(6.0, 10.0, k), 0.0))
		_fade_to = 1.0 if t > t1 - 1.0 / FADE_RATE else 0.0
		_night_sound(dt, k)
		return
	if c.cut < 2:
		c.cut = 2
		_fade_to = 0.0
		morning.prepare(guests.guests)   # in the dark between the shots
		_sunrise = OmniLight3D.new()   # the sun comes up behind the cabin: the sky's glow on its front
		_sunrise.light_color = Color(1.0, 0.72, 0.5)
		_sunrise.omni_range = 16.0
		_sunrise.top_level = true
		_cam.add_child(_sunrise)
		_sunrise.global_position = inn.to_global(Vector3(-5.0, 4.5, 10.0))
	var u := clampf((t - t1) / CINE_DOWN, 0.0, 1.0)
	var down := _ease(u)
	NightClock.hold = maxf(c.h0, H_END - 0.3 * (1.0 - u) + minf(0.4, maxf(0.0, t - t1 - CINE_DOWN) * 0.02))
	NightSky.cloud_hold = minf(c.cl0, 0.12)
	_cam.global_position = inn.to_global(CINE_HIGH.lerp(CINE_OVER, down).lerp(CINE_OVER.lerp(CINE_DAWN, down), down))
	_look(Vector3(0.3, 7.0, 0.0).lerp(CINE_FRONT, _ease(minf(1.0, u * 1.4))))   # the peaks and the sky first
	_sunrise.light_energy = 3.5 * down
	_dawn_sound(dt, u)
	if not c.get("morning", false) and t > t1 + CINE_DOWN + CINE_REST:
		c.morning = true
		_morning()


## The wind gives way to still night air, and that to the morning's, with a bird now and then for as long as the ledger is up.
func _night_sound(dt: float, k: float) -> void:
	Sfx.calm = move_toward(Sfx.calm, 1.0, dt)
	Sfx.bed("night", _cam.global_position, 0.5 * (1.0 - smoothstep(0.85, 1.0, k)), 2.0, "Ambience")


func _dawn_sound(dt: float, u: float) -> void:
	Sfx.calm = move_toward(Sfx.calm, 1.0, dt)
	Sfx.bed("dawn", _cam.global_position, 0.5 * smoothstep(0.0, 0.3, u), 2.0, "Ambience")
	cine.bird = float(cine.get("bird", 1.2)) - dt
	if cine.bird <= 0.0:
		cine.bird = randf_range(6.0, 13.0)
		Sfx.play("dawn_birds", _cam.global_position + inn.global_basis * Vector3(randf_range(-9.0, 9.0), 4.0, -8.0), 0.6, 1.0, "Ambience", 10.0)


## The new day starts in your own bed: your eyes open, the covers go back, and you get up beside it (BedClimb.rise).
func _wake_up() -> void:
	var b := _bed_node()
	if skip_cine or b == null or player == null or player.hands == null:
		return
	GameState.ui_open = true   # the keeper lies still; the sun goes on across the sky
	Film.cine = true
	_hands_visible(false)
	_cam = Camera3D.new()
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved every frame, as the arms are
	_cam.fov = player.cam.fov
	add_child(_cam)
	_cam.make_current()
	rise = BedClimb.new()
	rise.start(b, player, b.global_transform * Keyed.pose(BedClimb.AT[0][1], BedClimb.LOOK[0][1]))
	rise.t = BedClimb.END
	rise.rise(0.0, _cam)
	Sfx.play("wake_up", null, 0.5)


func _rise_update(dt: float) -> void:
	if rise.rise(dt, _cam):
		_risen()


func _risen() -> void:
	var eye: Transform3D = rise.up()
	rise.stop()
	rise = null
	var floor_y: float = inn.to_global(START_AT).y
	player.global_position = Vector3(eye.origin.x, floor_y, eye.origin.z)
	player.rotation.y = eye.basis.get_euler().y
	player.cam.rotation.x = eye.basis.get_euler().x
	player.reset_physics_interpolation()
	player.cam.make_current()
	_cam.queue_free()
	_cam = null
	Film.cine = false
	_hands_visible(true)
	GameState.ui_open = false


func _input(e: InputEvent) -> void:
	if not rise and (not cine or cine.get("morning", false)) or not (e is InputEventKey or e is InputEventMouseButton) or not e.is_pressed():
		return
	get_viewport().set_input_as_handled()
	if e is InputEventKey and e.physical_keycode == KEY_ESCAPE:
		skip()
	else:
		_skip_t = 3.0


## Esc: straight to the morning, or out of bed.
func skip() -> void:
	_skip_t = 0.0
	if rise:
		_risen()
	elif cine and not cine.get("morning", false):
		_bed_done()
		_fade.color.a = 1.0
		cine.t = CINE_DARK + (CINE_NIGHT if cine.bed else 0.0) + CINE_DOWN


## 1.0 showMorning(): the tally, then the ledger (or the ending after the solstice).
func _morning() -> void:
	var n := GameState.n
	n.morningDone = true
	Film.cine = false   # the ledger wants a soft picture behind it
	tally = MorningTally.run(guests)
	if tally.final:
		GameState.g.ended = true
		GameState.save_game()
	if tally.ups.is_empty():
		_ledger()
	else:
		rank_up.show_ups(tally)


func _ledger() -> void:
	if tally.final:
		morning.show_ending()
	else:
		morning.show_tally(tally)


## What the cabin's name has earned stands in the yard from now on.
func show_yard() -> void:
	Rank.refresh(get_tree())
	inn.dress.refresh()
	get_tree().call_group("winter", "refresh")


func _morning_shop() -> void:
	var boards := get_tree().root.find_children("*", "UpgradeBoard", true, false)
	if boards.is_empty():
		return
	var b: UpgradeBoard = boards[0]
	b.layer = morning.layer + 1   # over the ledger, back to the ledger when it closes
	b.open()
	b.visibility_changed.connect(func():
		if not b.visible:
			b.layer = 3
			GameState.ui_open = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE, CONNECT_ONE_SHOT)


## 1.0 nextNight(): the next night starts from the morning screen.
func next_night() -> void:
	morning.close()
	var h0 := NightClock.sky_hour()   # the dawn the ledger was shown over
	GameState.g.night += 1
	ToolSpots.tidy()
	GameState.save_game()
	start_night(true)
	_day_lapse = {"t": 0.0, "h0": h0 - 24.0 if h0 >= 24.0 else h0}
	if float(GameState.n.day) < 20.0:   # the day carries on from the dawn behind the ledger (5 AM and a few minutes), never back
		GameState.n.day = maxf(float(GameState.n.day), _day_lapse.h0)
	NightClock.hold = _day_lapse.h0   # this very frame too: no flash of the afternoon
	_wake_up()


## The sun crosses from the morning to the new afternoon in DAY_LAPSE seconds, so it never jumps from east to west.
## It eases onto the live hour (the afternoon clock keeps running underneath), then lets go.
func _day_lapse_update(dt: float) -> void:
	_day_lapse.t += dt
	var k := _ease(minf(1.0, float(_day_lapse.t) / DAY_LAPSE))
	NightClock.hold = -1.0
	if k < 1.0:
		NightClock.hold = lerpf(_day_lapse.h0, NightClock.sky_hour(), k)
	else:
		_day_lapse = {}


## `-- --inn --dawn-shots <existing dir>`: the stars, the sunrise and getting out of bed, a picture every half second, then quits.
func _dawn_shots(dir: String) -> void:
	await get_tree().create_timer(14.0).timeout   # the mountains have streamed in
	GameState.n.fire = 70.0
	NightClock.hold = 23.0
	await get_tree().process_frame
	end_night(false)
	cine.bed = true   # every shot, as from the bed
	var i := 0
	var at := 0.0
	var pressed := false
	while not pressed or rise:
		await RenderingServer.frame_post_draw
		at += get_process_delta_time()
		if at >= 0.5:
			at = 0.0
			get_viewport().get_texture().get_image().save_png(dir.path_join("dawn_%02d.png" % i))
			i += 1
		if not pressed and cine.get("morning", false):
			pressed = true
			next_night()
			GameState.n.fire = 70.0
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("dawn_%02d.png" % i))
	get_tree().quit()


## `-- --inn --night-shots <existing dir>`: the door sign closed and open, a blizzard night over the yard, dawn on the front,
## the morning ledger, then quits.
func _shots(dir: String) -> void:
	for i in 20:
		await get_tree().process_frame
	var cam := Camera3D.new()
	cam.fov = 70
	get_parent().add_child(cam)
	cam.make_current()
	_hands_visible(false)
	for h in get_tree().get_nodes_in_group("hud"):
		h.visible = false
	var n := GameState.n
	var shot := func(file: String, at: Vector3, look: Vector3) -> void:
		cam.look_at_from_position(inn.to_global(at), inn.to_global(look), Vector3.UP)
		for i in 8:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(file))
		print("saved ", file)
	NightClock.hold = 24.0
	GameState.n.open = false
	n.open = false   # night 1 starts open (the tutorial night)
	await get_tree().create_timer(1.0).timeout
	_force = 0.0
	await get_tree().create_timer(0.3).timeout
	await shot.call("night_sign_closed.png", Vector3(2.35, 1.5, 4.4), Vector3(2.0, 1.25, 3.1))
	_force = 1.0
	await get_tree().create_timer(0.3).timeout
	await shot.call("night_sign_open.png", Vector3(2.35, 1.5, 4.4), Vector3(2.0, 1.25, 3.1))
	_force = -1.0
	n.event = "blizzard"
	n.storm = Fire.storm()
	NightClock.hold = 25.0
	await shot.call("night_blizzard.png", Vector3(9, 2.2, 17), Vector3(1, 3.0, 4))
	n.event = "drift"
	n.drift = 4.0
	NightClock.hold = 23.0
	await shot.call("night_drift.png", Vector3(2.6, 1.6, 5.4), Vector3(2.0, 0.6, 3.3))
	n.drift = 0.0
	n.event = ""
	NightClock.hold = 30.4
	await shot.call("night_dawn_front.png", CINE_DAWN, CINE_FRONT)
	NightClock.hold = -1.0
	if guests:
		guests.reset_guests()
		for g in guests.guests:
			g.state = "asleep"
			g.liked = true
			g.dish_key = g.data.likes
			g.seated_at = 10.0
			g.fed_at = 40.0
			g.warm_sum = 80.0
			g.warm_n = 1.0
	NightClock.hold = 30.4
	skip_cine = true
	n.event = ""
	end_night(false)
	await get_tree().create_timer(0.5).timeout
	for i in 6:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("night_morning.png"))
	print("saved night_morning.png")
	get_tree().quit()
