class_name Tether
extends Node3D
## The 300 m cable from the mirror to the subject's harness.
##
## The cable is a polyline: points[0] is the mirror anchor, the rest are
## corners where the cable has wrapped around geometry. Each physics frame:
##   1. If the last fixed point can no longer see the harness, a corner is
##      added where the line of sight broke (wrapping).
##   2. If the cable has swung back past the last corner, it is removed
##      (unwrapping).
##   3. Length is the sum of the segments; past max_length the subject
##      cannot go further.
## Reeling (hold R) only starts once the subject has stood still for a
## moment, and stops the instant they move: Control cannot pull a moving
## subject (from the SCP-093 test logs). The reel pulls the subject back
## along the cable's path, corner by corner, to the mirror.

signal reel_started
signal reel_stopped(reason: StringName)
signal returned ## The subject reached the mirror while being reeled.
signal tugged(strength: float)
signal limit_reached
signal reel_refused(reason: String) ## R pressed while reeling can't happen (driving, up a tower).
signal line_cut ## The subject cut the rope: nothing can haul them up now.
signal held_by(holder: Node3D) ## A Still took hold of the rope.
signal let_go(holder: Node3D) ## ...and let go of it.

enum ReelState { IDLE, CHARGING, BLOCKED, REELING }

@export var player_path: NodePath
@export var anchor_path: NodePath
## Optional: where a haul ends when the anchor hangs over a hole (a winch
## pulley). The last stretch hoists straight up under the anchor until the
## feet clear this point's height, then pulls across onto it.
@export var return_path: NodePath
## What R says while the subject isn't clipped in (enabled = false).
@export var disabled_message := "THERE IS NO CABLE HERE — FIND THE MIRROR"
@export var max_length := 300.0
@export var reel_speed := 3.2
@export var still_time_to_reel := 0.6
@export var attach_offset := Vector3(0, 1.0, 0) ## Harness height above the player's feet.
@export var corner_clearance := 0.08
@export var return_distance := 1.2
@export_flags_3d_physics var collision_mask := 1
@export var cable_color := Color(0.42, 0.36, 0.18)
## When set, Control can't reel the subject in and says why (e.g. up a tower,
## where the cable runs down a lift shaft). Driving always blocks the reel.
@export var reel_lock := ""
## False in a world without the cable (Yellow): nothing is drawn, nothing
## holds the subject back, and the only way home is a mirror.
@export var enabled := true
@export var cut_message := "THE ROPE IS CUT — NOBODY CAN PULL YOU UP NOW"
## The Still can take hold of this rope (descents; not the old worlds).
## Each one holding it slows the haul and tugs the line now and then.
@export var can_be_held := false
@export var holder_drag := 1.2 ## Haul speed is divided by 1 + this per holder.
@export var holder_tug_every := Vector2(5.0, 10.0) ## Seconds between their tugs.
@export var holder_tug_strength := 3.5

var player: Player
var anchor: Node3D
var return_point: Node3D
var _over_landing := false ## Hauled clear of the landing: now only across and down.
var points: Array[Vector3] = []
var length := 0.0
var reel_state := ReelState.IDLE
var reel_charge := 0.0 ## 0..1 while CHARGING.
var at_limit := false
var cut := false ## Cut with the knife: the rope hangs where it was cut.
var cut_end := Vector3.ZERO ## Where the cut end lies.
var holders: Array[Node3D] = [] ## The Still with a hand on the rope.
var _holder_tug := 6.0
var _tug_sound: AudioStreamPlayer3D

var _normals: Array[Vector3] = [] # Bend axis at each point (zero for the anchor).
var _prev_attach := Vector3.ZERO
var _still_time := 0.0
var _hoisting := false
var _mesh := ImmediateMesh.new()
var _material := StandardMaterial3D.new()


func _ready() -> void:
	add_to_group(&"tether")
	process_physics_priority = 10 # After the player has moved this frame.
	player = get_node(player_path) as Player
	anchor = get_node(anchor_path) as Node3D
	if not return_path.is_empty():
		return_point = get_node(return_path) as Node3D

	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.albedo_color = cable_color
	add_child(mi)
	_tug_sound = AudioStreamPlayer3D.new()
	_tug_sound.stream = preload("res://assets/audio/rope_tug.wav")
	_tug_sound.unit_size = 6.0
	add_child(_tug_sound)
	reset.call_deferred()


