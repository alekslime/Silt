class_name Giant
extends Node3D
## The Unburied: an Unclean that carried so much it grew. It rises out of the
## sand from the waist, over a hundred metres tall, and drags itself across
## the dunes on arms half as long again.
##
## It sees from its head. A subject in the open, not hidden by a dune or a
## ruin, slowly draws its attention; moving draws it faster, a gunshot at
## once. When its attention is full it raises a hand over where it saw the
## subject. The hand follows, slower than a walk, and comes down when it's
## over them or when it tires of waiting: standing still is death, a sprint
## escapes. Under the hand is death unless a roof stands between. Nearby,
## the ground throws you.
##
## The model is a set of separate parts (giant.glb) posed here every frame:
## the torso leans from the base, the head looks, the arms are two-bone IK.

signal slammed(point: Vector3)
signal crushed ## The subject was under the hand.
signal noticed ## Attention full: a hand is rising.

enum Arm { PLANTED, STEPPING, RISING, HOVER, FALLING }

@export var passive := false ## Scenery: crawls its route, never senses or attacks.
@export var size := 1.4 ## Scales the whole body; lengths below are at size 1.
@export var upper_len := 55.0
@export var fore_len := 50.0
@export var crawl_speed := 1.4
@export var hunt_speed := 2.8
@export var turn_rate := 7.0 ## Degrees per second.
@export var attack_range := 130.0 ## From a shoulder, flat.
@export var hover_height := 70.0
@export var hover_speed := 1.8 ## How fast a raised hand follows. A walk is 2.6, a sprint 4.6.
@export var hover_min := 1.2 ## A raised hand waits at least this long.
@export var hover_time := 3.6 ## Longest a hand waits before it comes down anyway.
@export var fall_time := 0.8
@export var crush_radius := 11.0
@export var knock_radius := 40.0
@export var sight_range := 700.0
@export var lean_degrees := 24.0
@export var sink := 8.0 ## How deep the base sits below the sand.
@export var head_scale := 1.35
@export var route: PackedVector3Array ## Waypoints it crawls between when not hunting.
@export var skin: Material
@export var rot: Material

var player: Player
var awareness := 0.0
var awareness_scale := 1.0
var blind := false ## A sandstorm: it can't see.
var sees_player := false
var looking_at_player := false ## Head turned to the subject (also when passive).
var yaw := 0.0

var _route_i := 0
var _cooldown := 0.0
var _shoulder_local := [Vector3(-30, 54, -2), Vector3(30, 54, -2)]
var _arms := [{}, {}]
var _head_dir := Vector3.FORWARD
var _last_seen := Vector3.ZERO
var _body := Transform3D()
var _decal: Decal
var _dust: GPUParticles3D

@onready var model: Node3D = $Model
@onready var torso: Node3D = $Model/Torso
@onready var head: Node3D = $Model/Head
@onready var uppers := [$Model/UpperArmL, $Model/UpperArmR]
@onready var fores := [$Model/ForearmL, $Model/ForearmR]
@onready var hands := [$Model/HandL, $Model/HandR]
@onready var snd_breath: AudioStreamPlayer3D = $Breath
@onready var snd_rumble: AudioStreamPlayer3D = $Rumble
@onready var snd_slam: AudioStreamPlayer3D = $Slam
@onready var snd_thud: AudioStreamPlayer3D = $Thud


func _ready() -> void:
	yaw = rotation.y
	rotation = Vector3.ZERO
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if skin:
			m.set_surface_override_material(0, skin)
		if rot and m.mesh.get_surface_count() > 1:
			m.set_surface_override_material(1, rot)
		m.top_level = true
		m.layers = 2 # Kept out of its own shadow decal.
	_make_decal()
	_make_dust()
	teleport.call_deferred(global_position, yaw) # After the terrain's collision exists.


## Puts it somewhere at once, hands planted in front of it.
func teleport(pos: Vector3, new_yaw: float) -> void:
	global_position = pos
	yaw = new_yaw
	_place_body(0.0, true)
	for i in 2:
		var p := _ground(_shoulder_flat(i) + _forward() * 55.0 * size + _side() * (i * 2 - 1) * 12.0 * size)
		_arms[i] = {"state": Arm.PLANTED, "plant": p, "from": p, "to": p, "t": 0.0, "pos": p}
	_head_dir = _forward()
	_pose(0.0)


