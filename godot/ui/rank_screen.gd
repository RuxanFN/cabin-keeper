class_name RankScreen
extends CanvasLayer
## The cabin has a new name (Rank): shown before the ledger, once for each. The bar fills guest by guest, the name lands, what the yard has
## earned drops into the picture piece by piece, then the three rewards. A press hurries to the end, the next goes on. Everything is drawn on one
## Control (`Stage`) from the clock `t`, in art pixels of a 640 x 360 page in the middle of the window.

signal arrived   ## the name is up: the real yard changes now, behind the page
signal done

const PAGE := Vector2(640, 360)
const PIC := Vector2(128, 68)          ## the picture on the page, 384 x 176
const FILL := 0.34                     ## s a guest takes in the bar
const LAND := [0.8, 1.25, 1.8]         ## s after the name: when each piece drops in
const STARS := 2.45                    ## then the eight stars, the new one a moment later
const PRIZES := 3.1                    ## then the rewards
const EACH := 0.42
const END := 4.9
## where each rank's pieces are in the picture, and the middle of the part shown on its reward
const PIECES := {1: [[Vector2(150, 100)], [Vector2(112, 140)], [Vector2(180, 168)]], 2: [[Vector2(205, 126)], [Vector2(171, 118)], [Vector2(150, 128)]],
	3: [[Vector2(100, 88)], [Vector2(178, 94)], [Vector2(166, 138)]], 4: [[Vector2(127, 133)], [Vector2(202, 140)], [Vector2(36, 115)]],
	5: [[Vector2(14, 148)], [Vector2(112, 164)], [Vector2(70, 130)]], 6: [[Vector2(182, 118)], [Vector2(285, 122)], [Vector2(316, 100)]],
	7: [[Vector2(236, 155)], [Vector2(262, 52), Vector2(120, 84)], [Vector2(162, 54)]]}
const SHOW := {3: Vector2(166, 134), 4: Vector2(35, 118), 5: Vector2(70, 116), 6: Vector2(312, 106), 7: Vector2(162, 56)}
const CONFETTI := ["#FFD36B", "#FF8F7A", "#9FE6C0", "#9FD0FF", "#FFF1DC", "#F2A766"]

var t := 0.0
var up := 0              ## the rank shown
var left: Array = []     ## the ones after it
var go: MenuBtn
var _stage: Stage
var _faces: NbPortraits
var _tally := {}
var _from := 0           ## guests fed when the bar starts
var _named := 0.0        ## when the name lands
var _beats: Array = []   ## [time, what to do] still to come


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = PixelUi.theme()
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			press())
	add_child(root)
	root.add_child(UiStyle.veil())
	var dark := ColorRect.new()
	dark.color = Color(0.06, 0.03, 0.07, 0.55)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dark)
	_stage = Stage.new()
	_stage.s = self
	root.add_child(_stage)
	go = MenuBtn.main("Continue")
	go.pressed.connect(press)
	root.add_child(go)
	_faces = NbPortraits.new()
	add_child(_faces)
	set_process(false)


## `tally`: MorningTally.run's, with the new ranks in `ups`.
func show_ups(tally: Dictionary) -> void:
	_tally = tally
	left = tally.ups.duplicate()
	visible = true
	GameState.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_process(true)
	_next()


func _next() -> void:
	up = left.pop_front()
	_from = clampi(int(_tally.rank.fed) - int(_tally.rank.served), Rank.LIST[up - 1].need, Rank.LIST[up].need - 1)
	t = 0.0
	go.visible = false
	go.release_focus()
	_stage.open()
	var n := steps()
	_named = 0.35 + n * FILL + 0.55
	_beats = []
	for i in n:
		_beats.append([0.35 + i * FILL, _play.bind("rank_fill", 1.0 + i * 0.12)])
	_beats.append([_named, _arrive])
	for at in LAND:
		_beats.append([_named + at, _play.bind("rank_land", randf_range(0.97, 1.04))])
	for i in 3:
		_beats.append([_named + PRIZES + i * EACH, _play.bind("rank_prize", 1.0 + i * 0.12)])
	_beats.append([_named + PRIZES + EACH + 0.15, _play.bind("coins_big", 1.0)])
	_beats.append([_named + END, _ready_to_go])
	_look()   # asked for now, drawn in four seconds


