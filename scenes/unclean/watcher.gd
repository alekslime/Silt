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
##
## What it walks toward depends on its mode:
##   CHASE   the subject (default)
##   LURED   a noise (a thrown bottle or can), for a few seconds; a subject
##           within `sense_distance` breaks the lure
##   SEARCH  the subject is hidden: go to where they were last seen, then
##           drift between nearby points until they come out

signal knocked_down

enum Mode { CHASE, LURED, SEARCH }

@export var speed := 1.7
@export var far_speed := 3.4 ## Used when far away, so the crowd keeps up.
@export var far_distance := 16.0
@export var stop_distance := 1.25
@export var close_sight := 2.2 ## Seen without light inside this range.
@export var alert_speed_multiplier := 1.6 ## After hearing a gunshot.
@export var sense_distance := 3.0 ## Lures don't work on a subject this close.
@export var search_radius := 6.0
@export var skin: Material = preload("res://materials/unclean_skin.tres")

var player: Player
var director: Node
var observed := false
var flare_held := false ## Caught in a burning flare's light: can't move, watched or not.
## Hands on the rope: a Still that reaches the subject's rope while they're
## away takes hold of it, and stands there holding it (Tether.can_be_held).
## It lets go only when the subject comes back and looks it in the face.
var holding_rope := false
var rope_point := Vector3.ZERO
@export var grab_reach := 0.9 ## From its hand to the rope.
@export var grab_min_player_distance := 6.0 ## Only grabs while the subject is this far off.
@export var release_distance := 3.5
@export var release_look_time := 1.0
var _rope_check := 0.0
var _release_look := 0.0
var down_time := 0.0 ## Seconds left on the floor after being shot.
var alert_time := 0.0 ## Seconds left moving faster after a noise.
var mode := Mode.CHASE
var lure_time := 0.0
var lure_point := Vector3.ZERO

@onready var agent: NavigationAgent3D = $Agent
@onready var model: Node3D = $Model
@onready var collision: CollisionShape3D = $Collision
@onready var thud: AudioStreamPlayer3D = $Thud

var _repath := 0.0
var _search_center := Vector3.ZERO
var _search_point := Vector3.ZERO
var _search_wait := 0.0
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
## Takes hold of the subject's rope if it's in reach. Returns whether it did.
func try_grab_rope(force := false) -> bool:
	var tether := get_tree().get_first_node_in_group(&"tether") as Tether
	if tether == null or not tether.can_be_held or not tether.enabled or tether.cut or _down:
		return false
	if not force and flat_distance_to_player() < grab_min_player_distance:
		return false
	var hand := global_position + Vector3(0, 1.1, 0)
	var c := tether.closest_on_rope(hand)
	if not force and hand.distance_to(c) > grab_reach:
		return false
	holding_rope = true
	rope_point = c
	_release_look = 0.0
	velocity = Vector3.ZERO
	var face := Vector3(c.x, global_position.y, c.z)
	if face.distance_to(global_position) > 0.05:
		look_at(face)
	tether.add_holder(self)
	return true


func let_go_of_rope() -> void:
	if not holding_rope:
		return
	holding_rope = false
	var tether := get_tree().get_first_node_in_group(&"tether") as Tether
	if tether:
		tether.release(self)
	_rope_check = 4.0 # Not straight back onto it.


## Holding on. Lets go when the subject is close and has it in the light
## for `release_look_time`; or when the rope's gone.
func _update_rope_hold(delta: float) -> void:
	var tether := get_tree().get_first_node_in_group(&"tether") as Tether
	if tether == null or tether.cut or not tether.holders.has(self):
		holding_rope = false
		return
	var head := global_position + Vector3(0, 1.6, 0)
	var close := player.camera.global_position.distance_to(head) < release_distance
	var seen := not player.is_hidden() and player.camera.is_position_in_frustum(head) \
			and (player.camera.global_position.distance_to(head) < close_sight or player.is_point_lit(head))
	if close and seen:
		_release_look += delta
		if _release_look >= release_look_time:
			let_go_of_rope()
	else:
		_release_look = maxf(_release_look - delta * 0.5, 0.0)


func _exit_tree() -> void:
	if holding_rope:
		let_go_of_rope()


func knock_down(seconds: float) -> void:
	let_go_of_rope()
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


