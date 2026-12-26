class_name PileSettle
extends Node
## The woodpile gives when you take a log off it or lay one on: the logs at the top hop, roll a little and knock back into their
## places, the new ones dropping in from your hands.

const G := 9.8
const LOG_R := 0.1         ## m

var _on: Array = []        ## [log, where it rests, height, its speed, along the row, its speed]


func stir(logs: Array[Node3D], was: int, now: int) -> void:
	_done()
	for i in range(maxi(0, mini(was, now) - 7), now):
		var l := logs[i]
		var fresh := i >= was
		var near := 1.0 - 0.1 * absf(now - 1 - i)
		_on.append([l, l.transform, 0.16 + 0.05 * (i - was) if fresh else 0.0, 0.0 if fresh else randf_range(0.25, 0.6) * near, 0.0, randf_range(0.2, 0.5) * near * (1.0 if i % 2 else -1.0)])
	set_process(true)


func _done() -> void:
	for o in _on:
		o[0].transform = o[1]
	_on.clear()


func _process(dt: float) -> void:
	dt = minf(dt, 0.03)
	var going := false
	for o in _on:
		o[3] -= G * dt
		o[2] += o[3] * dt
		if o[2] < 0.0:
			o[2] = 0.0
			o[3] = -o[3] * 0.32 if o[3] < -0.35 else 0.0
		o[5] += (-o[4] * 120.0 - o[5] * 6.0) * dt
		o[4] = clampf(o[4] + o[5] * dt, -0.03, 0.03)
		going = going or o[2] > 0.0 or o[3] != 0.0 or absf(o[4]) + absf(o[5]) > 0.002
		var rest: Transform3D = o[1]
		o[0].transform = Transform3D(Basis(Vector3.BACK, -o[4] / LOG_R) * rest.basis, rest.origin + Vector3(o[4], o[2], 0))
	if not going:
		_done()
		set_process(false)
