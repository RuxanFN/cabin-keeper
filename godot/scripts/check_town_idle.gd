class_name CheckTownIdle
## Town people stood about (town_idle.gd) and the shops' Open signs (shop.gd), part of `-- --inn --check`: nobody's arms go the long way round
## or their hands behind them, whatever they do next, and every sign lies on its door, shut and open.

const AFTER := ["browse", "point", "browse", "look", "cold", "browse", "hug", "look", "watch", "browse", "stamp", "cold", "hug", "cold", "look",
	"talk", "listen", "laugh", "hug", "listen", "point", "hug", "talk", "walk", "look"]
const DT := 1.0 / 60.0
const SLACK := 3.0      ## rad an upper arm may turn beyond the straight way (rubbing and talking hands move a little all along)
const BEHIND := -0.12   ## m: how far behind its shoulder a hand may be
const OFF := 0.006      ## m between a sign's back and the door


static func run(life: TownLife, player: Node3D) -> String:
	return "; ".join([hands(life), await signs(life, player)].filter(func(w): return w != ""))


static func hands(under: Node) -> String:
	var bad := []
	seed(1)   # the same look about and timing each run
	var looks := TownFolk.OUTFITS + TownFolk.everyone().map(func(f): return f.look)
	for look in looks:
		var g := Guest.come({"look": look, "key": "idler", "name": ""}, under)
		g.remove_from_group("guests")
		g.process_mode = Node.PROCESS_MODE_DISABLED   # its frames are played here
		g.stand_still()
		var s := TownIdle.fresh()
		for d in AFTER:
			var from := [g.arms[0].quaternion, g.arms[1].quaternion]
			var last: Array = from.duplicate()
			var turned := [0.0, 0.0]
			var back := 0.0
			for _k in 120:
				if d == "walk":
					g.gait({}, DT, 0.9)
				else:
					s.merge({"do": d, "left": 99.0}, true)
				TownIdle.tick(g, s, DT, "walk" if d == "walk" else "stand", null)
				g.clear_hands()
				g.smooth_arms(DT)
				for i in 2:
					var q: Quaternion = g.arms[i].quaternion
					turned[i] += last[i].angle_to(q)
					last[i] = q
					if d != "walk":
						back = minf(back, g.torso.to_local(g.elbows[i].to_global(g.hand_offs[i])).z - g.arms[i].position.z)
			var over := maxf(turned[0] - from[0].angle_to(last[0]), turned[1] - from[1].angle_to(last[1]))
			if d != "walk" and (over > SLACK or back < BEHIND):
				bad.append("%s to %s: %.1f rad round, %.2f m behind" % [look.tripo, d, over, back])
		g.free()
	randomize()
	return "" if bad.is_empty() else "town idle: %d of %d moves swing an arm about: %s" % [bad.size(), looks.size() * AFTER.size(), ", ".join(bad.slice(0, 12))]


## How far `door` stands out (m, hinge space, along `out`) over the sign's board hung at `at`.
static func face(door: Node3D, at: Vector3, out: Vector3) -> float:
	var best := -INF
	for m: MeshInstance3D in door.find_children("NoColDoor*", "MeshInstance3D", true, false):
		var inv := Hands._rel(m, door).affine_inverse()
		var tris := m.mesh.generate_triangle_mesh()
		for x in range(-17, 18, 2):
			for y in range(0, 23, 2):
				var hit := tris.intersect_ray(inv * (at + Vector3(x * 0.01, -y * 0.01, 0) + out), inv.basis * -out)
				if hit:
					best = maxf(best, (inv.affine_inverse() * hit.position).dot(out))
	return best


static func signs(life: TownLife, player: Node3D) -> String:
	var tree := player.get_tree()
	var bad := []
	var n := 0
	NightClock.hold = 16.0
	for _k in 60:   # every board turned to Open
		await tree.physics_frame
	for shop in life.get_parent().get_children().filter(func(c): return c.get("sign") is Node3D):
		n += 1
		var hinge: Node3D = shop.door.hinge
		var hang: Node3D = shop.sign.get_parent()
		var out := hang.basis.z.normalized()
		var gap: float = hang.position.dot(out) - shop.SIGN_BACK - face(hinge, hang.position, out)
		if absf(gap) > OFF:
			bad.append("%s %.3f m off its door" % [shop.kind, gap])
		var home: Transform3D = hinge.global_transform.affine_inverse() * shop.sign.global_transform
		shop.door.keeper_open = true
		for _k in 200:
			await tree.physics_frame
			if shop.door.is_open():
				break
		if not shop.door.is_open():
			bad.append("%s's door never opened" % shop.kind)
		var slid: float = home.origin.distance_to(hinge.global_transform.affine_inverse() * shop.sign.global_position)
		if slid > 0.002:   # world positions this far out are rounded to a fraction of a millimetre
			bad.append("%s's sign slides %.3f m on its door" % [shop.kind, slid])
		shop.door.keeper_open = false
	NightClock.hold = -1.0
	if n < 16:
		bad.append("only %d signs" % n)
	return "" if bad.is_empty() else "shop signs: " + ", ".join(bad)