## A Tears round: it sighs, settles and crumbles. Gone for good.
func rest() -> void:
	if is_queued_for_deletion():
		return
	knock_down(9999.0)
	set_physics_process(false)
	var sigh := AudioStreamPlayer3D.new()
	sigh.stream = preload("res://assets/audio/sigh.wav")
	add_child(sigh)
	sigh.play()
	var tw := create_tween()
	tw.tween_interval(0.8)
	tw.tween_property(model, "scale", Vector3(1.3, 0.02, 1.3), 1.6)
	tw.tween_callback(func():
		if director:
			director.watchers.erase(self)
		queue_free())


## Shoved away (the knife): pushed `distance` metres along `dir`, then down.
func shove(dir: Vector3, distance: float, seconds: float) -> void:
	dir.y = 0.0
	move_and_collide(dir.normalized() * distance)
	knock_down(seconds)


## Heard a gunshot: moves faster for a while.
func alert(seconds: float) -> void:
	alert_time = maxf(alert_time, seconds)


## A noise at `point`: walk there instead of to the subject for `seconds`.
func lure(point: Vector3, seconds: float) -> void:
	if mode == Mode.SEARCH:
		_search_point = point # Hidden subject: check out the noise as part of the search.
		_search_wait = 0.0
		return
	mode = Mode.LURED
	lure_point = point
	lure_time = seconds
	_repath = 0.0


## The subject hid: search around where they were last seen.
func start_search(last_seen: Vector3) -> void:
	mode = Mode.SEARCH
	_search_center = last_seen
	_search_point = last_seen + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2))
	_search_wait = 0.0
	_repath = 0.0


## The subject came out: back to hunting them.
func stop_search() -> void:
	if mode == Mode.SEARCH:
		mode = Mode.CHASE
	_repath = 0.0


func _get_up() -> void:
	# Only ever happens unseen, so it is instant: look back and it is standing.
	_down = false
	model.rotation.x = 0.0
	collision.disabled = false


func _physics_process(delta: float) -> void:
	if not player:
		return
	alert_time = maxf(alert_time - delta, 0.0)
	flare_held = Flare.any_burning(get_tree()) and Flare.holds(get_tree(), global_position + Vector3(0, 1.5, 0))
	observed = (not player.is_hidden() and is_observed()) or flare_held

	if _down:
		down_time = maxf(down_time - delta, 0.0)
		if down_time == 0.0 and not observed:
			_get_up()
		return

	if holding_rope:
		_update_rope_hold(delta)
		velocity = Vector3.ZERO
		return
	_rope_check -= delta
	if _rope_check <= 0.0:
		_rope_check = 0.5
		if not observed:
			try_grab_rope()

	_update_mode(delta)
	if observed:
		velocity = Vector3.ZERO # Freeze completely, mid-step if need be.
		return

	var target := _target()
	_repath -= delta
	if _repath <= 0.0:
		agent.target_position = target
		_repath = 0.3

	var to_target := target - global_position
	to_target.y = 0.0
	var dist := to_target.length()
	var stop := stop_distance if mode == Mode.CHASE else 0.6
	var dir := Vector3.ZERO
	if dist > stop:
		var next := agent.get_next_path_position()
		dir = next - global_position
		dir.y = 0.0
		if dir.length() < 0.05:
			dir = to_target # No path (yet): head straight for it.
		dir = dir.normalized()
	elif mode == Mode.SEARCH:
		_search_wait -= delta
		if _search_wait <= 0.0:
			_pick_search_point()
	if director and director.has_method("separation"):
		dir += director.separation(self)
	var spd := far_speed if mode == Mode.CHASE and dist > far_distance else speed
	if alert_time > 0.0:
		spd *= alert_speed_multiplier
	velocity.x = dir.limit_length(1.0).x * spd
	velocity.z = dir.limit_length(1.0).z * spd
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	move_and_slide()

	# Hunting: always turned toward the subject. Otherwise: facing where it goes.
	var face := player.global_position if mode == Mode.CHASE else target
	if mode != Mode.CHASE and dir.length() > 0.1:
		face = global_position + dir
	face.y = global_position.y
	if face.distance_to(global_position) > 0.01:
		look_at(face)


func _update_mode(delta: float) -> void:
	if mode == Mode.LURED:
		lure_time -= delta
		if lure_time <= 0.0 or flat_distance_to_player() < sense_distance:
			mode = Mode.CHASE
			_repath = 0.0


func _target() -> Vector3:
	match mode:
		Mode.LURED:
			return lure_point
		Mode.SEARCH:
			return _search_point
	return player.global_position


func _pick_search_point() -> void:
	_search_wait = randf_range(1.5, 4.0)
	var map := get_world_3d().navigation_map
	var p := _search_center + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() \
			* randf_range(1.5, search_radius)
	_search_point = NavigationServer3D.map_get_closest_point(map, p)
