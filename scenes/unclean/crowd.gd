class_name Crowd
extends Node3D
## Hundreds of Unclean at once. Each figure is one instance in a MultiMesh
## plus a bare physics body (layer "unclean"), so the subject can't walk
## through them but there are no nodes per figure.
##
## They keep the Watchers' rule: a figure moves only while it is not being
## watched (on screen, in line of sight, and lit, or close, or within the
## dusk's own sight distance). Unwatched, an active figure walks straight
## toward the subject and stops at its own distance, some at arm's length;
## a dormant one only turns to face them. They walk around `obstacles`
## (world AABBs: buildings) rather than through them.
##
## The director counts figures within reach toward a gathering, the knife
## shoves them back, a pistol hit knocks one down, and a gunshot hurries
## them all for a while.

@export var mesh_scene: PackedScene = preload("res://assets/models/watcher.glb")
@export var skin: Material = preload("res://materials/unclean_skin.tres")
@export var capacity := 400
@export var speed := 1.8
@export var alert_speed := 3.2
@export var sight_distance := 28.0 ## Dusk: seen without the light inside this range.
@export var close_sight := 2.2
@export var los_checks_per_frame := 24
@export var obstacles: Array[AABB] = []
## While `waiting`, active figures don't come for the subject: they close in
## on `wait_center` and stand in a ring wait_radius..+8 m out. (The house is
## surrounded while the subject is inside it or underground.)
@export var waiting := false
@export var wait_center := Vector3.ZERO
@export var wait_radius := 16.0
## While set, dormant figures face this point instead of the subject (the
## rings in the Red world face the pillar). Vector3.INF for none.
@export var face_point := Vector3.INF

var player: Player
var count := 0
var moving := 0 ## Figures that moved this frame (for the sound).

var _pos := PackedVector3Array()
var _yaw := PackedFloat32Array()
var _hold := PackedFloat32Array()
var _down := PackedFloat32Array()
var _active := PackedByteArray()
var _los := PackedByteArray()
var _flare := PackedByteArray() ## 1 while a burning flare holds the figure.
var _bodies: Array[RID] = []
var _rest := PackedFloat32Array() ## Seconds since given rest; -1 for none.
var _pending := PackedFloat32Array() ## Seconds until given rest (a ripple); -1 for none.
var rested := 0 ## Given rest (Tears) so far.
var _sighs: Array[AudioStreamPlayer3D] = []
var _shape: RID
var _mm: MultiMesh
var _los_i := 0
var _alert := 0.0

@onready var shuffle: AudioStreamPlayer = $Shuffle


func _ready() -> void:
	add_to_group(&"crowd")
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = _find_mesh(mesh_scene.instantiate())
	_mm.instance_count = capacity
	_mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _mm
	mmi.material_override = skin
	mmi.top_level = true
	add_child(mmi)
	_shape = PhysicsServer3D.capsule_shape_create()
	PhysicsServer3D.shape_set_data(_shape, {"radius": 0.3, "height": 1.8})
	for k in 3:
		var a := AudioStreamPlayer3D.new()
		a.stream = preload("res://assets/audio/sigh.wav")
		a.unit_size = 4.0
		a.top_level = true
		add_child(a)
		_sighs.append(a)


func _exit_tree() -> void:
	clear()
	if _shape.is_valid():
		PhysicsServer3D.free_rid(_shape)


func _find_mesh(root: Node) -> Mesh:
	var m: Mesh = null
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		m = (mi as MeshInstance3D).mesh
		break
	root.free()
	return m


# --- Building the crowd ---------------------------------------------------------

