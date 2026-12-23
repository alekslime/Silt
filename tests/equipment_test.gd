extends Node
## Automated check of the pistol, knife struggle and pickups. Run headless:
##   godot --headless --path . --fixed-fps 60 res://tests/equipment_test.tscn
## Exits with code 0 on success, 1 on failure.

const ROOM := preload("res://scenes/levels/test_room.tscn")

var room: Node
var player: Player
var eq: Equipment
var director: UncleanDirector
var failures := 0


func _ready() -> void:
	room = ROOM.instantiate()
	room.get_node("%Director").enabled = false
	add_child(room)
	player = room.get_node("%Player")
	eq = player.equipment
	director = room.get_node("%Director")
	_run.call_deferred()


func _check(name: String, ok: bool, detail := "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + ("" if detail == "" else "  (" + detail + ")"))
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _face(yaw: float, pitch := 0.0) -> void:
	player.rotation.y = yaw
	player.head.rotation.x = pitch
	await _frames(2)
	player.flashlight.global_transform = player._flashlight_target()
	await _frames(1)


func _tap(action: String) -> void:
	Input.action_press(action)
	await get_tree().physics_frame
	Input.action_release(action)
	await get_tree().physics_frame


func _surround(center: Vector3) -> void:
	for a in [0.0, TAU / 3.0, 2.0 * TAU / 3.0]:
		director.spawn_at(center + Vector3(sin(a) * 1.4, 0, cos(a) * 1.4))
	await _frames(3)


func _run() -> void:
	await room.ready_to_play
	_check("starts with the pistol and 24 rounds", eq.has_pistol and eq.rounds == 24)
	_check("starts without the knife", not eq.has_knife)

	# --- Shooting a Watcher -------------------------------------------------
	await _face(0.0)
	var w := director.spawn_at(Vector3(0, 0, 11))
	await _frames(3)
	eq.knockdown_seconds = 1.0
	eq.try_fire()
	await _frames(20)
	_check("a hit knocks the Watcher down", w.is_down())
	_check("one round spent", eq.rounds == 23, str(eq.rounds))
	_check("noise alerts nearby Watchers", w.alert_time > 0.0, "%.1f s" % w.alert_time)

	eq.try_fire() # 20 frames is 0.33 s, inside the 0.4 s cooldown.
	_check("cooldown blocks rapid fire", eq.rounds == 23, str(eq.rounds))

	await _frames(120) # Past the 1 s knockdown, still in the beam.
	_check("stays down while watched", w.is_down())
	await _face(PI)
	await _frames(3)
	_check("gets up once unseen", not w.is_down())
	director.clear()
	await _frames(2)

	# --- Missing ----------------------------------------------------------
	await _face(0.0)
	var miss := director.spawn_at(Vector3(4, 0, 11))
	await _frames(30)
	eq.try_fire()
	await _frames(3)
	_check("a miss doesn't knock anyone down", not miss.is_down())
	director.clear()

	# --- Noise draws more in ------------------------------------------------
	director.enabled = true
	var before := director.watchers.size()
	await _frames(30)
	eq.try_fire()
	await _frames(2)
	_check("a gunshot draws another Watcher in", director.watchers.size() > before,
			"%d -> %d" % [before, director.watchers.size()])
	director.enabled = false
	director.clear()
	await _frames(2)

	# --- Empty --------------------------------------------------------------
	var dry := [false]
	eq.dry_fired.connect(func(): dry[0] = true)
	eq.rounds = 0
	await _frames(30)
	eq.try_fire()
	_check("empty gun clicks", dry[0] and eq.rounds == 0)
	eq.rounds = 24

	# --- Downed Watchers don't hold you -------------------------------------
	player.global_position = Vector3(0, 0, 0)
	await _frames(2)
	await _surround(Vector3.ZERO)
	director.watchers[0].knock_down(30.0)
	await _frames(60)
	_check("a downed Watcher doesn't count toward the hold", director.close_count == 2
			and director.gather == 0.0, "close %d, gather %.2f" % [director.close_count, director.gather])
	director.clear()
	await _frames(2)

	# --- Struggling without the knife ---------------------------------------
	await _surround(Vector3.ZERO)
	_check("held by three", eq.is_held())
	for i in 20:
		await _tap("interact")
	_check("no knife: mashing does nothing", eq.struggle == 0.0 and eq.is_held(),
			"struggle %.2f" % eq.struggle)
	director.clear()
	director.break_hold()
	await _frames(2)

	# --- Picking up the knife -----------------------------------------------
	player.global_position = Vector3(-3, 0, 16.2)
	await _face(0.0, -0.44)
	_check("knife under the crosshair", eq.looking_at != null and eq.looking_at.item == &"knife")
	await _tap("interact")
	await _frames(2)
	_check("E takes the knife", eq.has_knife)

	# --- Cutting free --------------------------------------------------------
	player.global_position = Vector3(0, 0, 0)
	await _face(0.0)
	await _surround(Vector3.ZERO)
	var freed := [false]
	eq.broke_free.connect(func(): freed[0] = true)
	var breath_before := player.stamina
	for i in 30:
		await _tap("interact")
		if freed[0]:
			break
	_check("mashing E with the knife cuts free", freed[0])
	_check("cutting free costs breath", player.stamina < breath_before,
			"%.1f -> %.1f" % [breath_before, player.stamina])
	_check("hold resets", director.gather == 0.0)
	var all_down := true
	var all_away := true
	for x in director.watchers:
		all_down = all_down and x.is_down()
		all_away = all_away and x.flat_distance_to_player() > director.grab_radius
	_check("the crowd is shoved back and knocked down", all_down and all_away)

	print("RESULT: %s" % ("ALL PASSED" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(0 if failures == 0 else 1)
