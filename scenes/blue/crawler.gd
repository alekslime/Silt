class_name Crawler
extends Node3D
## The huge featureless being on the horizon: hundreds of Unclean fused into
## one body, dragging itself on its arms. For now it is scenery: it circles
## far out on the plain, heaving, and groans now and then.

@export var center := Vector3(0, 0, -50)
@export var radius := 210.0
@export var speed := 1.6 ## Metres per second along its path.
@export var start_degrees := 200.0
@export var heave := 0.35
@export var skin: Material

@onready var model: Node3D = $Model
@onready var groan: AudioStreamPlayer3D = $Groan

var _angle := 0.0
var _t := 0.0
var _next_groan := 6.0


func _ready() -> void:
	_angle = deg_to_rad(start_degrees)
	if skin:
		for mi in find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = skin
	_place()


func _process(delta: float) -> void:
	_t += delta
	_angle += speed / radius * delta
	_place()
	# Heave: the body lifts and drops with each drag of the arms.
	model.position.y = absf(sin(_t * 0.9)) * heave
	model.rotation.x = sin(_t * 0.9) * 0.03
	_next_groan -= delta
	if _next_groan <= 0.0:
		_next_groan = randf_range(18.0, 40.0)
		groan.pitch_scale = randf_range(0.8, 1.1)
		groan.play()


func _place() -> void:
	var pos := center + Vector3(sin(_angle), 0, cos(_angle)) * radius
	global_position = pos
	# Face along the circle (direction of travel).
	var ahead := center + Vector3(sin(_angle + 0.05), 0, cos(_angle + 0.05)) * radius
	look_at(Vector3(ahead.x, pos.y, ahead.z))
