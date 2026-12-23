class_name Watcher
extends CharacterBody3D
## One of the Unclean: a silent figure that only moves when it is not being
## watched. It counts as watched when the subject's camera can see it AND it
## is either in the wrist light's beam or close enough to make out in the dark.
## While unwatched it walks toward the subject on the navmesh and turns to
## face them, so looking back always finds it facing you.
##
## Watchers never attack alone. The UncleanDirector counts how many are close
## and handles the "gathering".

@export var speed := 1.7
@export var far_speed := 3.4 ## Used when far away, so the crowd keeps up.
@export var far_distance := 16.0
@export var stop_distance := 1.25
@export var close_sight := 2.2 ## Seen without light inside this range.
@export var skin: Material = preload("res://materials/unclean_skin.tres")

var player: Player
var director: Node
var observed := false

@onready var agent: NavigationAgent3D = $Agent

var _repath := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
const SIGHT_POINTS := [Vector3(0, 1.75, 0), Vector3(0, 1.15, 0), Vector3(0, 0.35, 0)]


func _ready() -> void:
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = skin


func is_observed() -> bool:
	var cam := player.camera
	var eye := cam.global_position
	for offset: Vector3 in SIGHT_POINTS:
		var p := global_position + offset
		if not cam.is_position_in_frustum(p):
			continue
		var close := eye.distance_to(p) < close_sight
		if not close and not player.is_point_lit(p):
			continue
		var q := PhysicsRayQueryParameters3D.create(eye, p, 1)
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return true
	return false


func flat_distance_to_player() -> float:
	var d := player.global_position - global_position
	d.y = 0.0
	return d.length()


func _physics_process(delta: float) -> void:
	if not player:
		return
	observed = is_observed()
	if observed:
		velocity = Vector3.ZERO # Freeze completely, mid-step if need be.
		return

	_repath -= delta
	if _repath <= 0.0:
		agent.target_position = player.global_position
		_repath = 0.3

	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	var dir := Vector3.ZERO
	if dist > stop_distance:
		var next := agent.get_next_path_position()
		dir = next - global_position
		dir.y = 0.0
		if dir.length() < 0.05:
			dir = to_player # No path (yet): head straight for them.
		dir = dir.normalized()
	if director and director.has_method("separation"):
		dir += director.separation(self)
	var spd := far_speed if dist > far_distance else speed
	velocity.x = dir.limit_length(1.0).x * spd
	velocity.z = dir.limit_length(1.0).z * spd
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	move_and_slide()

	if dist > 0.01:
		look_at(Vector3(player.global_position.x, global_position.y, player.global_position.z))
