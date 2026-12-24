class_name TownCar
extends AnimatableBody3D
## One of the town's cars (scenes/car.tscn): town_traffic.gd drives it, and TownReact reads how fast it goes, as it does the keeper's.

var linear_velocity := Vector3.ZERO