func _physics_process(delta: float) -> void:
	if _arms[0].is_empty():
		return
	if player == null:
		player = get_tree().get_first_node_in_group(&"player") as Player
		if player == null:
			return
	_cooldown = maxf(_cooldown - delta, 0.0)
	if not passive:
		_sense(delta)
	_move(delta)
	_update_arms(delta)
	_pose(delta)


func is_attacking() -> bool:
	for a in _arms:
		if a.state in [Arm.RISING, Arm.HOVER, Arm.FALLING]:
			return true
	return false


func is_hunting() -> bool:
	return not passive and awareness > 0.35


## A loud noise (a gunshot) at `where`.
func hear(where: Vector3, loudness := 0.6) -> void:
	if passive:
		return
	if where.distance_to(global_position) < sight_range:
		awareness = minf(awareness + loudness, 1.0)
		_last_seen = where


# --- Senses -------------------------------------------------------------------

func head_position() -> Vector3:
	return head.global_transform * Vector3(0, 12, -6)


func _sense(delta: float) -> void:
	# Attention can be full without sight (a gunshot): then it strikes where it heard.
	if awareness >= 1.0 and _cooldown <= 0.0 and not is_attacking():
		var i := _nearer_arm(_last_seen)
		if _flat(_shoulder(i), _last_seen) < attack_range:
			_start_attack(i)
	sees_player = not blind and _can_see_player()
	if sees_player:
		_last_seen = player.global_position
		var speed := clampf(player.horizontal_speed() / player.walk_speed, 0.0, 2.0)
		var dist := head_position().distance_to(player.global_position)
		var rate := (0.05 + 0.1 * speed) * clampf(1.4 - dist / sight_range, 0.3, 1.4)
		awareness = minf(awareness + rate * awareness_scale * delta, 1.0)
	else:
		awareness = maxf(awareness - 0.06 * delta, 0.0)


func _can_see_player() -> bool:
	var eye := head_position()
	var chest := player.global_position + Vector3(0, 1.2, 0)
	if eye.distance_to(chest) > sight_range:
		return false
	var q := PhysicsRayQueryParameters3D.create(eye, chest, 1)
	q.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# --- Body -----------------------------------------------------------------------

func _forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func _side() -> Vector3:
	return Vector3(cos(yaw), 0, -sin(yaw))


func _move(delta: float) -> void:
	var goal: Vector3
	var speed := crawl_speed
	if is_hunting():
		goal = _last_seen
		speed = hunt_speed
		# Close enough to reach: stop and use the hands.
		if _flat(global_position, goal) < attack_range * 0.7:
			speed = 0.0
	elif route.size() > 0:
		goal = route[_route_i]
		if _flat(global_position, goal) < 30.0:
			_route_i = (_route_i + 1) % route.size()
	else:
		speed = 0.0
		goal = global_position + _forward()
	if is_attacking():
		speed *= 0.4
	var to := goal - global_position
	var want := atan2(-to.x, -to.z)
	yaw = rotate_toward(yaw, want, deg_to_rad(turn_rate) * delta)
	# It only moves forward, and slower while turning hard.
	var facing := clampf(_forward().dot(Vector3(to.x, 0, to.z).normalized()), 0.0, 1.0)
	global_position += _forward() * speed * facing * delta
	_place_body(delta, false)


func _place_body(delta: float, snap: bool) -> void:
	var g := _ground(global_position).y - sink * size
	global_position.y = g if snap else lerpf(global_position.y, g, 1.0 - exp(-0.5 * delta))
	var breathe := sin(Time.get_ticks_msec() / 1000.0 * TAU / 6.0) * 0.6
	var basis := (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -deg_to_rad(lean_degrees + breathe))) \
			.scaled_local(Vector3.ONE * size)
	_body = Transform3D(basis, global_position)


func _shoulder(i: int) -> Vector3:
	return _body * _shoulder_local[i]


func _shoulder_flat(i: int) -> Vector3:
	var s := _shoulder(i)
	return Vector3(s.x, 0, s.z)


func _nearer_arm(p: Vector3) -> int:
	return 0 if _flat(_shoulder(0), p) < _flat(_shoulder(1), p) else 1


# --- Arms ----------------------------------------------------------------------