## How many guests the bar fills by: what the night brought, six at most.
func steps() -> int:
	return clampi(int(Rank.LIST[up].need) - _from, 1, 6)


func coins_before() -> int:
	var c: int = _tally.coins - Rank.LIST[up].coins
	for r in left:
		c -= Rank.LIST[r].coins
	return c


func _play(sound: String, pitch: float) -> void:
	Sfx.play(sound, null, 1.0, pitch)


func _arrive() -> void:
	_play("rank_up", 1.0)
	arrived.emit()


func _ready_to_go() -> void:
	go.visible = true
	_place()
	go.grab_focus()


## The new guest's portrait, null till it is drawn.
func _look() -> Texture2D:
	var key: String = Rank.LIST[up].guest
	for u in preload("res://data/quests_data.gd").UNIQUES:
		if u.key == key:
			return _faces.get_tex("look%d" % u.look.hash(), "person", {"key": key, "name": u.name, "look": u.look})
	return null


func _process(dt: float) -> void:
	t += minf(dt, 0.1)
	while not _beats.is_empty() and _beats[0][0] <= t:
		(_beats.pop_front()[1] as Callable).call()
	if go.visible:
		_place()
	_stage.queue_redraw()


func _place() -> void:
	var k := PixelUi.px()
	go.size = go.get_combined_minimum_size()
	go.position = _stage.origin() + Vector2((PAGE.x * k - go.size.x) / 2.0, 326 * k)
	go.position = (go.position / k).round() * k


## On: to the end of this name first, then to the next one or out.
func press() -> void:
	if not visible:
		return
	if t < _named + END:
		var named := t < _named
		_beats.clear()
		if named:
			_arrive()
		t = _named + END
		_ready_to_go()
	elif left.is_empty():
		visible = false
		set_process(false)
		GameState.ui_open = false
		_stage.shut()
		done.emit()
	else:
		_next()


func _input(e: InputEvent) -> void:
	if visible and not go.visible and e.is_pressed() and not e.is_echo() and (e.is_action("ui_accept") or e.is_action("interact") or e.is_action("ui_cancel")):
		get_viewport().set_input_as_handled()
		press()
	elif visible and e.is_action("ui_cancel"):
		get_viewport().set_input_as_handled()   # the pause menu stays shut


