class_name BuskerSongs
## What the old man in the bandstand plays (town_busker.gd). Old tunes nobody owns, and two of his own. `bar` beats to a bar at `bpm`, one
## entry of `chords` a bar ("Am/E": half a bar each), and the tune as note:beats, C4 the middle one; `up` moves the tune by semitones
## (the chords are named as they sound). `sums` in check_busker.gd: every tune lasts as long as its chords.
## `notes` works out the picking: the bass on the beat, the inner strings after it, the tune on top, each on a string and a fret.

const ALL := [
	{"name": "Greensleeves", "bar": 6, "bpm": 176, "up": -5, "pickup": 1,
		"chords": ["Em", "D", "Em", "B7", "Em", "D", "Em/B7", "Em", "G", "D", "Em", "B7", "G", "D", "Em/B7", "Em"],
		"tune": "A4:1 C5:2 D5:1 E5:1.5 F5:.5 E5:1 D5:2 B4:1 G4:1.5 A4:.5 B4:1 C5:2 A4:1 A4:1.5 G#4:.5 A4:1 B4:2 G#4:1 E4:2 A4:1 C5:2 D5:1 E5:1.5 F5:.5 E5:1 D5:2 B4:1 G4:1.5 A4:.5 B4:1 C5:1.5 B4:.5 A4:1 G#4:1.5 F#4:.5 G#4:1 A4:6 G5:3 G5:1.5 F#5:.5 E5:1 D5:2 B4:1 G4:1.5 A4:.5 B4:1 C5:2 A4:1 A4:1.5 G#4:.5 A4:1 B4:2 G#4:1 E4:3 G5:3 G5:1.5 F#5:.5 E5:1 D5:2 B4:1 G4:1.5 A4:.5 B4:1 C5:1.5 B4:.5 A4:1 G#4:1.5 F#4:.5 G#4:1 A4:6"},
	{"name": "Amazing Grace", "bar": 3, "bpm": 84, "up": 0, "pickup": 1,
		"chords": ["G", "G7", "C", "G", "G", "Em", "D", "D7", "G", "G7", "C", "G", "Em", "D7", "G", "G"],
		"tune": "D4:1 G4:2 B4:.5 G4:.5 B4:2 A4:1 G4:2 E4:1 D4:2 D4:1 G4:2 B4:.5 G4:.5 B4:2 A4:1 D5:5 B4:1 D5:2 B4:.5 G4:.5 B4:2 A4:1 G4:2 E4:1 D4:2 D4:1 G4:2 B4:.5 G4:.5 B4:2 A4:1 G4:6"},
	{"name": "Auld Lang Syne", "bar": 4, "bpm": 92, "up": -5, "pickup": 1,
		"chords": ["D", "A7", "D", "G", "D", "A7", "G/A7", "D", "D", "A7", "D", "G", "D", "A7", "G/A7", "D"],
		"tune": "D4:1 G4:1.5 G4:.5 G4:1 B4:1 A4:1.5 G4:.5 A4:1 B4:1 G4:1.5 G4:.5 B4:1 D5:1 E5:3 E5:1 D5:1.5 B4:.5 B4:1 G4:1 A4:1.5 G4:.5 A4:1 B4:1 G4:1.5 E4:.5 E4:1 D4:1 G4:3 E5:1 D5:1.5 B4:.5 B4:1 G4:1 A4:1.5 G4:.5 A4:1 E5:1 D5:1.5 B4:.5 B4:1 D5:1 E5:3 E5:1 D5:1.5 B4:.5 B4:1 G4:1 A4:1.5 G4:.5 A4:1 B4:1 G4:1.5 E4:.5 E4:1 D4:1 G4:4"},
	{"name": "Silent Night", "bar": 3, "bpm": 78, "up": -5, "pickup": 0,
		"chords": ["G", "G", "G", "G", "D7", "D7", "G", "G", "C", "C", "G", "G", "C", "C", "G", "G", "D7", "D7", "G", "G", "G", "D7", "G", "G"],
		"tune": "G4:1.5 A4:.5 G4:1 E4:3 G4:1.5 A4:.5 G4:1 E4:3 D5:2 D5:1 B4:3 C5:2 C5:1 G4:3 A4:2 A4:1 C5:1.5 B4:.5 A4:1 G4:1.5 A4:.5 G4:1 E4:3 A4:2 A4:1 C5:1.5 B4:.5 A4:1 G4:1.5 A4:.5 G4:1 E4:3 D5:2 D5:1 F5:1.5 D5:.5 B4:1 C5:3 E5:3 C5:1 G4:1 E4:1 G4:1.5 F4:.5 D4:1 C4:6"},
	{"name": "Snow on the Bandstand", "bar": 3, "bpm": 112, "up": 0, "pickup": 0,
		"chords": ["G", "Em", "C", "D7", "G", "Em", "Am", "D7", "C", "G", "Am", "Em", "C", "D7", "G", "G", "Em", "Bm", "C", "G", "Am", "D7", "C", "D7", "G", "Em", "C", "D7", "C", "D7", "G", "G"],
		"tune": "B4:2 D5:1 B4:1.5 A4:.5 G4:1 E4:2 G4:1 A4:3 B4:2 D5:1 G4:1.5 A4:.5 B4:1 C5:2 B4:1 A4:3 C5:1.5 B4:.5 A4:1 B4:2 G4:1 C5:1.5 B4:.5 A4:1 G4:2 E4:1 E4:1 G4:1 C5:1 B4:1 A4:1 F#4:1 G4:6 E4:1 G4:1 B4:1 D5:2 B4:1 C5:1 B4:1 A4:1 B4:2 G4:1 A4:1.5 B4:.5 C5:1 A4:2 F#4:1 E4:1 G4:1 E4:1 D4:3 B4:2 D5:1 B4:1.5 A4:.5 G4:1 E4:2 G4:1 A4:2 F#4:1 G4:1.5 E4:.5 G4:1 A4:1 B4:1 F#4:1 G4:6"},
	{"name": "The Long Way Down to the Falls", "bar": 4, "bpm": 138, "up": 0, "pickup": 0,
		"chords": ["G", "C", "G", "D7", "G", "C", "G/D7", "G", "Em", "C", "G", "D7", "Em", "C", "G/D7", "G", "G", "C", "G", "D7", "G", "C", "G/D7", "G"],
		"tune": "G4:1 B4:.5 G4:.5 D5:1 B4:1 C5:1 E4:.5 G4:.5 C5:1 G4:1 B4:1 G4:.5 A4:.5 B4:1 D5:1 A4:2 F#4:1 D4:1 G4:1 B4:.5 G4:.5 D5:1 B4:1 C5:1 B4:.5 A4:.5 G4:1 E4:1 D4:.5 G4:.5 B4:1 A4:.5 B4:.5 F#4:1 G4:4 E4:1 G4:.5 A4:.5 B4:1.5 G4:.5 C5:1 B4:.5 A4:.5 G4:2 B4:1 D5:.5 B4:.5 G4:1 B4:1 A4:4 E4:1 G4:.5 A4:.5 B4:1.5 D5:.5 C5:1 B4:.5 A4:.5 G4:1 E4:1 D4:.5 G4:.5 B4:1 A4:1 F#4:1 G4:4 G4:1 B4:.5 G4:.5 D5:1 B4:1 C5:1 E4:.5 G4:.5 C5:1 G4:1 B4:1 G4:.5 A4:.5 B4:1 D5:1 A4:2 F#4:1 D4:1 G4:1 B4:.5 G4:.5 D5:1 B4:1 C5:1 B4:.5 A4:.5 G4:1 E4:1 D4:.5 G4:.5 B4:1 A4:.5 B4:.5 F#4:1 G4:4"}]