func reset() -> void:
	points = [anchor.global_position]
	_normals = [Vector3.ZERO]
	_prev_attach = attach_position()
	length = _compute_length(_prev_attach)
	_set_reel_state(ReelState.IDLE)
	if player:
		player.external_control = false


func attach_position() -> Vector3:
	return player.global_position + attach_offset


func remaining() -> float:
	return maxf(max_length - length, 0.0)


func corner_count() -> int:
	return points.size() - 1


## Something on the other side pulls the cable. Yanks the subject toward
## the last fixed point of the cable: back the way they came.
func tug(strength := 4.0) -> void:
	if cut or not enabled or points.is_empty():
		return
	var last: Vector3 = points.back()
	var dir := last - attach_position()
	if not player.is_rappelling():
		dir.y = 0.0
	if dir.length() > 0.01:
		player.velocity += dir.normalized() * strength
	player.shake(clampf(strength / 8.0, 0.2, 0.8))
	_tug_sound.global_position = attach_position()
	_tug_sound.play()
	tugged.emit(strength)


## Haul speed, slowed by every hand on the rope.
func haul_speed() -> float:
	return reel_speed / (1.0 + holder_drag * holders.size())


func add_holder(n: Node3D) -> void:
	if holders.has(n):
		return
	holders.append(n)
	_holder_tug = randf_range(1.5, 3.0) # The first pull comes soon.
	held_by.emit(n)


func release(n: Node3D) -> void:
	if not holders.has(n):
		return
	holders.erase(n)
	let_go.emit(n)


## The point on the rope (anchor to harness) nearest `p`.
func closest_on_rope(p: Vector3) -> Vector3:
	var path := points.duplicate()
	path.append(attach_position())
	var best := path[0] as Vector3
	var best_d := INF
	for i in range(1, path.size()):
		var a: Vector3 = path[i - 1]
		var b: Vector3 = path[i]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var c := a + ab * t
		var d := c.distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = c
	return best


func distance_to_rope(p: Vector3) -> float:
	return closest_on_rope(p).distance_to(p)


## Cuts the rope at the harness. The cut end drops to the floor and stays
## there; the subject is free of the 300 metres, and of any way home.
func cut_line() -> void:
	if cut or not enabled:
		return
	if reel_state != ReelState.IDLE:
		_stop_reel(&"cut")
	cut = true
	for h in holders.duplicate():
		release(h)
	var a := attach_position()
	var q := PhysicsRayQueryParameters3D.create(a, a + Vector3.DOWN * 50.0, collision_mask)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	cut_end = hit.position + Vector3(0, 0.03, 0) if not hit.is_empty() else a
	player.harnessed = false
	player.external_control = false
	_draw()
	line_cut.emit()


func _physics_process(delta: float) -> void:
	if cut:
		if Input.is_action_just_pressed("reel"):
			reel_refused.emit(cut_message)
		return
	if not enabled:
		if Input.is_action_just_pressed("reel"):
			reel_refused.emit(disabled_message)
		_mesh.clear_surfaces()
		return
	if points.is_empty():
		return
	var a := attach_position()
	_update_holders(delta)
	_wrap(a)
	_unwrap(a)
	_update_reel(delta, a)
	_enforce_limit()
	_prev_attach = attach_position()
	length = _compute_length(_prev_attach)
	_draw()


func _update_holders(delta: float) -> void:
	for h in holders.duplicate():
		if not is_instance_valid(h):
			holders.erase(h)
	if holders.is_empty():
		return
	_holder_tug -= delta
	if _holder_tug <= 0.0:
		_holder_tug = randf_range(holder_tug_every.x, holder_tug_every.y) / sqrt(holders.size())
		tug(holder_tug_strength * (1.0 + 0.3 * (holders.size() - 1)))


# --- Wrapping -------------------------------------------------------------

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, collision_mask)
	q.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)


