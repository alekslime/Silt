class_name UncleanDirector
extends Node3D
## Runs the crowd. Watchers are added out of sight: a few at the start, one
## more each time the subject turns far enough to look away, and one every
## so often regardless. The count only goes up (until the run resets).
##
## Gathering: when `gather_count` or more Watchers stand within
## `grab_radius`, they take hold and `gather` rises toward 1; at 1 the
## subject is Lost. Breaking free (fewer close Watchers) lets it fall again.

signal subject_lost
signal watcher_spawned(w: Watcher)

@export var watcher_scene: PackedScene = preload("res://scenes/unclean/watcher.tscn")
@export var player_path: NodePath
@export var enabled := true ## Spawning on/off. Gathering always runs.
@export var start_count := 3
@export var max_watchers := 37 ## The Blue test's crowd.
@export var turn_spawn_degrees := 150.0
@export var spawn_interval := 30.0
@export var spawn_min_distance := 7.0
@export var spawn_max_distance := 18.0
@export var grab_radius := 1.9
@export var gather_count := 3
@export var gather_time := 3.5 ## Seconds held by a full gathering until Lost.
@export var separation_radius := 0.9
@export var noise_alert_seconds := 6.0
@export var noise_spawns := 1 ## Extra Watchers drawn in by a gunshot.

var player: Player
var watchers: Array[Watcher] = []
var gather := 0.0 ## 0..1
var close_count := 0

var _turned := 0.0
var _last_yaw := 0.0
var _timer := 0.0
var _lost := false
var _player_was_hidden := false
var _burst_target := 0
var _burst_interval := 1.0
var _burst_timer := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(&"unclean_director")
	player = get_node(player_path) as Player
	_last_yaw = player.rotation.y


## Called by the level once the navmesh is baked.
func start() -> void:
	_lost = false
	gather = 0.0
	_turned = 0.0
	_timer = 0.0
	_last_yaw = player.rotation.y
	if enabled:
		for i in start_count:
			try_spawn()


func clear() -> void:
	_burst_target = 0
	for w in watchers:
		w.queue_free()
	watchers.clear()
	gather = 0.0
	close_count = 0


func spawn_at(pos: Vector3) -> Watcher:
	var w := watcher_scene.instantiate() as Watcher
	w.player = player
	w.director = self
	# Place before entering the tree: added at the origin first, it could
	# overlap the subject for a frame and fling them out of the collision.
	w.position = to_local(pos)
	add_child(w)
	watchers.append(w)
	if player.is_hidden():
		w.start_search.call_deferred(player.hiding.exit_point.global_position)
	watcher_spawned.emit(w)
	return w


## Places a Watcher on the navmesh, at a distance, where the subject can't see.
func try_spawn() -> Watcher:
	if watchers.size() >= max_watchers:
		return null
	if player.is_rappelling() or player.external_control:
		return null # Hanging in a shaft: there's no floor of theirs to stand on.
	var map := get_world_3d().navigation_map
	var cam := player.camera
	var here := NavigationServer3D.map_get_closest_point(map, player.global_position)
	for attempt in 30:
		# Sample around the subject rather than over the whole map: a tunnel
		# is a sliver next to the plain above it.
		var ang := randf() * TAU
		var dist := randf_range(spawn_min_distance, spawn_max_distance)
		var p := NavigationServer3D.map_get_closest_point(map, here + Vector3(sin(ang), 0, cos(ang)) * dist)
		if absf(p.y - here.y) > 3.0:
			continue # Another level (the plain above a tunnel, say).
		var d := Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length()
		if d < spawn_min_distance or d > spawn_max_distance:
			continue
		var path := NavigationServer3D.map_get_path(map, p, here, true)
		if path.is_empty() or path[path.size() - 1].distance_to(here) > 1.5:
			continue # Can't walk to the subject from there.
		var head := p + Vector3(0, 1.7, 0)
		if cam.is_position_in_frustum(head):
			var q := PhysicsRayQueryParameters3D.create(cam.global_position, head, 1)
			if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				continue # It would pop in on screen.
		return spawn_at(p)
	return null


## A loud noise (a gunshot) at `pos`: every Watcher within `radius` hurries,
## and more are drawn in from out of sight.
func make_noise(pos: Vector3, radius: float) -> void:
	for w in watchers:
		if w.global_position.distance_to(pos) <= radius:
			w.alert(noise_alert_seconds)
	for c in crowds():
		c.alert(noise_alert_seconds)
	if enabled:
		for i in noise_spawns:
			try_spawn()


