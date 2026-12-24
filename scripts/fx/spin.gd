extends Node3D
## Turns steadily about a local axis (a windmill's rotor, a fan).

@export var axis := Vector3.BACK
@export var degrees_per_second := 30.0
@export var wobble := 0.3 ## Speed varies by this fraction, like gusts.

var _t := randf() * 10.0


func _process(delta: float) -> void:
	_t += delta
	var k := 1.0 + sin(_t * 0.37) * wobble
	rotate_object_local(axis.normalized(), deg_to_rad(degrees_per_second) * k * delta)