## Adds one figure. `hold` is how close it comes; < 0 picks one at random.
func add_figure(pos: Vector3, active := false, hold := -1.0) -> int:
	if count >= capacity:
		return -1
	var i := count
	count += 1
	if hold < 0.0:
		# A quarter come to arm's length; the rest stand off and watch.
		hold = randf_range(0.9, 1.5) if randf() < 0.25 else randf_range(2.5, 7.0)
	_pos.append(pos)
	var yaw := randf() * TAU
	if face_point != Vector3.INF:
		yaw = atan2(-(face_point.x - pos.x), -(face_point.z - pos.z))
	_yaw.append(yaw)
	_hold.append(hold)
	_down.append(0.0)
	_active.append(1 if active else 0)
	_los.append(0)
	_flare.append(0)
	_rest.append(-1.0)
	_pending.append(-1.0)
	var body := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_add_shape(body, _shape, Transform3D(Basis(), Vector3(0, 0.9, 0)))
	PhysicsServer3D.body_set_collision_layer(body, 4)
	PhysicsServer3D.body_set_collision_mask(body, 0)
	PhysicsServer3D.body_set_space(body, get_world_3d().space)
	_bodies.append(body)
	_mm.visible_instance_count = count
	_place(i)
	return i


## Scatters `n` figures between radii r_min and r_max around `center`, at
## least `spacing` apart, outside obstacles and `clear_radius` from `clear_of`.
func add_ring(center: Vector3, r_min: float, r_max: float, n: int, spacing := 1.4,
		clear_of := Vector3.INF, clear_radius := 0.0, active := true) -> int:
	var added := 0
	var tries := 0
	while added < n and tries < n * 30:
		tries += 1
		var a := randf() * TAU
		var r := sqrt(randf_range(r_min * r_min, r_max * r_max))
		var p := center + Vector3(sin(a) * r, 0, cos(a) * r)
		if _blocked(p) or (clear_of != Vector3.INF and _flat(p, clear_of) < clear_radius):
			continue
		var ok := true
		for j in count:
			if _flat(_pos[j], p) < spacing:
				ok = false
				break
		if ok and add_figure(p, active) >= 0:
			added += 1
	return added


func activate_all() -> void:
	for i in count:
		_active[i] = 1


func clear() -> void:
	for b in _bodies:
		PhysicsServer3D.free_rid(b)
	_bodies.clear()
	count = 0
	_pos.clear()
	_yaw.clear()
	_hold.clear()
	_down.clear()
	_active.clear()
	_los.clear()
	_flare.clear()
	_rest.clear()
	_pending.clear()
	if _mm:
		_mm.visible_instance_count = 0


# --- What the director and the kit ask of it -------------------------------------

## How many figures a flare is holding right now.
func held_count() -> int:
	return _flare.count(1)


func count_near(p: Vector3, radius: float) -> int:
	var n := 0
	for i in count:
		# Only figures that have come alive take hold; still ones just stand.
		if _down[i] <= 0.0 and _active[i] == 1 and absf(_pos[i].y - p.y) < 1.5 and _flat(_pos[i], p) <= radius:
			n += 1
	return n


func nearest_distance(p: Vector3) -> float:
	var best := INF
	for i in count:
		if _down[i] <= 0.0:
			best = minf(best, _pos[i].distance_to(p))
	return best


## Cut free: figures within `radius` are thrown back and down.
func shove_near(center: Vector3, radius: float, distance: float, seconds: float) -> void:
	for i in count:
		var d := _pos[i] - center
		d.y = 0.0
		if d.length() <= radius:
			var dir := d.normalized() if d.length() > 0.01 else Vector3.FORWARD
			var to := _pos[i] + dir * distance
			if not _blocked(to):
				_pos[i] = to
			_knock(i, seconds)


## A bullet hit the body `rid`. Returns true if it was one of ours.
func hit(rid: RID, seconds: float) -> bool:
	var i := _bodies.find(rid)
	if i < 0:
		return false
	_knock(i, seconds)
	return true


## A Tears round hit the body `rid`: that one is given rest. Returns true if ours.
func rest_body(rid: RID) -> bool:
	var i := _bodies.find(rid)
	if i < 0:
		return false
	give_rest(i)
	return true


## It sighs, stops and crumbles; in a moment it is gone for good.
func give_rest(i: int) -> void:
	if _rest[i] >= 0.0:
		return
	_rest[i] = 0.0
	_active[i] = 0
	_down[i] = 9999.0
	rested += 1
	PhysicsServer3D.body_set_shape_disabled(_bodies[i], 0, true)
	var s: AudioStreamPlayer3D = _sighs[rested % _sighs.size()]
	s.global_position = _pos[i] + Vector3(0, 1.5, 0)
	s.play()


