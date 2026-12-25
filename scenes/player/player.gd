class_name Player
extends CharacterBody3D
## First-person test subject: walk, sprint with stamina, head bob,
## and a battery-powered wrist light that lags slightly behind the view.
##
## While the tether is reeling, `external_control` is set and the player
## is moved by `external_velocity` instead of their own input.

signal flashlight_toggled(on: bool)
signal battery_depleted

@export_group("Movement")
@export var walk_speed := 2.6
@export var sprint_speed := 4.6
@export var acceleration := 10.0
@export var mouse_sensitivity := 0.0022
@export var stamina_max := 6.0 ## Seconds of sprinting from full.
@export var stamina_regen := 0.6 ## Seconds regained per second of not sprinting.

@export_group("Rappel")
@export var descend_speed := 3.0
@export var fast_descend_speed := 6.0 ## Shift + S; costs breath.
@export var climb_speed := 1.4

@export_group("Head bob")
@export var bob_frequency := 1.9
@export var bob_amount := 0.035

@export_group("Wrist light")
@export var battery_seconds := 420.0 ## Full battery lasts this long while on.
@export var light_energy := 6.0
@export var light_lag := 12.0 ## Higher = follows the view more tightly.

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var flashlight: SpotLight3D = $Flashlight
@onready var equipment: Equipment = $Head/Camera3D/Equipment

var stamina := 0.0
var battery := 1.0 ## 0..1
var light_on := true
var external_control := false
var external_velocity := Vector3.ZERO
var hiding: HidingSpot ## Set while inside a hiding spot.
var vehicle: Node3D ## Set while driving; the vehicle carries the subject along.
var shaft: ShaftZone ## Set while inside a shaft's volume.
var harnessed := true ## On the rope: a shaft catches you. False before clipping in, and once it's cut.
var rappelling := false
var _rappel_armed := false
var _trauma := 0.0 ## Camera shake, 0..1; decays. ## Movement keys count only after being let go once.

var _exhausted := false
var _bob_time := 0.0
var _head_base_y := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	add_to_group(&"player")
	stamina = stamina_max
	_head_base_y = head.position.y
	flashlight.top_level = true
	_snap_flashlight()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func get_move_input() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back")


func wants_to_move() -> bool:
	return get_move_input().length() > 0.1


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func is_sprinting() -> bool:
	return Input.is_action_pressed("sprint") and get_move_input().y < -0.1 \
			and not _exhausted and not external_control and vehicle == null


func _physics_process(delta: float) -> void:
	_look(Inputs.consume_look())
	_update_light(delta)
	_update_shake(delta)
	if hiding or vehicle:
		velocity = Vector3.ZERO
		_update_stamina(delta, false)
		_follow_flashlight(delta)
		return

	var blend := 1.0 - exp(-acceleration * delta)
	if external_control:
		# Pulled by the cable, possibly straight up a shaft: no gravity.
		velocity = velocity.lerp(external_velocity, blend)
		_update_stamina(delta, false)
		move_and_slide()
		_follow_flashlight(delta)
		return

	if shaft and harnessed and not rappelling and not is_on_floor():
		start_rappel() # Stepped off the edge: the harness catches on the cable.
	if rappelling:
		_rappel(delta)
		_follow_flashlight(delta)
		return

	var input := get_move_input()
	var dir := (transform.basis * Vector3(input.x, 0.0, input.y)).normalized()
	var sprinting := is_sprinting() and input.length() > 0.1
	_update_stamina(delta, sprinting)

	var target := dir * (sprint_speed if sprinting else walk_speed)
	velocity.x = lerpf(velocity.x, target.x, blend)
	velocity.z = lerpf(velocity.z, target.z, blend)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	move_and_slide()

	_update_bob(delta)
	_follow_flashlight(delta)


## Shakes the view: 0.3 a rumble, 1.0 the ground giving way.
func shake(amount: float) -> void:
	_trauma = clampf(maxf(_trauma, amount), 0.0, 1.0)


func _update_shake(delta: float) -> void:
	_trauma = maxf(_trauma - delta * 0.7, 0.0)
	var k := _trauma * _trauma
	camera.h_offset = randf_range(-1, 1) * 0.12 * k
	camera.v_offset = randf_range(-1, 1) * 0.12 * k
	camera.rotation.z = randf_range(-1, 1) * 0.05 * k


func is_rappelling() -> bool:
	return rappelling


## Hang on the cable inside a shaft.
func start_rappel() -> void:
	rappelling = true
	_rappel_armed = false
	velocity = Vector3.ZERO


## At the bottom of a shaft, on the floor: can grab the cable and climb.
func can_climb() -> bool:
	return shaft != null and harnessed and not rappelling and is_on_floor() and global_position.y < shaft.top_y - 1.0


func start_climb() -> void:
	start_rappel()
	_rappel_armed = true
	global_position.y += 0.1


