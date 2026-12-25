extends Node
## Dev helper: `godot --path godot -- --inn --guest-shots <existing dir>` runs a night's four guests (armchair, cot, bench,
## loft) through arriving, sitting, eating and sleeping and saves close-ups of each stage (clipping hunt: seats, cot, ladder).
## GS_SNOW=1: the snowman's walk out to sleep in the yard instead. Added by Guests when the flag is given.

var dir := ""
var gs: Guests
var cam: Camera3D


func _ready() -> void:
	gs = get_parent()
	cam = Camera3D.new()
	cam.fov = 62
	gs.get_parent().add_child.call_deferred(cam)
	run.call_deferred()


func _wait(cond: Callable, secs := 90.0) -> void:
	var t0 := gs.now
	while not cond.call() and gs.now - t0 < secs:
		await get_tree().process_frame


func _snap(name: String, from: Vector3, to: Vector3) -> void:
	cam.current = true
	cam.look_at_from_position(gs.to_global(from), gs.to_global(to))
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))
	print("saved ", name)


func run() -> void:
	await get_tree().create_timer(1.5).timeout
	GameState.g.night = 5
	GameState.g.up = {"cot": 1, "bench": 1, "loft": 1}
	GameState.n = GameState.fresh_night()
	get_tree().call_group("hud", "hide")
	var inn: Node3D = gs.inn
	inn.dress.refresh()
	if OS.get_environment("GS_SNOW") != "":   # the snowman going out to sleep in the yard
		var d := gs.generic_guest()
		d.look = {"costume": "snowman", "coat": 0x3F5E4A, "scarf": 12597547, "hairStyle": "bald", "scale": 1.0}
		d.name = "Mr. Flurry"
		var g := gs.add_guest(d, 1)
		g.position = gs.seat(1).p
		g.rotation.y = gs.seat(1).ry
		g.visible = true
		g.state = "fed"
		g.go_to_sleep()
		for z in [1.4, 2.6, 3.9, 5.6]:
			await _wait(func(): return g.position.z > z)
			await _snap("snow_z%d" % int(z * 10), Vector3(g.position.x - 1.6, 1.7, g.position.z + (2.6 if z > 3.0 else -2.4)), g.position + Vector3(0, 0.8, 0))
		await _wait(func(): return g.outside)
		await get_tree().create_timer(6.0).timeout
		await _snap("snow_bed", Vector3(3.2, 1.7, 11.5), Vector3(4.4, 0.9, 7.3))
		await _snap("snow_bed_close", Vector3(5.6, 1.4, 9.6), Vector3(5.0, 0.8, 7.3))
		await _snap("snow_bed_side", Vector3(8.0, 1.2, 7.8), Vector3(4.6, 0.7, 7.3))
		await _snap("snow_bed_room", Vector3(1.6, 1.9, 2.4), Vector3(-1.2, 0.9, 0.0))
		get_tree().quit()
		return
	var guests: Array[Guest] = []
	for s in [0, 1, 2, 3]:
		var d := gs.generic_guest()
		d.look.scale = 1.0
		d.look.h = 1.0
		if OS.get_environment("GS_TRIPO") != "":   # try Tripo models: GS_TRIPO=librarian,chef,... one per seat
			var ks := OS.get_environment("GS_TRIPO").split(",")
			d.look.tripo = ks[s % ks.size()]
		d.carry = ["suitcase", "duffel", "basket", null][s] if s < 3 else null
		guests.append(gs.add_guest(d, s))
		guests[s].avoid = null
		guests[s].knock_at = 0.0 + s * 3.0
	var player: Node3D = get_tree().get_first_node_in_group("player")
	player.global_position = gs.to_global(Vector3(2, 0.3, 9.5))
	Engine.time_scale = 3.0
	await _wait(func(): return guests.all(func(g): return g.state == "knocking"))
	Engine.time_scale = 1.0
	await _snap("porch", Vector3(0.6, 1.6, 8.8), Vector3(2.4, 1.0, 4.4))
	await _snap("porch_close", Vector3(1.2, 1.5, 6.9), Vector3(2.2, 1.1, 4.4))
	Engine.time_scale = 3.0
	gs.act(guests[0])
	await _wait(func(): return guests.all(func(g): return g.state == "sitting"))
	Engine.time_scale = 1.0
	await get_tree().create_timer(1.0).timeout
	await _snap("room", Vector3(1.6, 1.9, 2.4), Vector3(-1.2, 0.9, 0.0))
	if OS.get_environment("GS_QUICK") != "":
		guests[0].bubble._vp.get_texture().get_image().save_png(dir.path_join("bubble0.png"))
		get_tree().quit()
		return
	await _snap("seat_armchair", Vector3(0.3, 1.45, -1.7), Vector3(1.37, 0.85, -0.91))
	await _snap("seat_cot", Vector3(-1.6, 1.5, 0.9), Vector3(-3.42, 0.8, -0.15))
	await _snap("seat_bench", Vector3(-0.1, 1.5, 1.2), Vector3(-1.3, 0.8, 2.5))
	await _snap("seat_table", Vector3(-1.0, 1.6, -0.6), Vector3(-2.75, 0.8, 0.95))
	for g in guests:   # kept waiting: a growl and a hand on the tummy
		g._rumble(100.0, 0.4)
	await get_tree().create_timer(0.9).timeout
	await _snap("growl_armchair", Vector3(0.3, 1.45, -1.7), Vector3(1.37, 0.85, -0.91))
	await _snap("growl_table", Vector3(-1.0, 1.6, -0.6), Vector3(-2.75, 0.8, 0.95))
	for g in guests:
		g.receive("soup", {"dish": "soup", "tier": "good", "ings": []})
	await get_tree().create_timer(2.5).timeout
	await _snap("eat_armchair", Vector3(0.3, 1.45, -1.7), Vector3(1.37, 0.85, -0.91))
	await _snap("eat_room", Vector3(1.6, 1.9, 2.4), Vector3(-1.2, 0.9, 0.0))
	if OS.get_environment("GS_EAT") != "":   # close-ups through a meal: spoon in the bowl, at the lips, the last tipped up
		var wide := OS.get_environment("GS_EAT") == "wide"   # far enough back to see the bowl tipped up at the lips
		for i in 40:
			await _snap("eatc_%02d" % i, Vector3(0.2, 1.5, -1.9) if wide else Vector3(0.75, 1.3, -1.45), Vector3(1.35, 1.05, -0.93))
			await get_tree().create_timer(0.55).timeout
		get_tree().quit()
		return
	for g in guests:
		g.receive("cocoa")
		for k in g.needs:
			g.need_done(k, true)
	Engine.time_scale = 3.0
	await _wait(func(): return guests[3].loft != null and guests[3].loft.ph == "climb" and guests[3].loft.k > 3.0, 200.0)
	Engine.time_scale = 1.0
	await _snap("ladder_climb", Vector3(0.0, 1.5, 1.4), Vector3(1.9, 1.2, -0.2))
	await _snap("ladder_climb_side", Vector3(1.6, 1.4, 1.9), Vector3(1.9, 1.2, -0.2))
	Engine.time_scale = 3.0
	await _wait(func(): return guests[3].loft != null and guests[3].loft.ph == "over" and guests[3].loft.k > 0.5, 200.0)
	Engine.time_scale = 1.0
	await _snap("ladder_over", Vector3(0.6, 2.4, 1.0), Vector3(2.7, 2.7, -0.3))
	Engine.time_scale = 3.0
	await _wait(func(): return guests.all(func(g): return g.state == "asleep" and (g.lying or g.seat != 1 or g.seat == 2 or g.seat == 0)), 300.0)
	await _wait(func(): return guests[1].lying and guests[3].in_loft, 120.0)
	Engine.time_scale = 1.0
	await get_tree().create_timer(1.0).timeout
	await _snap("sleep_cot", Vector3(-1.9, 1.5, 1.7), Vector3(-3.55, 0.5, 0.4))
	await _snap("sleep_cot_top", Vector3(-2.6, 2.4, 0.5), Vector3(-3.55, 0.45, 0.4))
	await _snap("sleep_loft", Vector3(0.7, 2.3, 1.3), Vector3(3.4, 2.7, -0.3))
	await _snap("sleep_loft_close", Vector3(2.2, 3.2, 1.0), Vector3(3.5, 2.6, -0.4))
	await _snap("sleep_chairs", Vector3(1.8, 1.8, 2.2), Vector3(-0.4, 0.8, 0.6))
	get_tree().quit()
