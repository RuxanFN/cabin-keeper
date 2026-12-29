class_name CrystalLook
extends Node3D
## The gems' look, and the ones that stand about the cabin. CrystalMine is built on it. The cabin and the hands ask here: naming CrystalMine
## loaded the whole mine, half a gigabyte, before the title (boot.gd).

const GEMS := preload("res://assets/models/mine_gems.glb")
const CRYSTAL := preload("res://shaders/crystal.gdshader")


static func crystal(col: Color, glow := 0.5) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CRYSTAL
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("glow", glow * (1.0 - 0.6 * col.get_luminance()))   # the pale ones blew out to white
	return m


## One of GemData.DECOR, standing on its own foot at the origin, lit from inside.
static func trinket(key: String) -> Node3D:
	var root := Node3D.new()
	var src := GEMS.instantiate()
	var put := func(k: String, at: Transform3D, m: Material) -> void:
		var g := src.get_node(k).duplicate() as MeshInstance3D
		g.transform = at
		if m:
			g.material_override = m
		root.add_child(g)
	var l := OmniLight3D.new()
	l.omni_range = 3.2
	l.light_energy = 0.4
	l.light_specular = 0.2
	l.position.y = 0.4
	match key:
		"Crystal_lamp":
			put.call("NightLampClay", Transform3D(), null)
			put.call("LampHeart", Transform3D(), crystal(Color("eab23c"), 0.45))
			l.light_color = Color(1.0, 0.76, 0.42)
		"Crystal_geode":
			var up := Transform3D(Basis(Vector3.RIGHT, -0.95).scaled(Vector3.ONE * 1.6), Vector3(0, 0.075, 0))   # leaning back on its round side, its hollow to the room
			put.call("HalfClay", up, null)
			put.call("GeodeHeart", up, crystal(Color("9a62d8"), 0.3))
			l.light_color = Color(0.78, 0.60, 1.0)
			l.light_energy = 0.2
		"Crystal_cluster":
			for j in 4:
				put.call("Vein1_%d" % j, Transform3D(Basis.from_scale(Vector3.ONE * 0.42), Vector3.ZERO), crystal(Color("3f86d0"), 0.22))
			l.light_color = Color(0.60, 0.82, 1.0)
	src.free()
	root.add_child(l)
	return root