const STEP := {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


static func midi(n: String) -> int:
	return 12 * (int(n.right(1)) + 1) + STEP[n[0]] + (1 if "#" in n else 0)


## The chord at beat `at` of the tune's bars (the pickup is before beat 0).
static func chord_at(song: Dictionary, at: float) -> String:
	var bar := clampi(floori(at / song.bar), 0, song.chords.size() - 1)
	var c: PackedStringArray = String(song.chords[bar]).split("/")
	return c[c.size() - 1] if at - bar * song.bar >= song.bar / 2.0 else c[0]


## The song as plucks in order: [seconds, string (0 the low E), fret, how hard, chord]. The strings a tune note needs, the picking leaves alone.
static func notes(song: Dictionary) -> Array:
	var spb: float = 60.0 / song.bpm
	var out := []
	var busy := {}   ## [string, beat]: the tune has it
	var at: float = -float(song.pickup)
	for t in String(song.tune).split(" "):
		var m: int = midi(t.get_slice(":", 0)) + song.up
		var secs := float(t.get_slice(":", 1))
		var s := 5
		while s > 0 and Guitar.OPEN[s] > m:
			s -= 1
		out.append([at * spb, s, m - Guitar.OPEN[s], 0.78, chord_at(song, at)])
		for k in ceili(secs * 2.0):
			busy[Vector2i(s, roundi(at * 2.0) + k)] = true
		at += secs
	for b in song.chords.size() * int(song.bar):
		var c := chord_at(song, b)
		var f := Guitar.frets(c)
		var low := 0
		while f[low] < 0:
			low += 1
		var beat: int = b % int(song.bar)
		var strong: bool = beat == 0 or beat * 2 == song.bar or b > 0 and chord_at(song, b - 1) != c
		var pick := [low if beat == 0 or chord_at(song, maxi(0, b - 1)) != c else low + 1] if strong else ([2, 3] if song.bar < 6 else [2 + beat % 2])
		for s: int in pick:
			if f[s] >= 0 and not busy.has(Vector2i(s, b * 2)):
				out.append([b * spb + (0.012 if s == 3 and pick.size() > 1 else 0.0), s, f[s], 0.56 if strong else 0.34, c])
	for n in out:
		n[0] += song.pickup * spb
	out.sort_custom(func(x, y): return x[0] < y[0])
	return out