func _wrap(a: Vector3) -> void:
	for _i in 4: # At most a few new corners per frame.
		var last: Vector3 = points.back()
		var hit := _ray(last, a)
		if hit.is_empty():
			return
		var lo := _prev_attach
		if not _ray(last, lo).is_empty():
			# No visible previous position, e.g. after a teleport: there is no
			# edge to wrap around, so let the cable pass through until line of
			# sight comes back.
			return
		# Binary search for where line of sight broke.
		var hi := a
		for _j in 10:
			var mid := lo.lerp(hi, 0.5)
			if _ray(last, mid).is_empty():
				lo = mid
			else:
				hi = mid
		var graze := _ray(last, hi)
		if graze.is_empty():
			return
		# The graze point sits on the blocking face just past its edge. Push the
		# corner off the face and sideways, perpendicular to the grazing line,
		# toward the side that could still see the harness; that is away
		# from the obstacle, so the next segment clears this edge.
		# Works for any edge: a pillar's side, a doorframe, the lip of a shaft.
		var along := hi - last
		var side := lo - hi
		if along.length() > 0.0001:
			along = along.normalized()
			side -= along * side.dot(along)
		var corner: Vector3 = graze.position + graze.normal * corner_clearance * 0.5
		if side.length() > 0.00001:
			corner += side.normalized() * corner_clearance * 1.5
		if corner.distance_to(last) < 0.2:
			return # Degenerate: same edge again. Let the cable clip slightly.
		_add_point(corner, a)


func _add_point(corner: Vector3, a: Vector3) -> void:
	var prev: Vector3 = points.back()
	points.append(corner)
	var n := (corner - prev).cross(a - corner)
	_normals.append(n.normalized() if n.length() > 0.0001 else Vector3.ZERO)


func _unwrap(a: Vector3) -> void:
	while points.size() > 1:
		var c: Vector3 = points[-1]
		var p: Vector3 = points[-2]
		# The cable unwraps once it has swung back past the corner: the bend
		# now turns the other way around the same axis.
		var n: Vector3 = _normals[-1]
		var swung_back := n == Vector3.ZERO or (c - p).cross(a - c).dot(n) < 0.0
		# Folded back on itself (up a lift shaft and down again): it can't
		# hold on the corner either.
		swung_back = swung_back or (c - p).angle_to(a - c) > deg_to_rad(100.0)
		if swung_back and _ray(p, a).is_empty():
			points.pop_back()
			_normals.pop_back()
		else:
			return


## Pulls the cable taut: drops every corner whose neighbours can see each
## other, and corners the harness can see past. Used while something carries
## the subject (a lift), when the cable is drawn after them, not walked.
func tighten() -> void:
	var a := attach_position()
	var i := 1
	while i < points.size():
		var nxt: Vector3 = points[i + 1] if i + 1 < points.size() else a
		var p: Vector3 = points[i - 1]
		var d := (nxt - p).normalized() * 0.05
		var up := Vector3(0, 0.04, 0) # Corners hug surfaces; don't graze them.
		if _ray(p + d + up, nxt - d + up).is_empty():
			points.remove_at(i)
			_normals.remove_at(i)
		else:
			i += 1


## The cable's length if the subject's feet were at `feet` (same corners).
func length_at(feet: Vector3) -> float:
	return _compute_length(feet + attach_offset)


func _compute_length(a: Vector3) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	var last: Vector3 = points.back()
	return total + last.distance_to(a)


func _enforce_limit() -> void:
	var a := attach_position()
	var l := _compute_length(a)
	var was := at_limit
	at_limit = l >= max_length - 0.05
	if l <= max_length:
		if at_limit and not was:
			limit_reached.emit()
		return
	var last: Vector3 = points.back()
	var dir := last - a
	if not player.is_rappelling():
		dir.y = 0.0 # On foot the cable holds you back, it doesn't lift you.
	if dir.length() < 0.001:
		return
	dir = dir.normalized()
	player.global_position += dir * (l - max_length)
	var outward_speed := player.velocity.dot(-dir)
	if outward_speed > 0.0:
		player.velocity += dir * outward_speed
	if not was:
		limit_reached.emit()


# --- Reel -----------------------------------------------------------------

func _set_reel_state(s: ReelState) -> void:
	reel_state = s
	if s != ReelState.CHARGING:
		reel_charge = 0.0


var _refused_hold := false