## Every figure is given rest, one after another outward from `origin` at
## `speed` metres a second: a whole ring letting go at once.
func rest_ripple(origin: Vector3, speed := 12.0) -> void:
	for i in count:
		if _rest[i] < 0.0 and _pending[i] < 0.0:
			_pending[i] = _flat(origin, _pos[i]) / speed


func is_resting(i: int) -> bool:
	return _rest[i] >= 0.0


## Moves figures by `offset` (riding a lift with the subject).
func shift(i: int, offset: Vector3) -> void:
	_pos[i] += offset
	_place(i)


func alert(seconds: float) -> void:
	_alert = maxf(_alert, seconds)


func position_of(i: int) -> Vector3:
	return _pos[i]


func is_down(i: int) -> bool:
	return _down[i] > 0.0


# --- Per frame -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if player == null:
		player = get_tree().get_first_node_in_group(&"player") as Player
		if player == null:
			return
	_alert = maxf(_alert - delta, 0.0)
	_refresh_los()
	var target := player.global_position
	var spd := alert_speed if _alert > 0.0 else speed
	var hash := _hash()
	moving = 0
	var near_moving := 0
	var i_r := count - 1
	while i_r >= 0: # Those given rest crumble, then go.
		if _pending[i_r] >= 0.0:
			_pending[i_r] -= delta
			if _pending[i_r] < 0.0:
				give_rest(i_r)
		if _rest[i_r] >= 0.0:
			_rest[i_r] += delta
			if _rest[i_r] > 2.4:
				_remove(i_r)
			else:
				_place(i_r)
		i_r -= 1
	for i in count:
		if _rest[i] >= 0.0:
			continue
		if _down[i] > 0.0:
			# Downed figures get up only when nobody is looking.
			if _observed(i):
				continue
			_down[i] -= delta
			if _down[i] <= 0.0:
				PhysicsServer3D.body_set_shape_disabled(_bodies[i], 0, false)
				_place(i)
			continue
		if _observed(i):
			continue
		var to := target - _pos[i]
		to.y = 0.0
		_yaw[i] = atan2(-to.x, -to.z) # The model faces -Z: turn it to the subject.
		if face_point != Vector3.INF and _active[i] == 0:
			var tf := face_point - _pos[i]
			_yaw[i] = atan2(-tf.x, -tf.z)
		var stop := _hold[i]
		if waiting:
			to = wait_center - _pos[i]
			to.y = 0.0
			stop = wait_radius + fmod(_hold[i] * 7.31, 8.0)
		var d := to.length()
		if _active[i] == 1 and d > stop:
			var step := to / d * minf(spd * delta, d - stop)
			step += _separation(i, hash) * delta
			var np := _pos[i] + step
			if _blocked(np):
				# Slide along the obstacle instead.
				np = _pos[i] + Vector3(step.x, 0, 0)
				if _blocked(np):
					np = _pos[i] + Vector3(0, 0, step.z)
					if _blocked(np):
						np = _pos[i]
			if np != _pos[i]:
				_pos[i] = np
				moving += 1
				if d < 30.0:
					near_moving += 1
		_place(i)
	_update_sound(delta, near_moving)


func _observed(i: int) -> bool:
	if _flare[i] == 1:
		return true # Held in a flare's light.
	var cam := player.camera
	var head := _pos[i] + Vector3(0, 1.5, 0)
	if not cam.is_position_in_frustum(head):
		return false
	var eye := cam.global_position
	var d := eye.distance_to(head)
	if d < close_sight:
		return true
	if _los[i] == 0:
		return false
	if d < sight_distance:
		return true
	# Further out, only the wrist light shows them.
	if not player.light_on:
		return false
	var fl := player.flashlight
	var to := head - fl.global_position
	return to.length() < fl.spot_range and (-fl.global_basis.z).angle_to(to) < deg_to_rad(fl.spot_angle)