## A thrown object landed at `pos`: Watchers within `radius` go to it.
func make_lure(pos: Vector3, radius: float, seconds: float) -> void:
	for w in watchers:
		if not w.is_down() and w.global_position.distance_to(pos) <= radius:
			w.lure(pos, seconds)


## Watchers standing within `radius` of the subject (not the ones knocked
## down, and not ones on another level, like the floor below a shaft).
func watchers_near_player(radius: float) -> Array[Watcher]:
	var out: Array[Watcher] = []
	for w in watchers:
		if w.is_down() or absf(w.global_position.y - player.global_position.y) > 1.5:
			continue
		if w.flat_distance_to_player() <= radius:
			out.append(w)
	return out


## Crowds (hundreds of figures as one node) in the scene; they count toward
## gatherings like Watchers do.
func crowds() -> Array:
	return get_tree().get_nodes_in_group(&"crowd")


## Cut free: crowd figures in reach are thrown back too.
func shove_crowds(center: Vector3, radius: float, distance: float, seconds: float) -> void:
	for c in crowds():
		c.shove_near(center, radius, distance, seconds)


## A bullet hit a body that isn't a node: maybe a crowd figure.
func hit_crowd(rid: RID, seconds: float) -> bool:
	for c in crowds():
		if c.hit(rid, seconds):
			return true
	return false


## Brings the crowd up to `count`, one every `interval` seconds, out of sight.
## A Tears round hit `rid`: if it was a crowd figure, it is given rest.
func rest_crowd(rid: RID) -> bool:
	for c in crowds():
		if c.rest_body(rid):
			return true
	return false


func burst(count: int, interval := 1.0) -> void:
	_burst_target = mini(count, max_watchers)
	_burst_interval = interval
	_burst_timer = 0.0


## Breaks the crowd's hold: the gathering resets.
func break_hold() -> void:
	gather = 0.0


## Steering push away from nearby Watchers, so a crowd rings the subject
## instead of stacking on one spot.
func separation(w: Watcher) -> Vector3:
	var push := Vector3.ZERO
	for other in watchers:
		if other == w:
			continue
		var d := w.global_position - other.global_position
		d.y = 0.0
		var l := d.length()
		if l < separation_radius and l > 0.001:
			push += d / l * (1.0 - l / separation_radius)
	return push


## 0..1 for the head-camera signal breakup: near Watchers and gathering.
func signal_level() -> float:
	var nearest := INF
	for w in watchers:
		if w.is_down():
			continue
		nearest = minf(nearest, w.global_position.distance_to(player.global_position))
	for c in crowds():
		nearest = minf(nearest, c.nearest_distance(player.global_position))
	var proximity := clampf(1.0 - (nearest - 1.5) / 6.0, 0.0, 1.0) * 0.45
	return maxf(proximity, gather)


func _physics_process(delta: float) -> void:
	if not player or _lost:
		return
	_update_hiding()
	_update_spawning(delta)
	_update_gathering(delta)


func _update_hiding() -> void:
	var hidden := player.is_hidden()
	if hidden == _player_was_hidden:
		return
	_player_was_hidden = hidden
	for w in watchers:
		if hidden:
			w.start_search(player.hiding.exit_point.global_position)
		else:
			w.stop_search()


func _update_spawning(delta: float) -> void:
	if not enabled:
		return
	if watchers.size() < _burst_target:
		_burst_timer -= delta
		if _burst_timer <= 0.0:
			_burst_timer = _burst_interval
			try_spawn()
	_turned += absf(angle_difference(_last_yaw, player.rotation.y))
	_last_yaw = player.rotation.y
	if _turned >= deg_to_rad(turn_spawn_degrees):
		_turned = 0.0
		try_spawn()
	_timer += delta
	if _timer >= spawn_interval:
		_timer = 0.0
		try_spawn()


func _update_gathering(delta: float) -> void:
	# A hidden subject can't be gathered: the crowd has lost track of them.
	close_count = 0
	if not player.is_hidden():
		close_count = watchers_near_player(grab_radius).size()
		for c in crowds():
			close_count += c.count_near(player.global_position, grab_radius)
	if close_count >= gather_count:
		gather = minf(gather + delta / gather_time, 1.0)
	else:
		gather = maxf(gather - delta * 0.5, 0.0)
	if gather >= 1.0:
		_lost = true
		subject_lost.emit()
