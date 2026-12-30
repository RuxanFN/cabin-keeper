extends Node
## Dev helper: `godot --path godot -- --inn --pond-shots <dir>` saves close-ups of the pond at night (the dock, the hole
## and its water, the lantern, the lit brazier, the cast line, the reel pad, the pail by the pantry), then quits.
## mountain_inn.gd adds it. Needs `dir` set before it enters the tree.

var dir := ""


func _ready() -> void:
	var inn: Node3D = get_parent().get_node("Inn")
	var pond: Pond = inn.get_node("Pond")
	var player: Node3D = get_parent().get_node("Player")
	GameState.n["day"] = 20.0
	GameState.n["time"] = 0.2 * GameState.NIGHT_LEN
	GameState.n["brazier"] = true
	GameState.g["hasRod"] = true
	GameState.g["ice"] = PondIce.HITS   # broken open
	GameState.g["fishBag"] = ["trout", "perch", "pike"]
	pond.ice.show_ice()
	pond.sync_pail()
	player.global_position = inn.to_global(Vector3(Pond.DOCK_X, 0.1, Pond.DOCK1 + 0.5))
	player.rotation.y = 0.0
	var f: Fishing = pond.fishing
	f.autopilot = false
	var tr := SnowTrails.inst
	while tr and not (tr._gather.is_empty() and tr._jobs.is_empty() and tr._task == -1):   # till the bank is in the ground map
		await get_tree().process_frame
	var shots: Node = load("res://tools/shots.gd").new()
	shots.dir = dir
	shots.shots = [
		["pond_overview.png", inn.to_global(Vector3(-5.5, 2.6, -3.2)), inn.to_global(Vector3(-0.5, 0.0, -9.4)), 1.5],
		["pond_dock.png", inn.to_global(Vector3(-1.05, 1.7, -5.2)), inn.to_global(Vector3(-1.05, 0.0, -8.8)), 2.0],
		["pond_hole.png", inn.to_global(Vector3(-1.6, 1.1, -7.5)), inn.to_global(Vector3(-1.05, 0.0, -8.85)), 2.5],
		["pond_hole_low.png", inn.to_global(Vector3(-1.05, 0.5, -7.3)), inn.to_global(Vector3(-0.6, 0.0, -9.3)), 3.0],
		["pond_lantern.png", inn.to_global(Vector3(-2.6, 1.6, -6.9)), inn.to_global(Vector3(-1.05, 1.5, -8.05)), 3.5],
		["pond_brazier.png", inn.to_global(Vector3(-0.9, 1.6, -4.9)), inn.to_global(Vector3(-2.25, 0.8, -6.7)), 4.0],
		["pond_fire.png", inn.to_global(Vector3(-1.5, 1.25, -5.75)), inn.to_global(Vector3(-2.25, 0.78, -6.7)), 4.2],
		["pond_rack.png", inn.to_global(Vector3(-2.4, 1.5, -5.3)), inn.to_global(Vector3(-0.1, 0.7, -6.05)), 4.5],
		["pond_ice.png", inn.to_global(Vector3(2.8, 1.7, -7.0)), inn.to_global(Vector3(-0.5, 0.0, -10.0)), 5.0],
		["pond_right.png", inn.to_global(Vector3(1.2, 1.7, -5.6)), inn.to_global(Vector3(2.6, 0.0, -10.6)), 5.6],
		["pond_left.png", inn.to_global(Vector3(-2.6, 1.7, -5.9)), inn.to_global(Vector3(-3.6, 0.1, -10.6)), 6.2],
		["pond_cast.png", inn.to_global(Vector3(-1.05, 1.6, -7.6)), inn.to_global(Vector3(-1.05, 0.0, -8.85)), 6.9],
		["pond_reel.png", inn.to_global(Vector3(-1.05, 1.6, -7.6)), inn.to_global(Vector3(-1.05, 0.0, -8.85)), 8.5],
		["pond_pail.png", inn.to_global(Vector3(-2.2, 1.2, -1.2)), inn.to_global(Vector3(-2.95, 0.2, -1.95)), 9.5],
	] + water(inn)
	get_parent().add_child(shots)
	get_tree().create_timer(5.5).timeout.connect(f.start)   # a cast, the bite, then the reel with the cursor on the fish
	get_tree().create_timer(6.6).timeout.connect(func(): f.bite_at = 0.1)
	get_tree().create_timer(7.3).timeout.connect(func():
		f.press()
		f.autopilot = true)


## The water alone, at a man's height on the dock and low over it: brazier out, brazier lit, dusk, dawn, noon.
func water(inn: Node3D) -> Array:
	var out := []
	var t := 11.0
	for v in [["out", 24.0, false], ["lit", 24.0, true], ["dusk", 18.9, false], ["dawn", 29.8, false], ["noon", 12.0, false]]:
		for c in [["down", Vector3(-1.05, 1.75, -7.75), Vector3(-1.05, 0.0, -8.9)], ["low", Vector3(-1.9, 0.75, -7.3), Vector3(-0.95, 0.0, -9.0)]]:
			out.append(["water_%s_%s.png" % [v[0], c[0]], inn.to_global(c[1]), inn.to_global(c[2]), t, func():
				NightClock.hold = v[1]
				GameState.n["brazier"] = v[2]
				await get_tree().create_timer(1.0).timeout])
			t += 2.5
	return out
