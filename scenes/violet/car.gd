class_name Car
extends CharacterBody3D
## A car the subject can drive (E at the door: get in; E again, stopped: get
## out). W/S throttle and brake, A/D steer. The subject is carried in the
## driver's seat and can still look around and shoot.
##
## Control cannot reel in a subject in a vehicle (Tether refuses while
## `player.vehicle` is set), so the car takes you most of the way home and
## the last moment, stopping and getting out, is the dangerous one.
## Unclean in the way are shoved aside and knocked down, and each one costs
## speed. The cable still ends at 300 m: the car stops there.
##
## Parked it is world geometry (layer 1: you bump into it, the cable wraps
## round it). Driven it moves to layer 7 so the cable from the seat and the
## Unclean's sight lines pass through it.

signal entered
signal exited
signal refused(reason: String)

@export var max_speed := 15.0
@export var reverse_speed := 5.0
@export var acceleration := 5.5
@export var braking := 14.0
@export var coast := 2.0
@export var steer_degrees := 70.0 ## Turning rate at full lock and speed.
@export var plough_radius := 1.6
@export var plough_slow := 0.93 ## Speed kept per body hit.
@export var crash_speed := 5.0 ## A head-on hit above this jolts the subject.

@onready var seat: Marker3D = $Seat
@onready var exits: Array[Marker3D] = [$ExitLeft, $ExitRight]
@onready var engine: AudioStreamPlayer3D = $Engine
@onready var door_sound: AudioStreamPlayer3D = $Door
@onready var thud: AudioStreamPlayer3D = $Thud
@onready var headlights: Node3D = $Headlights

var driver: Player
var speed := 0.0
var _light_was_on := false
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _tether: Tether
var _director: UncleanDirector


func _ready() -> void:
	add_to_group(&"interactable")
	headlights.visible = false


func interact_prompt() -> String:
	return "DRIVE" if driver == null else ""


func interact(p: Player) -> void:
	if driver == null:
		enter(p)
	else:
		try_exit()


func enter(p: Player) -> void:
	driver = p
	p.enter_vehicle(self)
	p.rotation.y = rotation.y
	p.head.rotation.x = 0.0
	_light_was_on = p.light_on
	p.set_light(false) # The headlights do; the wrist light would only glare off the dash.
	collision_layer = 64
	headlights.visible = true
	engine.play()
	door_sound.play()
	_carry_driver(0.0)
	entered.emit()


## Gets out if the car has (nearly) stopped and there's room by a door.
func try_exit() -> bool:
	if driver == null:
		return false
	if absf(speed) > 1.5:
		refused.emit("STOP THE CAR FIRST")
		return false
	var at := _free_exit()
	if at == Vector3.INF:
		refused.emit("NO ROOM TO GET OUT")
		return false
	var p := driver
	driver = null
	speed = 0.0
	collision_layer = 1
	headlights.visible = false
	engine.stop()
	door_sound.play()
	p.leave_vehicle(at)
	if _light_was_on:
		p.set_light(true)
	exited.emit()
	return true


func _free_exit() -> Vector3:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1 | 4
	q.exclude = [get_rid()]
	for m in exits:
		var at := m.global_position
		q.transform = Transform3D(Basis(), at + Vector3(0, 0.95, 0))
		if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return at
	return Vector3.INF


func _physics_process(delta: float) -> void:
	if _director == null:
		_director = get_tree().get_first_node_in_group(&"unclean_director") as UncleanDirector
	if _tether == null:
		_tether = get_tree().get_first_node_in_group(&"tether") as Tether
	var yaw_before := rotation.y
	if driver:
		var input := driver.get_move_input()
		var throttle := -input.y
		var target := throttle * (max_speed if throttle > 0.0 else reverse_speed)
		var rate := coast
		if absf(throttle) > 0.1:
			rate = braking if (signf(target) != signf(speed) and absf(speed) > 0.3) else acceleration
		speed = move_toward(speed, target, rate * delta)
		rotation.y -= input.x * deg_to_rad(steer_degrees) * clampf(speed / 4.0, -1.0, 1.0) * delta
	else:
		speed = move_toward(speed, 0.0, braking * delta)

	var fwd := -global_basis.z
	velocity.x = fwd.x * speed
	velocity.z = fwd.z * speed
	velocity.y = -0.5 if is_on_floor() else velocity.y - _gravity * delta
	if driver and _tether and absf(speed) > 0.01:
		var next := seat.global_position + Vector3(velocity.x, 0, velocity.z) * delta
		if _tether.length_at(next) > _tether.max_length - 0.3 \
				and _tether.length_at(next) > _tether.length_at(seat.global_position):
			speed = 0.0
			velocity.x = 0.0
			velocity.z = 0.0
			_tether.limit_reached.emit()
	var was := speed
	move_and_slide()
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		if n.y < 0.5 and n.dot(fwd * signf(speed)) < -0.5:
			speed *= 0.25 # Into a wall or a wreck.
			if absf(was) > crash_speed and driver:
				driver.shake(clampf(absf(was) / max_speed, 0.3, 1.0))
				thud.play()
			break
	_plough(fwd)
	if driver:
		_carry_driver(rotation.y - yaw_before)
	engine.pitch_scale = 0.7 + absf(speed) / max_speed * 1.5


func _plough(fwd: Vector3) -> void:
	if absf(speed) < 1.0 or _director == null:
		return
	var front := global_position + fwd * signf(speed) * 2.6 + Vector3(0, 0.1, 0)
	var hit := 0
	for c in _director.crowds():
		var n: int = c.count_near(front, plough_radius)
		if n > 0:
			c.shove_near(front, plough_radius + 0.4, 2.2, 3.0)
			hit += n
	for w in _director.watchers:
		if not w.is_down() and w.global_position.distance_to(front) < plough_radius:
			w.shove(fwd * signf(speed), 2.5, 3.0)
			hit += 1
	if hit > 0:
		speed *= pow(plough_slow, hit)
		thud.play()
		if driver:
			driver.shake(minf(0.12 * hit, 0.6))


func _carry_driver(turned: float) -> void:
	driver.global_position = seat.global_position
	driver.rotation.y += turned