func _update_arms(delta: float) -> void:
	for i in 2:
		var a: Dictionary = _arms[i]
		var other: Dictionary = _arms[1 - i]
		match a.state:
			Arm.PLANTED:
				a.pos = a.plant
				# Dragged behind the shoulder or out of reach: take a new hold.
				var local: Vector3 = _body.affine_inverse() * a.plant
				var reach: float = _shoulder(i).distance_to(a.plant)
				if (local.z > 5.0 or reach > (upper_len + fore_len - 8.0) * size) and other.state == Arm.PLANTED:
					var ahead := _shoulder_flat(i) + _forward() * 60.0 * size + _side() * (i * 2 - 1) * 14.0 * size
					a.from = a.plant
					a.to = _ground(ahead)
					a.t = 0.0
					a.state = Arm.STEPPING
			Arm.STEPPING:
				a.t += delta / 2.4
				var t := minf(a.t, 1.0)
				var arc := sin(t * PI) * 28.0 * size
				a.pos = a.from.lerp(a.to, smoothstep(0.0, 1.0, t)) + Vector3.UP * arc
				if a.t >= 1.0:
					a.plant = a.to
					a.state = Arm.PLANTED
					_impact(a.plant, false)
			Arm.RISING:
				a.t += delta / 1.0
				a.pos = a.from.lerp(a.to, smoothstep(0.0, 1.0, minf(a.t, 1.0)))
				if a.t >= 1.0:
					a.state = Arm.HOVER
					a.t = 0.0
					a.pos = a.to
					snd_rumble.global_position = _ground(a.pos)
					snd_rumble.play()
			Arm.HOVER:
				a.t += delta
				var follow := _last_seen if not sees_player else player.global_position
				var goal := Vector3(follow.x, 0, follow.z)
				var cur := Vector3(a.pos.x, 0, a.pos.z)
				cur = cur.move_toward(goal, hover_speed * delta)
				a.pos = Vector3(cur.x, _ground(cur).y + hover_height, cur.z)
				snd_rumble.global_position = _ground(a.pos)
				var over := sees_player and _flat(a.pos, player.global_position) < 2.0
				if (over and a.t > hover_min) or a.t >= hover_time:
					a.state = Arm.FALLING
					a.t = 0.0
					a.from = a.pos
					a.to = _ground(a.pos)
			Arm.FALLING:
				a.t += delta / fall_time
				var t := minf(a.t, 1.0)
				a.pos = a.from.lerp(a.to, t * t)
				if a.t >= 1.0:
					a.plant = a.to
					a.state = Arm.PLANTED
					_slam(a.to)
		_update_decal()


func _start_attack(i: int) -> void:
	var a: Dictionary = _arms[i]
	a.state = Arm.RISING
	a.from = a.pos
	a.to = _hover_point(i) # Over where it noticed the subject.
	a.t = 0.0
	noticed.emit()


func _hover_point(i: int) -> Vector3:
	var p := _last_seen
	var g := _ground(p)
	return Vector3(p.x, g.y + hover_height, p.z)


func _slam(at: Vector3) -> void:
	snd_rumble.stop()
	_impact(at, true)
	awareness = 0.6
	_cooldown = 3.0
	slammed.emit(at)
	if player == null:
		return
	var d := _flat(at, player.global_position)
	if d < crush_radius and _under_open_sky(player.global_position):
		crushed.emit()
	elif d < knock_radius:
		var k := 1.0 - d / knock_radius
		var away := player.global_position - at
		away.y = 0.0
		player.velocity += away.normalized() * 9.0 * k + Vector3.UP * 3.0 * k
		player.stamina = maxf(player.stamina - player.stamina_max * 0.5 * k, 0.0)


func _under_open_sky(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 60, 0), p + Vector3(0, 1.0, 0), 1)
	q.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## A hand meeting the ground: dust, sound, the ground shaking under the subject.
func _impact(at: Vector3, slam: bool) -> void:
	var puff := _dust.duplicate() as GPUParticles3D
	get_parent().add_child(puff)
	puff.global_position = at
	puff.amount = 48 if slam else 16
	puff.emitting = true
	get_tree().create_timer(6.0).timeout.connect(puff.queue_free)
	var snd := snd_slam if slam else snd_thud
	snd.global_position = at
	snd.play()
	if player:
		var d := at.distance_to(player.global_position)
		var amount := (1.1 if slam else 0.45) * clampf(1.0 - d / (220.0 if slam else 160.0), 0.0, 1.0)
		player.shake(amount)


# --- Posing ----------------------------------------------------------------------

