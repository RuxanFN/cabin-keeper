class_name SleepZ
extends Sprite3D
## 1.0 spawnZ/updateZ: a soft cream "z" with a dark brown rim that drifts up and sideways with a little sway, grows, fades in
## fast and out slowly over 2.8 s. The texture is 1.0's own zTex (bold Nunito 46px, stroke 8 #33241F, fill #FFF6E8 on a 64px
## canvas), drawn by 1.0's canvas code at 4x into assets/sleep_z.png. Biscuit's are .65 the size of a guest's.
## (A Label3D with an outline drew no rim, so this is a sprite like 1.0's.)

const LIFE := 2.8
const TEX := preload("res://assets/sleep_z.png")
var _o := Vector3.ZERO
var _size := 1.0
var _life := 0.0


static func spawn(parent: Node, world_pos: Vector3, size := 1.0) -> SleepZ:
	var z := SleepZ.new()
	z._size = size
	z.top_level = true
	parent.add_child(z)
	z._o = world_pos
	z._step(0.0)
	return z


func _ready() -> void:
	texture = TEX
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	shaded = false
	transparent = true
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(dt: float) -> void:
	_step(dt)


func _step(dt: float) -> void:
	_life += dt
	var k := _life / LIFE
	if k >= 1.0:
		queue_free()
		return
	global_position = _o + Vector3(sin(_life * 2.2) * 0.06 + _life * 0.06, _life * 0.22, 0.0)
	pixel_size = (0.08 + k * 0.13) * _size / 256.0   # 1.0: the sprite is sc world units across
	modulate.a = minf(1.0, k * 5.0) * (1.0 - k)
