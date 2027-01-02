extends "res://tools/shots.gd"
## `-- --inn --drive-shots <dir>`: the driveway (driveway.gd) from the road end round the bend to the gate, at night with
## the lanterns lit, then by day; close-ups of each prop for hunting floating and clipping; the lay-by with guests' cars;
## the lane snowed in. Saves each shot and sheet.png, then quits.

var drive: Driveway


func _init() -> void:
	var cx := Driveway.cx
	var night := func(): NightClock.hold = 22.0
	var day := func(): NightClock.hold = 14.5
	shots = [
		["road_end.png", Vector3(3.0, 1.7, 60.0), Vector3(1.5, 1.4, 44.0), 9.0, night],
		["sign.png", Vector3(-0.4, 1.7, 54.5), Vector3(-1.8, 1.5, 50.6), 9.5, night],
		["mailbox.png", Vector3(3.6, 1.65, 15.2), Vector3(4.2, 1.0, 12.1), 10.0, func():
			GameState.g["night"] = 2
			GameState.g["mailRead"] = 0],
		["bend.png", Vector3(cx.call(46.0), 1.7, 46.0), Vector3(cx.call(30.0), 1.0, 30.0), 11.0, night],
		["reveal.png", Vector3(cx.call(28.0), 1.7, 28.0), Vector3(1.0, 2.0, 4.0), 11.5, night],
		["bank_night.png", Vector3(1.0, 1.7, 21.8), Vector3(cx.call(26.0), 0.6, 26.0), 12.0, night],
		["layby.png", Vector3(cx.call(37.0) + 1.0, 2.4, 36.0), Vector3(cx.call(45.0) + 4.4, 0.6, 45.0), 12.5, func():
			if drive.guest_cars.is_empty():
				for k in 3:
					drive.park(k)],
		["leanto.png", Vector3(8.2, 1.6, 14.6), Vector3(11.6, 0.9, 17.4), 13.0, day],
		["stones.png", Vector3(8.6, 1.7, 16.2), Vector3(4.5, 0.0, 12.2), 13.5, day],
		["rowan.png", Vector3(-4.2, 1.8, 40.5), Vector3(cx.call(36.0) - 5.95, 1.8, 36.0), 14.0, day],
		["marker.png", Vector3(cx.call(30.0) + 0.5, 1.2, 31.5), Vector3(cx.call(32.0) - 3.15, 0.8, 32.0), 14.5, day],
		["road_end_day.png", Vector3(3.0, 1.7, 60.0), Vector3(1.5, 1.4, 44.0), 15.0, day],
		["snowed_in.png", Vector3(cx.call(26.0) + 2.5, 1.8, 24.0), Vector3(cx.call(34.0), 0.0, 34.0), 16.0, func():
			for i in drive.drive_snow.lv.size():
				drive.drive_snow.lv[i] = 0.85
			drive.drive_snow.dirty = true],
		["top.png", Vector3(14.0, 70.0, 34.0), Vector3(0.0, 0.0, 33.0), 17.0],
		["bend_top.png", Vector3(0.0, 34.0, 36.5), Vector3(0.0, 0.0, 36.0), 17.5],
		["layby_near.png", Vector3(cx.call(44.0) - 1.0, 1.7, 44.0), Vector3(cx.call(45.0) + 4.4, 0.6, 45.0), 18.0],
		["mailbox_side.png", Vector3(2.5, 1.65, 10.2), Vector3(4.2, 1.0, 12.1), 18.2, func():
			GameState.g["night"] = 2
			GameState.g["mailRead"] = 0],
		["path_night.png", Vector3(8.4, 1.7, 15.6), Vector3(3.6, 0.0, 12.0), 18.6, night],
		["path_gate.png", Vector3(2.4, 3.2, 19.5), Vector3(3.6, 0.0, 12.0), 13.5, day],
		["sign_close.png", Vector3(-0.9, 2.0, 52.6), Vector3(-1.8, 1.8, 50.6), 18.7, night],
		["leanto_front.png", Vector3(9.0, 1.6, 17.4), Vector3(11.6, 0.8, 17.4), 18.5],
	]