func _pose(delta: float) -> void:
	torso.global_transform = _body
	var neck := _body * Vector3(0, 70, -6)
	var want := _forward() + Vector3(0, -0.35, 0)
	looking_at_player = player != null and (is_hunting() or (passive and awareness > 0.0))
	if looking_at_player:
		want = (player.global_position - neck).normalized()
	_head_dir = _head_dir.slerp(want.normalized(), 1.0 - exp(-0.8 * delta)) if delta > 0.0 else want.normalized()
	head.global_transform = Transform3D(_look(_head_dir, Vector3.UP).scaled_local(Vector3.ONE * head_scale * size), neck)
	for i in 2:
		var a: Dictionary = _arms[i]
		var fwd := Vector3(a.pos.x, 0, a.pos.z) - _shoulder_flat(i)
		if fwd.length() < 1.0:
			fwd = _forward()
		fwd = fwd.normalized()
		var lifted: bool = a.state != Arm.PLANTED
		var wrist: Vector3 = a.pos - fwd * 8.0 * size + Vector3.UP * 2.4 * size
		_pose_arm(i, wrist, fwd, 0.35 if lifted else 0.05)


func _pose_arm(i: int, wrist: Vector3, fwd: Vector3, pitch: float) -> void:
	var s := _shoulder(i)
	var l1 := upper_len * size
	var l2 := fore_len * size
	var to := wrist - s
	var d := clampf(to.length(), absf(l1 - l2) + 1.0, l1 + l2 - 0.1)
	var dir := to.normalized()
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(l1 * l1 - along * along, 0.0))
	var pole := Vector3.UP * 0.7 + _side() * (i * 2 - 1)
	pole = (pole - dir * pole.dot(dir)).normalized()
	var elbow := s + dir * along + pole * h
	var w := s + dir * d
	var k := Vector3.ONE * size
	uppers[i].global_transform = Transform3D(_look(elbow - s, pole).scaled_local(k), s)
	fores[i].global_transform = Transform3D(_look(w - elbow, pole).scaled_local(k), elbow)
	var hand_dir := (fwd + Vector3.DOWN * pitch).normalized()
	hands[i].global_transform = Transform3D(_look(hand_dir, Vector3.UP).scaled_local(k), w)


func _look(dir: Vector3, up: Vector3) -> Basis:
	if dir.length() < 0.001:
		return Basis()
	var n := dir.normalized()
	if absf(n.dot(up.normalized())) > 0.98:
		up = _forward()
	return Basis.looking_at(n, up)


# --- Effects -------------------------------------------------------------------

func _make_decal() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.9))
	g.set_color(1, Color(0, 0, 0, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 64
	tex.height = 64
	_decal = Decal.new()
	_decal.texture_albedo = tex
	_decal.size = Vector3(26, 160, 26)
	_decal.top_level = true
	_decal.cull_mask = 1
	_decal.visible = false
	add_child(_decal)


func _update_decal() -> void:
	var show := false
	for a in _arms:
		if a.state in [Arm.RISING, Arm.HOVER, Arm.FALLING]:
			var g := _ground(a.pos)
			_decal.global_position = g + Vector3(0, 70, 0)
			var height: float = clampf((a.pos.y - g.y) / hover_height, 0.0, 1.0)
			var strength := 1.0 - height * 0.6
			if a.state == Arm.RISING:
				strength *= minf(a.t, 1.0)
			_decal.modulate = Color(1, 1, 1, strength)
			var s := lerpf(18.0, 34.0, height) * size
			_decal.size = Vector3(s, 160, s)
			show = true
	_decal.visible = show


func _make_dust() -> void:
	_dust = GPUParticles3D.new()
	_dust.one_shot = true
	_dust.emitting = false
	_dust.explosiveness = 0.9
	_dust.lifetime = 5.0
	_dust.top_level = true
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 9.0
	pm.direction = Vector3.UP
	pm.spread = 70.0
	pm.initial_velocity_min = 4.0
	pm.initial_velocity_max = 14.0
	pm.gravity = Vector3(0, -1.5, 0)
	pm.damping_min = 1.5
	pm.damping_max = 3.0
	pm.scale_min = 1.0
	pm.scale_max = 2.2
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.8))
	fade.set_color(1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	_dust.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(9, 9)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.82, 0.66, 0.44, 0.7)
	quad.material = mat
	_dust.draw_pass_1 = quad
	add_child(_dust)


# --- Helpers ---------------------------------------------------------------------

func _ground(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 300, p.z), Vector3(p.x, -100, p.z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector3(p.x, 0, p.z)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
