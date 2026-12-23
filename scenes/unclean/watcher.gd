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
##
## They cannot be killed. A bullet knocks one down for a while; it stays down
## while you watch it and is back on its feet the moment you look away.

signal knocked_down

@export var speed := 1.7
@export var far_speed := 3.4 ## Used when far away, so the crowd keeps up.
@export var far_distance := 16.0
@export var stop_distance := 1.25
@export var close_sight := 2.2 ## Seen without light inside this range.
@export var alert_speed_multiplier := 1.6 ## After hearing a gunshot.
@export var skin: Material = preload("res://materials/unclean_skin.tres")

var player: Player
var director: Node
var observed := false
var down_time := 0.0 ## Seconds left on the floor after being shot.
var alert_time := 0.0 ## Seconds left moving faster after a noise.

@onready var agent: NavigationAgent3D = $Agent
@onready var model: Node3D = $Model
@onready var collision: CollisionShape3D = $Collision
@onready var thud: AudioStreamPlayer3D = $Thud

var _repath := 0.0
var _down := false
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
const SIGHT_POINTS := [Vector3(0, 1.75, 0), Vector3(0, 1.15, 0), Vector3(0, 0.35, 0)]
const DOWN_SIGHT_POINTS := [Vector3(0, 0.25, 0), Vector3(0, 0.25, 0.9)]


func _ready() -> void:
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = skin


func is_down() -> bool:
	return _down


func is_observed() -> bool:
	var cam := player.camera
	var eye := cam.global_position
	for offset: Vector3 in (DOWN_SIGHT_POINTS if _down else SIGHT_POINTS):
		var p := global_position + global_basis * offset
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


## Shot: falls backward and lies still for at least `seconds`.
func knock_down(seconds: float) -> void:
	down_time = maxf(down_time, seconds)
	if _down:
		return
	_down = true
	velocity = Vector3.ZERO
	collision.set_deferred("disabled", true)
	var tw := create_tween()
	tw.tween_property(model, "rotation:x", deg_to_rad(84), 0.28) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(thud.play)
	knocked_down.emit()


## Shoved away (the knife): pushed `distance` metres along `dir`, then down.
func shove(dir: Vector3, distance: float, seconds: float) -> void:
	dir.y = 0.0
	move_and_collide(dir.normalized() * distance)
	knock_down(seconds)


## Heard a gunshot: moves faster for a while.
func alert(seconds: float) -> void:
	alert_time = maxf(alert_time, seconds)


func _get_up() -> void:
	# Only ever happens unseen, so it is instant: look back and it is standing.
	_down = false
	model.rotation.x = 0.0
	collision.disabled = false


func _physics_process(delta: float) -> void:
	if not player:
		return
	alert_time = maxf(alert_time - delta, 0.0)
	observed = is_observed()

	if _down:
		down_time = maxf(down_time - delta, 0.0)
		if down_time == 0.0 and not observed:
			_get_up()
		return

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
	if alert_time > 0.0:
		spd *= alert_speed_multiplier
	velocity.x = dir.limit_length(1.0).x * spd
	velocity.z = dir.limit_length(1.0).z * spd
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	move_and_slide()

	if dist > 0.01:
		look_at(Vector3(player.global_position.x, global_position.y, player.global_position.z))
