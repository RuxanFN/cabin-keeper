class_name NightClock
extends RefCounted
## The afternoon, then the night: 1.0's `N.day` / `N.time` / `skyHour()` / `simulate()`'s clock lines / `nightHours()`.
## The state is `GameState.n.day` (the afternoon's hour until it reaches 20) and `GameState.n.time` (seconds into the night,
## 0 to NIGHT_LEN). `GameState._process` calls `tick(dt)`, so it keeps running between scenes (inn, road, town).
## It only runs once a scene has set `n.live` (NightSky does) and while no panel has the mouse. No audio yet: the clock's
## strike is the `GameState.hour_struck(count)` signal, and the end of the night is `GameState.dawn`.

const DAY_HOUR := 100.0  ## seconds per game hour of the day while the door sign says Closed (5 AM to 8 PM is 25 minutes)
const WAKE := 5.0        ## the hour each day starts (5 AM)
const OPEN_HOUR := 17.0  ## the afternoon: the town's evening walks are timed from here (town_life.gd)
const NIGHT_HOURS := 9.0 ## the night runs 8 PM to 5 AM
const DUSK_HOUR := 2.5   ## ...and once you open: dusk falls fast (the first night, or a sign turned after 7:30 PM; else NightFlow's time-lapse runs to 8 PM)


## 1.0 skyHour(): 20 is 8 PM, 29 is 5 AM the next morning (1.0 ran to 30, 6 AM). `hold` (the sleep cinematic) overrides it when >= 0.
static var hold := -1.0

static func sky_hour() -> float:
	if hold >= 0.0:
		return hold
	var n: Dictionary = GameState.n
	if n.is_empty():
		return 21.5
	var day := float(n.get("day", 20.0))
	return day if day < 20.0 else 20.0 + float(n.get("time", 0.0)) / GameState.NIGHT_LEN * NIGHT_HOURS


static func tick(dt: float) -> void:
	var n: Dictionary = GameState.n
	# 1.0 simulate() runs in 'play' and 'dialog': the notebook and conversations don't stop the clock; the pause menu, shop and tally do
	var stopped: bool = GameState.ui_open and not n.get("convoOn", false) and not n.get("nbOpen", false)
	if not n.get("live", false) or stopped or dt <= 0.0:
		return
	var open: bool = n.get("open", false)
	if float(n.day) < 20.0 and not n.get("over", false):   # an early night in bed ends the afternoon too
		n.day = minf(20.0, float(n.day) + dt / (DUSK_HOUR if open else DAY_HOUR))   # the afternoon: dusk falls fast once you open
	elif open and not n.get("over", false) and not n.get("clockHeld", false) and not (GameState.tut_active() and int(GameState.g.get("tutStep", 0)) == 0):   # it stays 8 PM until you are in: a new game starts at the station
		n.time = float(n.time) + dt * (0.4 if GameState.tut_active() else 1.0)       # closed: it stays 8 PM while you get ready
		if float(n.time) >= GameState.NIGHT_LEN:
			n.time = GameState.NIGHT_LEN
			n.over = true
			GameState.dawn.emit()   # 1.0 endNight(): the night-flow PR listens
	_strike(n)


## 1.0 nightHours(): the wall clock strikes each hour.
static func _strike(n: Dictionary) -> void:
	var hr := int(floor(sky_hour() + 1e-4))
	if not n.has("lastHour"):
		n.lastHour = hr
	if hr != int(n.lastHour):
		n.lastHour = hr
		GameState.hour_struck.emit((hr + 11) % 12 + 1)


## Jump to an hour, 5 to 29 (the F9 cheat): nothing strikes for the hours skipped. 29 is the night's end, dawn and all.
static func set_hour(h: float) -> void:
	var n: Dictionary = GameState.n
	n.day = minf(h, 20.0)
	n.time = clampf((h - 20.0) / NIGHT_HOURS, 0.0, 1.0) * GameState.NIGHT_LEN
	n.lastHour = int(floor(h + 1e-4))
	if float(n.time) >= GameState.NIGHT_LEN:
		n.over = true
		GameState.dawn.emit()


## 1.0 moonPhase(): night 1 full, then waning, new on night 7, waxing again.
static func moon_phase() -> float:
	return PI * (1.0 + float((int(GameState.g.get("night", 1)) - 1) % 12) / 6.0)


static func moon_illum() -> float:
	return 0.5 - 0.5 * cos(moon_phase())


## 1.0 smallHoursCold(): 0 before 11 PM, deepest (5) about 4 AM, easing off to dawn.
static func small_hours_cold() -> float:
	var h := sky_hour()
	return 0.0 if h < 23.0 else (h - 23.0 if h < 28.0 else maxf(0.0, 5.0 - (h - 28.0) * 2.5))


## 1.0 clockAt-style text for the HUD and tests.
static func clock_text(hour := -1.0) -> String:
	var h := (sky_hour() if hour < 0.0 else hour) + 1e-4   # as in _strike: 9:50 is not 9:49.99
	var h24 := int(floor(h)) % 24
	return "%d:%02d %s" % [(h24 + 11) % 12 + 1, int((h - floor(h)) * 60.0), "AM" if h24 < 12 else "PM"]