class Stage extends Control:
	var s: RankScreen
	var _old: Texture2D
	var _new: Texture2D
	var _name_old: Texture2D
	var _name_new: Texture2D
	var _ask: Texture2D
	var _tile: Texture2D   ## the yard's reward close up, where the picture shows it too small
	var _names_px := 0
	var _bits: Array = []   ## the confetti: [side, across, up, colour, shape]

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		set_anchors_preset(PRESET_FULL_RECT)
		var r := RandomNumberGenerator.new()
		r.seed = 3
		for i in 150:
			_bits.append([1.0 if i % 2 else -1.0, r.randf(), r.randf_range(-1.0, -0.2), Color(CONFETTI[i % 6]), i % 3])

	func open() -> void:
		_old = RankPic.sheet(s.up - 1)
		_new = RankPic.sheet(s.up)
		_tile = load("res://assets/ui/rank/tile_%d.png" % s.up) if s.up <= 2 else null
		_names_px = 0
		if not s.left.is_empty():
			RankPic.ahead([s.up + 1])

	func shut() -> void:   # 8 MB each
		_old = null
		_new = null

	## The page's corner in the window, on the art grid.
	func origin() -> Vector2:
		var k := PixelUi.px()
		return ((size / k - PAGE) / 2.0).floor() * k

	func _names() -> void:
		_names_px = PixelUi.px()
		_name_old = PixelUi.big_letters(Rank.LIST[s.up - 1].name, PixelUi.CREAM, PixelUi.CREAM_HI, PixelUi.EDGE)
		_name_new = PixelUi.big_letters(Rank.LIST[s.up].name, PixelUi.GOLD, PixelUi.GOLD_HI, PixelUi.EDGE)
		_ask = PixelUi.big_letters("?", PixelUi.GOLD, PixelUi.GOLD_HI, PixelUi.EDGE)

	func _box(x: float, y: float, w: float, h: float, c: Color) -> void:
		var k := PixelUi.px()
		draw_rect(Rect2((Vector2(x, y).floor()) * k, Vector2(w, h).floor() * k), c)

	## A box with its corners cut round by `r`, its first and last rows their own colours.
	func _round(x: int, y: int, w: int, h: int, r: int, c: Color, hi := Color.TRANSPARENT, lo := Color.TRANSPARENT) -> void:
		for j in r:
			var cut := r - floori(sqrt(r * r - (r - j - 0.5) * (r - j - 0.5)) + 0.5)
			_box(x + cut, y + j, w - cut * 2, 1, hi if j == 0 and hi.a > 0.0 else c)
			_box(x + cut, y + h - 1 - j, w - cut * 2, 1, lo if j == 0 and lo.a > 0.0 else c)
		_box(x, y + r, w, h - r * 2, c)

	func _tex(tex: Texture2D, mid: Vector2, zoom := 1.0, tint := Color.WHITE) -> void:
		var k := PixelUi.px()
		var sz := tex.get_size() * zoom
		draw_texture_rect(tex, Rect2(((mid * k - sz / 2.0) / k).round() * k, sz), false, tint)

	## Words with a dark edge, `y` their baseline; a step smaller where larger text would not fit in `room`. `al`: 0 left, 1 middle, 2 right.
	func _words(x: float, y: float, text: String, c: Color, room: float, al := 0) -> void:
		var k := PixelUi.px()
		var f := PixelUi.pixel_font()
		var tp := PixelUi.text_px()
		while tp > k and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8 * tp).x > room * k:
			tp -= 1
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8 * tp).x
		var at := (Vector2(x * k - w * al / 2.0, y * k) / k).round() * k
		for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(0, 2), Vector2(-1, 1), Vector2(1, 1)]:
			draw_string(f, at + d * k, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8 * tp, PixelUi.EDGE)
		draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8 * tp, c)

	## Sparks flying out from `at`, `a` 0..1.
	func _burst(at: Vector2, a: float, far := 40.0, n := 12) -> void:
		if a < 0.0 or a >= 1.0:
			return
		var z := 3 if a < 0.4 else 2 if a < 0.75 else 1
		for i in n:
			var way := Vector2.from_angle(i * TAU / n)
			var p := at + way * (8.0 + far * (1.0 - (1.0 - a) * (1.0 - a)))
			_box(p.x - z / 2, p.y - z / 2, z, z, Color(["#FFF6D0", "#FFD36B", "#F2A766"][i % 3]))

	func _draw() -> void:
		if _new == null:
			return
		if _names_px != PixelUi.px():
			_names()
		var k := PixelUi.px()
		var t := s.t
		var a := t - s._named   # since the name
		var is_up := a >= 0.0
		var shake := Vector2.ZERO
		if not is_up and a > -0.5:   # it trembles, more and more
			shake = Vector2((1 if int(t * 24) % 2 else -1) * ceilf((a + 0.5) * 5.0), 0)
		draw_set_transform(origin())
		if is_up:
			_rays(a)
		_picture(a, shake)
		_title(a, shake)
		if is_up:
			_stars(a)
			_prizes(a)
			_confetti(a)
		else:
			_bar(t, shake)
		if absf(a) < 0.3:   # one soft flash as it lands
			draw_set_transform(Vector2.ZERO)
			draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.93, 0.72, 0.85 * (1.0 - absf(a) / 0.3)))

	func _rays(a: float) -> void:
		var k := PixelUi.px()
		var mid := Vector2(320, 156) * k
		var far := size.length()
		var c := Color(1.0, 0.8, 0.43, 0.16 * minf(1.0, a * 4.0))
		for i in 14:
			var way := i * TAU / 14.0 + s.t * 0.22
			draw_colored_polygon(PackedVector2Array([mid, mid + Vector2.from_angle(way - TAU / 56.0) * far, mid + Vector2.from_angle(way + TAU / 56.0) * far]), c)

	func _picture(a: float, shake: Vector2) -> void:
		var k := PixelUi.px()
		var at := PIC + shake
		for l in LAND:   # the picture gives as something lands in it
			if a >= l and a < l + 0.1:
				at.y += 3
			elif a >= l + 0.1 and a < l + 0.18:
				at.y -= 1
		at = at.round()
		var x := int(at.x)
		var y := int(at.y)
		_round(x - 8, y - 8, 400, 192, 6, PixelUi.EDGE)
		if a >= 0.0:
			_round(x - 7, y - 7, 398, 190, 5, PixelUi.GOLD, PixelUi.GOLD_HI, Color("#A86F38"))
		else:
			_round(x - 7, y - 7, 398, 190, 5, Color("#8A4E32"), Color("#B97A4A"), Color("#46241A"))
		_round(x - 3, y - 3, 390, 182, 2, Color("#3A1E14"))
		var src := RankPic.frame_at(s.t)
		var all: bool = a >= LAND[-1] + 0.45
		draw_texture_rect_region(_new if all else _old, Rect2(at * k, RankPic.SIZE * k), src)
		if a >= LAND[0] and not all:
			var spots: Array = PIECES[s.up]
			for i in 3:
				var since: float = a - LAND[i]
				if since < 0.0:
					continue
				var r := 44.0 * (1.0 - pow(1.0 - clampf(since / 0.35, 0.0, 1.0), 3.0))
				if i == 2 and since > 0.25:   # the last one opens up into the whole picture
					r = lerpf(44.0, 400.0, (since - 0.25) / 0.2)
				for p: Vector2 in spots[i]:
					for row in range(maxi(0, ceili(p.y - r)), mini(176, floori(p.y + r) + 1)):
						var half := sqrt(maxf(0.0, r * r - (row - p.y) * (row - p.y)))
						var x0 := maxf(0.0, roundf(p.x - half))
						var x1 := minf(384.0, roundf(p.x + half))
						if x1 > x0:
							draw_texture_rect_region(_new, Rect2((at + Vector2(x0, row)) * k, Vector2(x1 - x0, 1) * k), Rect2(src.position + Vector2(x0, row), Vector2(x1 - x0, 1)))
		for i in 3:
			for p: Vector2 in PIECES[s.up][i]:
				_burst(at + p, (a - LAND[i]) / 0.45)

	func _title(a: float, shake: Vector2) -> void:
		if a < 0.0:
			_tex(_name_old, Vector2(320, 38) + shake, 1.0)
			return
		var fits := minf(2.0, (size.x / PixelUi.px() - 16.0) * PixelUi.px() / _name_new.get_width())
		var zoom := 2.0 if fits >= 2.0 else 1.0
		if a < 0.14:   # it lands from above its size
			zoom = minf(zoom * lerpf(1.5, 1.0, a / 0.14), fits)
		_tex(_name_new, Vector2(320, 33) + shake, zoom)

	func _bar(t: float, shake: Vector2) -> void:
		var k := PixelUi.px()
		var n := s.steps()
		var from: float = Rank.LIST[s.up - 1].need
		var to: float = Rank.LIST[s.up].need
		var was := (s._from - from) / (to - from)
		var got := clampi(floori((t - 0.35) / FILL) + 1, 0, n)
		var hot := got > 0 and (got == n or fmod(t - 0.35, FILL) < 0.1)
		var at := (Vector2(170, 274) + shake).round()
		_round(int(at.x) - 2, int(at.y) - 2, 304, 18, 5, PixelUi.EDGE)
		RankPic.bar(self, at * k, 300, was, lerpf(was, 1.0, float(got) / n), hot)
		_words(320, 306, "Next: " + Rank.LIST[s.up].name, PixelUi.TEXT, 600, 1)
		for i in n:
			var since := (t - 0.35 - i * FILL) / 0.55
			if since >= 0.0 and since < 1.0:
				_words(at.x + 298 * lerpf(was, 1.0, float(i + 1) / n), at.y - 2 - since * 18.0, "+1 guest", PixelUi.GOLD_HI, 200, 1)

	func _stars(a: float) -> void:
		if a < STARS:
			return
		_round(208, 241, 224, 24, 6, PixelUi.EDGE)
		_round(209, 242, 222, 22, 5, Color("#5A3222"), Color("#8A4E32"))
		var star := PixelUi.icon("star")
		for i in 8:
			var mid := Vector2(229 + i * 26, 253)
			var since := a - STARS - 0.25
			if i < s.up or i == s.up and since >= 0.0:
				_tex(star, mid, 2.0 * (lerpf(2.0, 1.0, clampf(since / 0.12, 0.0, 1.0)) if i == s.up else 1.0))
			else:
				_tex(star, mid, 2.0, Color(1, 1, 1, 0.2))
			if i == s.up:
				_burst(mid, since / 0.4, 30.0, 10)

	func _prizes(a: float) -> void:
		var k := PixelUi.px()
		var r: Dictionary = Rank.LIST[s.up]
		var pay := clampf((a - PRIZES - EACH - 0.2) / 0.8, 0.0, 1.0)
		for i in 3:
			var since := a - PRIZES - i * EACH
			if since < 0.0:
				continue
			var x := 84 + i * 160
			var y := 273 + (roundi(7.0 * (1.0 - since / 0.08)) if since < 0.08 else -2 if since < 0.14 else 0)
			var hot := since < 0.12
			_round(x - 1, y - 1, 154, 46, 4, PixelUi.EDGE)
			_round(x, y, 152, 44, 3, PixelUi.GOLD_HI if hot else Color("#5A3222"), Color("#8A4E32"), Color("#3A1E14"))
			if hot:
				continue
			_box(x + 4, y + 4, 52, 36, PixelUi.EDGE)
			var pic := Rect2(Vector2(x + 5, y + 5) * k, Vector2(50, 34) * k)
			var head := ""
			var sub := ""
			if i == 0:
				if _tile:
					draw_texture_rect(_tile, pic, false)
				else:
					draw_texture_rect_region(_new, pic, Rect2(RankPic.frame_at(s.t).position + (SHOW[s.up] - Vector2(25, 17)).clamp(Vector2.ZERO, Vector2(334, 142)), Vector2(50, 34)))
				head = r.yard
				sub = r.sub
			elif i == 1:
				draw_rect(pic, Color("#3A1E14"))
				for d in [Vector2(21, 27), Vector2(39, 27), Vector2(30, 17)]:
					_tex(PixelUi.icon("coin"), Vector2(x, y) + d)
				head = "+%d coins" % roundi(r.coins * pay)
				sub = "For you"
			else:
				draw_rect(pic, Color("#8A5A3C"))
				var who := s._look()
				if who:   # only their shape: who they are shows when they knock
					var w := who.get_width() * 0.74
					draw_texture_rect_region(who, pic, Rect2(who.get_width() * 0.13, 0, w, w * 34.0 / 50.0), Color(0.12, 0.07, 0.09))
				_tex(_ask, Vector2(x + 30, y + 23))
				head = "New guest"
				sub = "May visit now"
			_words(x + 62, y + 19, head, PixelUi.GOLD_HI, 88)
			_words(x + 62, y + 34, sub, PixelUi.TEXT_SOFT, 88)
			_burst(Vector2(x + 30, y + 22), since / 0.4, 36.0, 10)
		if a >= PRIZES + EACH:   # into the purse, in the page's corner
			var have := str(s.coins_before() + roundi(r.coins * pay))
			var sum := PixelUi.letters(have, true, true)
			_tex(sum, Vector2(598 - sum.get_width() / k, 342), 2.0)
			_tex(PixelUi.icon("coin"), Vector2(610, 342))
			for i in 16:
				var f := (a - PRIZES - EACH - 0.2 - i * 0.045) / 0.5
				if f >= 0.0 and f < 1.0:
					_tex(PixelUi.icon("coin"), Vector2(274, 295).lerp(Vector2(610, 342), f * f) - Vector2(0, 60.0 * sin(f * PI)))

	func _confetti(a: float) -> void:
		var f := a * 20.0   # thrown in from both sides, then it falls
		for b in _bits:
			var x: float = 320.0 - b[0] * 330.0 + b[0] * (b[1] * 0.85 + 0.25) * f * 16.0 / (1.0 + f * 0.03) + 2.0 * sin(s.t * 6.0 + b[1] * 9.0)
			var y: float = 330.0 + (b[2] * 0.8 - 0.3) * f * 19.0 + 0.34 * f * f
			if y < size.y / PixelUi.px():
				var shape: Vector2 = [Vector2(4, 2), Vector2(2, 4), Vector2(3, 3)][(b[4] + int(s.t * 7.0)) % 3]
				_box(x, y, shape.x, shape.y, b[3])
