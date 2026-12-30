class_name DriveLane
extends Node3D
## Where the inn's lane runs, and nothing else. Driveway is built on it, so `Driveway.cx` and the rest are these. The woods, the drifts and
## the guests ask here: naming Driveway made the title compile the cars, the road and the town behind it (boot.gd).

const DX := 3.0               ## lane centre at the gate and the road (build_inn_yard.py DX)
const DW := 5.5               ## lane width
const Z0 := 12.5              ## the lane runs from the gate...
const Z1 := 52.0              ## ...to the road
const ZA := 20.0              ## the bend starts here...
const ZB := 52.0              ## ...and is straight again here
const BEND := -6.0            ## how far west it swings at its middle
const LAYBY := [40.5, 50.0, 4.6]   ## the guests' pull-off east of the lane: z from, z to, depth (three cars nosed in: GuestCar)
const BAY_OPEN := 26.0        ## the east bank is open from the gate to here (the wagon's bay; build_inn_yard.py BAY + 8.5)
const PATH := [Vector2(2.4, 19.0), Vector2(2.4, 11.75)]   ## straight out from the gate, down the lane
## Pines on the bend's inside that screen the cabin from the road end (Forest plants them with its own): [x, z, scale]
## (three stand right on the sightline from the road end to the porch, at the berm's outer foot)
const SCREEN := [[3.6, 31.5, 1.15], [5.2, 35.0, 1.3], [1.85, 33.6, 1.15], [1.9, 36.2, 1.2], [2.1, 38.0, 1.1], [7.9, 28.6, 0.95], [7.0, 32.2, 1.1]]


## Where the lane's centre is at z (the bend: a sin² swell, so it leaves the gate and meets the road straight).
static func cx(z: float) -> float:
	var t := clampf((z - ZA) / (ZB - ZA), 0.0, 1.0)
	return DX + BEND * pow(sin(PI * t), 2.0)


## The lane's heading at z, as a yaw (0 runs along +Z).
static func yaw_at(z: float) -> float:
	return atan2(cx(z + 0.5) - cx(z - 0.5), 1.0)


## Is (x, z) on the lane or within `margin` of its centre line? From the gate on out, along the road too (it runs on at DX).
static func on_lane(x: float, z: float, margin: float) -> bool:
	return z > 4.0 and absf(x - cx(clampf(z, Z0, Z1))) < margin


## Is (x, z) in the lay-by (plus `margin`)?
static func in_layby(x: float, z: float, margin := 0.0) -> bool:
	var e := cx(z) + DW / 2.0
	return z > LAYBY[0] - margin and z < LAYBY[1] + margin and x > e - margin and x < e + LAYBY[2] + margin
