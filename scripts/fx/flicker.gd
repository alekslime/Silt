extends Light3D
## A failing lamp: mostly dim, sometimes dropping out, sometimes stuttering.

@export var base_energy := 0.5
@export var dropout_chance := 0.015

var _off := 0.0


func _process(delta: float) -> void:
	if _off > 0.0:
		_off -= delta
		light_energy = 0.0 if fmod(_off, 0.12) < 0.07 else base_energy * 0.4
		return
	if randf() < dropout_chance:
		_off = randf_range(0.1, 1.2)
	light_energy = base_energy * randf_range(0.85, 1.0)
