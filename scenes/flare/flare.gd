class_name Flare
extends RigidBody3D
## A lit road flare, thrown. While it burns, every Still in its light (within
## `hold_radius`, with a clear line from the flame) is held: it can't move,
## watched or not. In the last seconds it gutters, the light stuttering;
## when it goes out, everything it was holding is free at once.
##
##   Flare.holds(tree, point)  ->  is any burning flare holding this point?

signal burnt_out

@export var burn_time := 30.0
@export var gutter_time := 4.0 ## The last seconds: flickering, then dark.
@export var hold_radius := 9.0
@export var light_energy := 3.2

@onready var light: OmniLight3D = $Light
@onready var hiss: AudioStreamPlayer3D = $Hiss
@onready var strike: AudioStreamPlayer3D = $Strike
@onready var flame: MeshInstance3D = $Flame

var age := 0.0
var burning := true
var _flicker := 0.0


func _ready() -> void:
	add_to_group(&"flares")
	continuous_cd = true
	strike.play()
	hiss.play()
	light.omni_range = hold_radius + 2.0


## Any burning flare holding `point` (a Still's head)?
static func holds(tree: SceneTree, point: Vector3) -> bool:
	for f in tree.get_nodes_in_group(&"flares"):
		if (f as Flare).holds_point(point):
			return true
	return false


## Is any flare burning at all? (Cheap check before the per-figure work.)
static func any_burning(tree: SceneTree) -> bool:
	for f in tree.get_nodes_in_group(&"flares"):
		if (f as Flare).burning:
			return true
	return false


func flame_position() -> Vector3:
	return flame.global_position + Vector3(0, 0.12, 0)


func holds_point(point: Vector3) -> bool:
	if not burning:
		return false
	var from := flame_position()
	if from.distance_to(point) > hold_radius:
		return false
	var q := PhysicsRayQueryParameters3D.create(from, point, 1)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func time_left() -> float:
	return maxf(burn_time - age, 0.0) if burning else 0.0


func _physics_process(delta: float) -> void:
	if not burning:
		return
	age += delta
	_flicker -= delta
	var left := burn_time - age
	if left <= 0.0:
		_burn_out()
		return
	if _flicker <= 0.0:
		_flicker = randf_range(0.04, 0.12)
		var e := light_energy * randf_range(0.8, 1.1)
		if left < gutter_time:
			# Guttering: drops out for longer and longer.
			var t := left / gutter_time
			e *= t if randf() < 0.4 + 0.6 * t else 0.05
		light.light_energy = e
		hiss.volume_db = -4.0 + 6.0 * log(clampf(e / light_energy, 0.05, 1.2)) / log(10.0)


func _burn_out() -> void:
	burning = false
	light.light_energy = 0.0
	light.visible = false
	hiss.stop()
	(flame.material_override as StandardMaterial3D).emission_energy_multiplier = 0.0
	(flame.material_override as StandardMaterial3D).albedo_color = Color(0.1, 0.08, 0.07)
	burnt_out.emit()
	remove_from_group(&"flares")
	# The dead stick lies there a while, then goes.
	get_tree().create_timer(60.0).timeout.connect(queue_free)
