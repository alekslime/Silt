extends Node
## Automated check of the Watchers and the gathering. Run headless:
##   godot --headless --path . --fixed-fps 60 res://tests/watcher_test.tscn
## Exits with code 0 on success, 1 on failure.

const ROOM := preload("res://scenes/levels/test_room.tscn")

var room: Node
var player: Player
var director: UncleanDirector
var failures := 0


func _ready() -> void:
	room = ROOM.instantiate()
	room.get_node("%Director").enabled = false # Spawn by hand.
	add_child(room)
	player = room.get_node("%Player")
	director = room.get_node("%Director")
	_run.call_deferred()


func _check(name: String, ok: bool, detail := "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + ("" if detail == "" else "  (" + detail + ")"))
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _face(yaw: float, light := true) -> void:
	player.rotation.y = yaw
	player.get_node("Head").rotation.x = 0.0
	player.set_light(light)
	await _frames(3) # Let the lagging wrist light catch up.
	player.flashlight.global_transform = player._flashlight_target()


func _run() -> void:
	await room.ready_to_play
	var map := player.get_world_3d().navigation_map
	var nav_point := NavigationServer3D.map_get_closest_point(map, Vector3(0, 0, 4))
	_check("navmesh baked", nav_point.distance_to(Vector3(0, 0, 4)) < 0.6, str(nav_point))

	# Player at (0, 0, 17) faces -Z by default. Watcher 6 m ahead, in the beam.
	await _face(0.0)
	var w := director.spawn_at(Vector3(0, 0, 11))
	await _frames(5)
	var before := w.global_position
	await _frames(90)
	_check("frozen while seen in the light", w.global_position.distance_to(before) < 0.02,
			"moved %.3f m" % w.global_position.distance_to(before))
	_check("reports observed", w.observed)

	# Look away: it should come closer.
	await _face(PI)
	before = w.global_position
	await _frames(90)
	var advanced := before.distance_to(w.global_position)
	_check("moves while unseen", advanced > 1.0, "moved %.2f m" % advanced)

	# Face it again but with the light off: it is in the dark, so it still moves.
	w.global_position = Vector3(0, 0, 11)
	await _face(0.0, false)
	before = w.global_position
	await _frames(60)
	_check("moves in the dark even when looked at", before.distance_to(w.global_position) > 0.5,
			"moved %.2f m" % before.distance_to(w.global_position))

	# Close enough to see without light: freezes.
	w.global_position = Vector3(0, 0, 15.4)
	await _frames(5)
	before = w.global_position
	await _frames(60)
	_check("frozen when close, even in the dark", before.distance_to(w.global_position) < 0.02,
			"moved %.3f m" % before.distance_to(w.global_position))
	director.clear()
	await _frames(2)

	# Pathfinding: a Watcher behind Pillar1 must walk around it to reach the subject.
	await _face(0.0, true)
	player.global_position = Vector3(0, 0, 13)
	await _face(PI) # Back to the pillar so the Watcher is unseen.
	var p := director.spawn_at(Vector3(0, 0, 5.5))
	var reached := false
	for i in 60 * 15:
		await get_tree().physics_frame
		if p.flat_distance_to_player() < 2.0:
			reached = true
			break
	_check("walks around the pillar to the subject", reached,
			"%.2f m away" % p.flat_distance_to_player())
	director.clear()
	await _frames(2)

	# Gathering: three Watchers within reach → Lost after gather_time.
	var lost := [false]
	director.subject_lost.connect(func(): lost[0] = true)
	player.global_position = Vector3(0, 0, 0)
	await _frames(2)
	for a in [0.0, TAU / 3.0, 2.0 * TAU / 3.0]:
		director.spawn_at(Vector3(sin(a) * 1.4, 0, cos(a) * 1.4))
	await _frames(int(60 * director.gather_time * 0.5))
	_check("gathering builds up", director.gather > 0.3 and not lost[0], "gather %.2f" % director.gather)
	await _frames(int(60 * director.gather_time))
	_check("gathered subject is lost", lost[0])

	# Two Watchers are not enough.
	await _frames(10) # Level resets the run on Lost.
	director.clear()
	await _frames(2)
	player.global_position = Vector3(0, 0, 0)
	director.spawn_at(Vector3(1.3, 0, 0))
	director.spawn_at(Vector3(-1.3, 0, 0))
	await _frames(60 * 3)
	_check("two Watchers can't gather", director.gather == 0.0, "gather %.2f" % director.gather)
	director.clear()

	# Spawning stays out of view and respects the cap.
	director.enabled = true
	player.global_position = Vector3(0, 0, 17)
	await _face(0.0)
	var visible_spawns := 0
	for i in 12:
		var s := director.try_spawn()
		if s and player.camera.is_position_in_frustum(s.global_position + Vector3(0, 1.7, 0)):
			var q := PhysicsRayQueryParameters3D.create(player.camera.global_position,
					s.global_position + Vector3(0, 1.7, 0), 1)
			if player.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				visible_spawns += 1
	_check("spawns never appear on screen", visible_spawns == 0, "%d visible" % visible_spawns)
	director.max_watchers = director.watchers.size()
	_check("cap respected", director.try_spawn() == null)

	print("RESULT: %s" % ("ALL PASSED" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(0 if failures == 0 else 1)