## Line of sight is expensive; refresh a few figures each frame.
func _refresh_los() -> void:
	if count == 0:
		return
	var space := get_world_3d().direct_space_state
	var eye := player.camera.global_position
	var flares := Flare.any_burning(get_tree())
	if not flares and _flare.has(1):
		_flare.fill(0) # The last flare went out: all of them at once.
	for k in mini(los_checks_per_frame, count):
		_los_i = (_los_i + 1) % count
		var head := _pos[_los_i] + Vector3(0, 1.5, 0)
		var q := PhysicsRayQueryParameters3D.create(eye, head, 1)
		_los[_los_i] = 1 if space.intersect_ray(q).is_empty() else 0
		_flare[_los_i] = 1 if flares and Flare.holds(get_tree(), head) else 0


func _hash() -> Dictionary:
	var h := {}
	for i in count:
		var c := Vector2i(floori(_pos[i].x), floori(_pos[i].z))
		if h.has(c):
			h[c].append(i)
		else:
			h[c] = [i]
	return h


func _separation(i: int, hash: Dictionary) -> Vector3:
	var push := Vector3.ZERO
	var c := Vector2i(floori(_pos[i].x), floori(_pos[i].z))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var cell = hash.get(c + Vector2i(dx, dz))
			if cell == null:
				continue
			for j in cell:
				if j == i:
					continue
				var d: Vector3 = _pos[i] - _pos[j]
				d.y = 0.0
				var l := d.length()
				if l < 0.8 and l > 0.001:
					push += d / l * (0.8 - l) * 3.0
	return push


func _knock(i: int, seconds: float) -> void:
	_down[i] = seconds
	PhysicsServer3D.body_set_shape_disabled(_bodies[i], 0, true)
	_place(i)


func _remove(i: int) -> void:
	PhysicsServer3D.free_rid(_bodies[i])
	var last := count - 1
	if i != last:
		_pos[i] = _pos[last]
		_yaw[i] = _yaw[last]
		_hold[i] = _hold[last]
		_down[i] = _down[last]
		_active[i] = _active[last]
		_los[i] = _los[last]
		_flare[i] = _flare[last]
		_rest[i] = _rest[last]
		_pending[i] = _pending[last]
		_bodies[i] = _bodies[last]
	_pos.resize(last)
	_yaw.resize(last)
	_hold.resize(last)
	_down.resize(last)
	_active.resize(last)
	_los.resize(last)
	_flare.resize(last)
	_rest.resize(last)
	_pending.resize(last)
	_bodies.resize(last)
	count = last
	_mm.visible_instance_count = count
	if i < count:
		_place(i)


func _place(i: int) -> void:
	if _rest[i] >= 0.0:
		# Sighing out: the shoulders drop, the body settles, then crumbles away.
		var t := _rest[i]
		var sink := clampf((t - 0.8) / 1.6, 0.0, 1.0)
		var b := Basis(Vector3.UP, _yaw[i]) * Basis(Vector3.RIGHT, deg_to_rad(-12.0 * minf(t, 1.0)))
		b = b.scaled(Vector3(1.0 + sink * 0.3, maxf(1.0 - sink, 0.02), 1.0 + sink * 0.3))
		_mm.set_instance_transform(i, Transform3D(b, _pos[i]))
		return
	var basis := Basis(Vector3.UP, _yaw[i])
	if _down[i] > 0.0:
		basis = basis * Basis(Vector3.RIGHT, deg_to_rad(-84.0))
	_mm.set_instance_transform(i, Transform3D(basis, _pos[i]))
	PhysicsServer3D.body_set_state(_bodies[i], PhysicsServer3D.BODY_STATE_TRANSFORM,
			Transform3D(Basis(), _pos[i]))


func _update_sound(delta: float, near_moving: int) -> void:
	if shuffle == null:
		return
	var want := clampf(near_moving / 25.0, 0.0, 1.0)
	var cur := db_to_linear(shuffle.volume_db) if shuffle.playing else 0.0
	cur = lerpf(cur, want, 1.0 - exp(-6.0 * delta))
	if cur > 0.01 and not shuffle.playing:
		shuffle.play()
	elif cur <= 0.005 and shuffle.playing:
		shuffle.stop()
	shuffle.volume_db = linear_to_db(maxf(cur, 0.0001))


func _blocked(p: Vector3) -> bool:
	for box in obstacles:
		var b := box.grow(0.4)
		if p.x > b.position.x and p.x < b.end.x and p.z > b.position.z and p.z < b.end.z:
			return true
	return false


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
