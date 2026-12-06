extends SceneTree
## Measures Godot's light, ambient and tonemap maths against three.js r160 (1.0), so the light conversions in sky.gd are
## exact rather than tuned by eye. Run: godot_console --path . --resolution 256x64 -s res://tools/render_calib.gd

var env := Environment.new()
var cam := Camera3D.new()
var root3d := Node3D.new()
var quads: Array[MeshInstance3D] = []


func _quad(x: float, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	m.mesh = q
	m.material_override = mat
	m.position = Vector3(x, 0, 0)
	root3d.add_child(m)
	return m


func _px(img: Image, i: int, n: int) -> Color:
	return img.get_pixel(int((i + 0.5) / n * img.get_width()), img.get_height() / 2)


func _shot() -> Image:
	for i in 8:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _init() -> void:
	root.add_child(root3d)
	var we := WorldEnvironment.new()
	we.environment = env
	root3d.add_child(we)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.BLACK
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.0
	cam.position = Vector3(1.5, 0, 5)
	root3d.add_child(cam)
	cam.make_current()
	_run.call_deferred()


func _run() -> void:
	# 1. tonemap: unshaded emitters of known linear value
	var vals := [0.02, 0.05, 0.1, 0.2, 0.4, 0.7, 1.0, 1.5, 2.5, 5.0, 10.0]
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode unshaded, fog_disabled; uniform float v; void fragment(){ ALBEDO = vec3(v); }"
	cam.size = 1.0
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = float(vals.size())
	cam.position = Vector3((vals.size() - 1) * 0.5, 0, 5)
	for i in vals.size():
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("v", vals[i])
		quads.append(_quad(i, m))
	for mode in [["linear", Environment.TONE_MAPPER_LINEAR, 1.0, 1.0], ["aces_e.8333_w16", Environment.TONE_MAPPER_ACES, 0.8333333, 16.0], ["aces_e.9_w1", Environment.TONE_MAPPER_ACES, 0.9, 1.0]]:
		env.tonemap_mode = mode[1]
		env.tonemap_exposure = mode[2]
		env.tonemap_white = mode[3]
		var img: Image = await _shot()
		var s := "%s:" % mode[0]
		for i in vals.size():
			var c := _px(img, i, vals.size())
			s += " %.4f>%.4f(three %.4f)" % [vals[i], c.r, _three_aces(vals[i] * 0.9).linear_to_srgb().r]
		print(s)
	for q in quads:
		q.queue_free()
	quads.clear()
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	# 2. a white-ish Lambert plane facing the camera, lit three ways
	var lam := StandardMaterial3D.new()
	lam.albedo_color = Color(0.5, 0.5, 0.5).linear_to_srgb()   # linear 0.5
	lam.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	lam.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	cam.size = 1.0
	cam.position = Vector3(0, 0, 5)
	var plane := _quad(0, lam)
	var dl := DirectionalLight3D.new()
	dl.light_energy = 0.5
	root3d.add_child(dl)   # default points down -Z: straight at the quad
	var img: Image = await _shot()
	print("directional E=0.5 albedo .5: lin %.4f  (E*a = %.4f, E*a/pi = %.4f)" % [img.get_pixel(128, 32).srgb_to_linear().r, 0.25, 0.25 / PI])
	dl.queue_free()
	var om := OmniLight3D.new()
	om.position = Vector3(0, 0, 2)
	om.light_energy = 0.5
	om.omni_range = 4.0
	om.omni_attenuation = 1.5
	root3d.add_child(om)
	img = await _shot()
	var d := 2.0
	var win: float = pow(clampf(1.0 - pow(d / 4.0, 4.0), 0.0, 1.0), 2.0)
	print("omni E=.5 d=2 r=4 decay1.5: lin %.4f  (E*a*fall = %.4f)" % [img.get_pixel(128, 32).srgb_to_linear().r, 0.5 * 0.5 * win / pow(d, 1.5)])
	om.queue_free()
	env.ambient_light_color = Color(0.5, 0.5, 0.5).linear_to_srgb()
	env.ambient_light_energy = 1.0
	img = await _shot()
	print("ambient lin .5 E1 albedo .5: lin %.4f  (.25 expected)" % img.get_pixel(128, 32).srgb_to_linear().r)
	lam.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	img = await _shot()
	print("ambient burley: lin %.4f" % img.get_pixel(128, 32).srgb_to_linear().r)
	# 3. three's HemisphereLight as Godot sky ambient: a sky shader whose radiance pass is sky colour above, ground below
	var hs := Shader.new()
	hs.code = "shader_type sky; void sky(){ COLOR = EYEDIR.y >= 0.0 ? vec3(0.8, 0.0, 0.0) : vec3(0.0, 0.0, 0.8); }"
	var sm := ShaderMaterial.new()
	sm.shader = hs
	var sky := Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.ambient_light_sky_contribution = 1.0
	for tilt in [-90.0, -45.0, 0.0, 45.0, 90.0]:   # quad normal from up (-90) to down (90)
		plane.rotation_degrees.x = tilt
		cam.position = Vector3(0, 0, 0) + plane.basis.z * 5.0
		cam.look_at(Vector3.ZERO, Vector3.UP if absf(tilt) < 80.0 else Vector3.FORWARD)
		img = await _shot()
		var c := img.get_pixel(128, 32).srgb_to_linear()
		var ny := -sin(deg_to_rad(tilt))
		print("hemi normal.y %.2f: r %.4f b %.4f  (three r %.4f b %.4f)" % [ny, c.r, c.b, 0.5 * 0.8 * (0.5 + 0.5 * ny), 0.5 * 0.8 * (0.5 - 0.5 * ny)])
	print("lambert override setting: ", ProjectSettings.get_setting("rendering/shading/overrides/force_lambert_over_burley", "MISSING"))
	quit()


## three.js r160 ACESFilmicToneMapping (exposure already applied to x), then saturate.
static func _three_aces(x: float) -> Color:
	var v := Vector3(x, x, x) / 0.6
	var i0 := Vector3(0.59719, 0.07600, 0.02840)
	var i1 := Vector3(0.35458, 0.90834, 0.13383)
	var i2 := Vector3(0.04823, 0.01566, 0.83777)
	var a := Vector3(i0.x * v.x + i1.x * v.y + i2.x * v.z, i0.y * v.x + i1.y * v.y + i2.y * v.z, i0.z * v.x + i1.z * v.y + i2.z * v.z)
	var f := func(c: float) -> float: return (c * (c + 0.0245786) - 0.000090537) / (c * (0.983729 * c + 0.4329510) + 0.238081)
	a = Vector3(f.call(a.x), f.call(a.y), f.call(a.z))
	var o0 := Vector3(1.60475, -0.10208, -0.00327)
	var o1 := Vector3(-0.53108, 1.10813, -0.07276)
	var o2 := Vector3(-0.07367, -0.00605, 1.07602)
	return Color(clampf(o0.x * a.x + o1.x * a.y + o2.x * a.z, 0, 1), clampf(o0.y * a.x + o1.y * a.y + o2.y * a.z, 0, 1), clampf(o0.z * a.x + o1.z * a.y + o2.z * a.z, 0, 1))