func _update_reel(delta: float, a: Vector3) -> void:
	var holding := Input.is_action_pressed("reel") and not player.is_hidden()
	var lock := "THE WINCH CAN'T HAUL A MOVING VEHICLE — GET OUT FIRST" if player.vehicle else reel_lock
	if holding and lock != "":
		if not _refused_hold: # Once per press of R.
			_refused_hold = true
			reel_refused.emit(lock)
		holding = false
	if not Input.is_action_pressed("reel"):
		_refused_hold = false
	var moving := player.wants_to_move()

	if reel_state == ReelState.REELING:
		if moving or not holding:
			_stop_reel(&"moved" if moving else &"released")
			return
		# Pulled along the cable's path, up shafts included.
		var target: Vector3 = points.back()
		var to_target := target - a
		var flat := Vector2(to_target.x, to_target.z).length()
		# Hanging below an edge (the lip of a shaft): hoist straight up until
		# the feet clear it, then let go of that corner.
		if points.size() > 1 and flat < 1.2 and (_hoisting or to_target.y > 0.3):
			_hoisting = true
			if a.y >= target.y + attach_offset.y + 0.4: # Feet clear of the lip.
				_hoisting = false
				points.pop_back()
				_normals.pop_back()
				return
			player.external_velocity = (Vector3.UP * 1.0 + Vector3(to_target.x, 0, to_target.z) * 0.5) \
					.normalized() * haul_speed()
			return
		if points.size() == 1 and return_point:
			# Hanging under the pulley: straight up until the feet clear the
			# landing, drawn in under the anchor; then across onto it.
			var land := return_point.global_position
			var feet := player.global_position
			if feet.y < land.y + 0.15 and not _over_landing:
				var under := Vector3(target.x - feet.x, 0, target.z - feet.z)
				player.external_velocity = Vector3.UP * haul_speed() + under.limit_length(1.0) * 1.5
				return
			_over_landing = true
			var across := Vector3(land.x - feet.x, 0, land.z - feet.z)
			if across.length() < 0.3:
				if not player.is_on_floor():
					player.external_velocity = Vector3.DOWN * 2.0 # Set down on the boards first.
					return
				player.rappelling = false # Lifted off the floor inside a shaft counts as hanging.
				_stop_reel(&"returned")
				returned.emit()
				return
			player.external_velocity = across.normalized() * haul_speed() * 0.6 + Vector3.DOWN * 0.5
			return
		if points.size() == 1:
			to_target.y = 0.0 # The last stretch is along the ground to the mirror.
			if to_target.length() < return_distance:
				_stop_reel(&"returned")
				returned.emit()
				return
			# Dragged over the ground: keep the feet on it, and haul them over
			# anything in the way (the rim of a hole, a rock).
			var v := to_target.normalized() * haul_speed()
			v.y = haul_speed() * 0.8 if player.is_on_wall() else -2.0
			player.external_velocity = v
			return
		elif to_target.length() < 0.6 or (not _hoisting and _ray(points[-2], a).is_empty()):
			# Reached the corner, or rounded it: the body can't touch a corner
			# that hugs a wall, but once the point before it is in view the
			# cable runs straight past it.
			points.pop_back()
			_normals.pop_back()
			return
		player.external_velocity = to_target.normalized() * haul_speed()
		return

	if not holding:
		_still_time = 0.0
		_set_reel_state(ReelState.IDLE)
		return
	if moving or player.horizontal_speed() > 0.25:
		_still_time = 0.0
		_set_reel_state(ReelState.BLOCKED)
		return
	_still_time += delta
	_set_reel_state(ReelState.CHARGING)
	reel_charge = clampf(_still_time / still_time_to_reel, 0.0, 1.0)
	if _still_time >= still_time_to_reel:
		_set_reel_state(ReelState.REELING)
		_hoisting = false
		player.external_control = true
		reel_started.emit()


func _stop_reel(reason: StringName) -> void:
	_over_landing = false
	player.external_control = false
	player.external_velocity = Vector3.ZERO
	_still_time = 0.0
	_set_reel_state(ReelState.IDLE)
	reel_stopped.emit(reason)


# --- Drawing --------------------------------------------------------------

func _draw() -> void:
	_mesh.clear_surfaces()
	var path := points.duplicate()
	if cut:
		path.append(cut_end) # Lying where it fell.
	else:
		# The visible end hangs from the harness, a little below and behind the view.
		path.append(player.global_position + Vector3(0, 0.85, 0) + player.global_basis.z * 0.25)
	_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, _material)
	for i in range(1, path.size()):
		var from: Vector3 = path[i - 1]
		var to: Vector3 = path[i]
		var seg_len := from.distance_to(to)
		var steps := clampi(int(seg_len), 1, 24)
		var sag := minf(0.5, seg_len * 0.03)
		for k in steps + (1 if i == path.size() - 1 else 0):
			var t := float(k) / steps
			var pos := from.lerp(to, t)
			pos.y = maxf(pos.y - sin(PI * t) * sag, 0.03)
			_mesh.surface_add_vertex(pos)
	_mesh.surface_end()
