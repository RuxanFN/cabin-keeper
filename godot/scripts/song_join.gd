class_name SongJoin
extends Node
## Plays an MP3 from the middle without holding the game up. Godot's own play(from) decodes everything before that point on the main
## thread: 60 ms a minute of song, so the diner's jukebox froze the drive into town for up to 150 ms and every station change by 90.
## Here a Job cuts the file at the frame in question, and the rest plays from its start a few frames later.
## Child of the player it plays through (car_radio.gd, jukebox.gd).

const NEAR := 1.0     ## s: this far in, play(from) costs a millisecond

var track := ""       ## the song playing, or about to
var from := 0.0       ## where in the song the player's stream starts: add its get_playback_position()
var _job := -1
var _made: Array = [] ## the cut stream, from the job
var _again := false   ## tuned on while the job ran


func play(song: AudioStream, path: String, at: float) -> void:
	track = path
	from = 0.0
	_next = []
	if at < NEAR or not song is AudioStreamMP3:
		_again = _job >= 0
		get_parent().stream = song
		get_parent().play(at)
		return
	get_parent().stop()
	from = at
	if _job >= 0:
		_again = true
		_next = [song, at]
		return
	_start(song, at)


var _next: Array = []   ## [song, second] once the job is free


func stop() -> void:
	track = ""
	_next = []
	_again = _job >= 0
	get_parent().stop()


func _start(song: AudioStreamMP3, at: float) -> void:
	_again = false
	_made = []
	var data := song.data   # shared until written to: no copy
	_job = Job.start(func(): _made.append(cut(data, at)))
	if Job.done(_job):
		_take()


func _process(_dt: float) -> void:
	if _job >= 0 and Job.done(_job):
		_take()


func _take() -> void:
	Job.finish(_job)
	_job = -1
	if _again:
		_again = false
		if not _next.is_empty():
			var n := _next
			_next = []
			_start(n[0], n[1])
		return
	get_parent().stream = _made[0]
	get_parent().play()


func _exit_tree() -> void:
	if _job >= 0:
		Job.finish(_job)
		_job = -1


const RATES := [44100, 48000, 32000]
const KBPS := [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320]
const KBPS_2 := [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160]   ## MPEG 2 and 2.5

## `data` (MPEG layer 3) from the frame at `at` seconds on.
static func cut(data: PackedByteArray, at: float) -> AudioStreamMP3:
	var i := 0
	var size := data.size()
	if size > 10 and data[0] == 0x49 and data[1] == 0x44 and data[2] == 0x33:   # an ID3 tag
		i = 10 + (data[6] << 21 | data[7] << 14 | data[8] << 7 | data[9])
	var t := 0.0
	while i < size - 4 and t < at:
		var b1 := data[i + 1]
		var b2 := data[i + 2]
		var kb := b2 >> 4
		var sr := (b2 >> 2) & 3
		if data[i] != 0xFF or b1 & 0xE6 != 0xE2 or kb == 0 or kb == 15 or sr == 3:
			i += 1
			continue
		var v := (b1 >> 3) & 3   # 3 MPEG 1, 2 MPEG 2, 0 MPEG 2.5
		var hz: int = RATES[sr] >> (0 if v == 3 else 1 if v == 2 else 2)
		i += (144000 if v == 3 else 72000) * (KBPS if v == 3 else KBPS_2)[kb] / hz + ((b2 >> 1) & 1)
		t += (1152.0 if v == 3 else 576.0) / hz
	var out := AudioStreamMP3.new()
	out.data = data.slice(mini(i, size - 4)) if i < size - 2000 else data
	return out
