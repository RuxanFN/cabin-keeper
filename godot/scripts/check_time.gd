class_name CheckTime
## The `time` part of the checks (check_run.gd): the F9 cheat sets any hour from 5 AM round to 5 AM, no hour skipped over
## strikes, the clock runs on from there into the next strike and its train, stands still while the sign says Closed and says
## so, the guests' own clock never runs back, and 5 AM ends the night once.

static func run(tree: SceneTree, train: ValleyTrain) -> String:
	var keep := GameState.n.duplicate(true)
	var hold := NightClock.hold
	var ui := GameState.ui_open
	var flow := tree.get_first_node_in_group("night_flow") as NightFlow
	var gm := tree.get_first_node_in_group("guests_mgr") as Guests
	var own := gm._own if gm else 0.0
	var ch := Cheats.new()
	tree.root.add_child(ch)
	var struck: Array[int] = []
	var dawns: Array[int] = []
	var on_hour := func(c: int): struck.append(c)
	var on_dawn := func(): dawns.append(1)
	GameState.hour_struck.connect(on_hour)
	GameState.dawn.connect(on_dawn)
	if flow:
		GameState.dawn.disconnect(flow._on_dawn)   # the night does not really end here
	train.set_process(false)
	NightClock.hold = -1.0
	GameState.ui_open = false
	GameState.n.merge({"live": true, "over": false, "open": false, "event": ""}, true)
	var step := int(GameState.g.tutStep)
	GameState.g.tutStep = maxi(1, step)   # in from the station: before that the clock stands (night_clock.gd)
	var why := _wrong(ch, train, gm, struck, dawns)
	GameState.g.tutStep = step
	GameState.hour_struck.disconnect(on_hour)
	GameState.dawn.disconnect(on_dawn)
	if flow:
		GameState.dawn.connect(flow._on_dawn)
	train._stop()
	train._last_h = -1.0
	train.set_process(true)
	ch.free()
	if gm:
		gm._own = own
	GameState.n = keep
	GameState.ui_open = ui
	NightClock.hold = hold
	return why


static func _wrong(ch: Cheats, train: ValleyTrain, gm: Guests, struck: Array[int], dawns: Array[int]) -> String:
	var n := GameState.n
	for i in 144:   # every stop of the slider but the last
		var h := 5.0 + i / 6.0
		ch._hour.value = h
		ch._press("time")
		if absf(NightClock.sky_hour() - h) > 0.001:
			return "time: set to %.3f, the sky is at %.3f" % [h, NightClock.sky_hour()]
		var want := "%d:%02d %s" % [(5 + i / 6 + 11) % 12 + 1, i % 6 * 10, "AM" if (5 + i / 6) % 24 < 12 else "PM"]
		if NightClock.clock_text() != want or not ch._coins.text.contains(want):
			return "time: %s reads %s, the page says '%s'" % [want, NightClock.clock_text(), ch._coins.text]
		NightClock._strike(n)
	if not struck.is_empty():
		return "time: jumping about struck %s" % [struck]
	# 9:50 PM, sign Closed: it stands still, and the page says so
	ch._set_time(5.0)
	train.tick(0.0)
	var said := ch._set_time(21.0 + 5.0 / 6.0)
	NightClock.tick(8.0)
	train.tick(0.0)
	if NightClock.clock_text() != "9:50 PM" or not said.contains("stands still") or train.running:
		return "time: 9:50 PM with the sign Closed went on to %s (train %s), the page said '%s'" % [NightClock.clock_text(), train.running, said]
	# Open: on past 10, one strike of ten and the train
	n.open = true
	n.live = true
	if ch._set_time(21.0 + 5.0 / 6.0).contains("still"):
		return "time: the page says the clock stands still with the sign Open"
	train._last_h = -1.0
	for i in 80:   # 8 s, 12 minutes of the night (the tutorial's clock is slower)
		NightClock.tick(0.1 if not GameState.tut_active() else 0.25)
		train.tick(0.0)
	if struck != [10] or not train.running:
		return "time: from 9:50 PM to %s struck %s, the train running: %s" % [NightClock.clock_text(), struck, train.running]
	# back to the morning: the guests' clock does not follow
	if gm:
		ch._set_time(28.0)
		gm._process(0.0)
		var was := gm.now
		ch._set_time(9.0)
		gm._process(0.0)
		if gm.now < was:
			return "time: going back took the guests' clock from %.0f to %.0f s" % [was, gm.now]
	# 5 AM is the night's end, once; then no hour can be set
	ch._open()
	ch._hour.value = 29.0
	ch._press("time")
	if dawns.size() != 1 or not n.get("over", false) or ch._panel.visible or not ch._set_time(12.0).contains("over") or dawns.size() != 1:
		return "time: 5 AM gave %d dawns (over %s, the page open: %s)" % [dawns.size(), n.get("over"), ch._panel.visible]
	return ""