func _rappel(delta: float) -> void:
	var input := get_move_input()
	# Walking off the edge with W held mustn't turn straight into a climb.
	if not _rappel_armed:
		if absf(input.y) < 0.1:
			_rappel_armed = true
		input = Vector2.ZERO
	var vy := 0.0
	var fast := false
	if input.y > 0.1:
		fast = Input.is_action_pressed("sprint") and not _exhausted
		vy = -(fast_descend_speed if fast else descend_speed)
	elif input.y < -0.1:
		vy = climb_speed
	_update_stamina(delta, fast)
	velocity = Vector3(0, vy, 0)
	move_and_slide()
	if vy < 0.0 and is_on_floor():
		rappelling = false # Reached the bottom.
	elif vy > 0.0 and shaft and global_position.y >= shaft.top_y - 1.0:
		# Climbed out: step onto the rim.
		rappelling = false
		global_position = shaft.exit_point.global_position


func _look(delta_px: Vector2) -> void:
	if delta_px == Vector2.ZERO:
		return
	rotate_y(-delta_px.x * mouse_sensitivity)
	head.rotate_x(-delta_px.y * mouse_sensitivity)
	head.rotation.x = clampf(head.rotation.x, deg_to_rad(-85), deg_to_rad(85))
	if hiding:
		# Peering out through the vents: only a narrow view.
		var facing := hiding.global_rotation.y
		rotation.y = facing + clampf(angle_difference(facing, rotation.y), deg_to_rad(-35), deg_to_rad(35))
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-20), deg_to_rad(15))


func _update_stamina(delta: float, sprinting: bool) -> void:
	if sprinting:
		stamina = maxf(stamina - delta, 0.0)
		if stamina == 0.0:
			_exhausted = true
	else:
		stamina = minf(stamina + delta * stamina_regen, stamina_max)
		if _exhausted and stamina > stamina_max * 0.4:
			_exhausted = false


func _update_bob(delta: float) -> void:
	var speed := horizontal_speed()
	if is_on_floor() and speed > 0.3 and not external_control:
		_bob_time += delta * bob_frequency * (speed / walk_speed) * TAU
	else:
		_bob_time = lerpf(_bob_time, roundf(_bob_time / PI) * PI, 1.0 - exp(-6.0 * delta))
	head.position.y = _head_base_y + sin(_bob_time) * bob_amount
	head.position.x = cos(_bob_time * 0.5) * bob_amount * 0.6


func _update_light(delta: float) -> void:
	if Input.is_action_just_pressed("flashlight") and not hiding:
		set_light(not light_on)
	if light_on:
		battery = maxf(battery - delta / battery_seconds, 0.0)
		if battery == 0.0:
			set_light(false)
			battery_depleted.emit()
	var energy := light_energy
	if battery < 0.15:
		# Weak battery: dimmer and flickering.
		energy *= lerpf(0.35, 1.0, battery / 0.15)
		if randf() < 0.06:
			energy *= randf_range(0.0, 0.6)
	flashlight.light_energy = energy if light_on else 0.0


func is_hidden() -> bool:
	return hiding != null


## Steps into a hiding spot. The light goes off: a beam through the vents
## would give you away.
func enter_hiding(spot: HidingSpot) -> void:
	if hiding or spot.occupant:
		return
	set_light(false)
	hiding = spot
	$Collision.disabled = true
	global_position = spot.inside.global_position
	rotation.y = spot.global_rotation.y
	head.rotation.x = 0.0
	velocity = Vector3.ZERO
	spot.set_occupied(self)


## Gets into a vehicle. The vehicle places the subject each frame.
func enter_vehicle(v: Node3D) -> void:
	vehicle = v
	$Collision.disabled = true
	velocity = Vector3.ZERO


## Gets out at `at` (the vehicle has checked there is room).
func leave_vehicle(at: Vector3) -> void:
	vehicle = null
	global_position = at
	velocity = Vector3.ZERO
	$Collision.disabled = false


## Steps out, unless something is standing right outside. Returns success.
func leave_hiding() -> bool:
	if not hiding or hiding.exit_blocked():
		return false
	var spot := hiding
	hiding = null
	global_position = spot.exit_point.global_position
	$Collision.disabled = false
	spot.set_occupied(null)
	return true


func set_light(on: bool) -> void:
	if on and battery <= 0.0:
		return
	light_on = on
	flashlight.visible = on
	flashlight_toggled.emit(on)


func _flashlight_target() -> Transform3D:
	var t := camera.global_transform
	t.origin += t.basis * Vector3(-0.16, -0.16, -0.05) # Left wrist; the gun is in the right hand.
	return t


func _snap_flashlight() -> void:
	flashlight.global_transform = _flashlight_target()


func _follow_flashlight(delta: float) -> void:
	var target := _flashlight_target()
	var w := 1.0 - exp(-light_lag * delta)
	var q := flashlight.global_basis.get_rotation_quaternion().slerp(
			target.basis.get_rotation_quaternion(), w)
	flashlight.global_transform = Transform3D(Basis(q), target.origin)


## True if `point` is inside the wrist light's beam and not blocked by walls.
## Unclean use this to decide whether they are being watched in the light.
func is_point_lit(point: Vector3) -> bool:
	if not light_on:
		return false
	var origin := flashlight.global_position
	var to_point := point - origin
	var dist := to_point.length()
	if dist > flashlight.spot_range:
		return false
	var forward := -flashlight.global_basis.z
	if forward.angle_to(to_point) > deg_to_rad(flashlight.spot_angle):
		return false
	var query := PhysicsRayQueryParameters3D.create(origin, point, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()
