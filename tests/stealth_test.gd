extends Node
## Automated check of throwables (lures) and hiding spots. Run headless:
##   godot --headless --path . --fixed-fps 60 res://tests/stealth_test.tscn
## Exits with code 0 on success, 1 on failure.

const ROOM := preload("res://scenes/levels/test_room.tscn")

var room: Node
var player: Player
var eq: Equipment
var director: UncleanDirector
var tether: Tether
var failures := 0


func _ready() -> void:
	room = ROOM.instantiate()
	room.get_node("%Director").enabled = false
	add_child(room)
	player = room.get_node("%Player")
	eq = player.equipment
	director = room.get_node("%Director")
	tether = room.get_node("%Tether")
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


func _tap(action: String) -> void:
	Input.action_press(action)
	await get_tree().physics_frame
	Input.action_release(action)
	await get_tree().physics_frame


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _run() -> void:
	await room.ready_to_play

	# --- Picking up throwables ----------------------------------------------
	player.global_position = Vector3(-2.55, 0, 16.0)
	await _face(0.0, -0.42)
	_check("bottle under the crosshair", eq.looking_at is Pickup and eq.looking_at.item == &"bottle",
			eq.looking_at_prompt())
	await _tap("interact")
	_check("E takes the bottle", eq.throwables.size() == 1 and eq.throwables[0] == &"bottle", str(eq.throwables))

	eq.throwables = [&"can", &"can", &"bottle"] as Array[StringName]
	var full := [false]
	eq.hands_full.connect(func(): full[0] = true)
	player.global_position = Vector3(-3.45, 0, 16.35)
	await _face(0.0, -0.42)
	await _tap("interact")
	_check("can't carry more than three", full[0] and eq.throwables.size() == 3)
	eq.throwables = [] as Array[StringName]

	# --- A thrown bottle lures Watchers ---------------------------------------
	player.global_position = Vector3(0, 0, 17)
	await _face(0.0, 0.0)
	var w := director.spawn_at(Vector3(-9, 0, 6)) # Off to the side, in the dark: unseen.
	await _frames(10)
	eq.throwables = [&"bottle"] as Array[StringName]
	var bottle := eq.try_throw()
	_check("throwing uses up the bottle", eq.throwables.is_empty() and bottle != null)
	var smashed := false
	for i in 120:
		await get_tree().physics_frame
		if not is_instance_valid(bottle):
			smashed = true
			break
	_check("the bottle smashes on impact", smashed)
	await _frames(2)
	_check("a nearby Watcher is lured to the noise", w.mode == Watcher.Mode.LURED,
			"mode %d" % w.mode)
	var d0 := _flat(w.global_position, w.lure_point)
	await _frames(90)
	var d1 := _flat(w.global_position, w.lure_point)
	_check("it walks to the noise, not to you", d1 < d0 - 0.5, "%.2f -> %.2f m" % [d0, d1])

	# A subject close by breaks the lure.
	w.global_position = player.global_position + Vector3(2.0, 0, 0)
	w.lure(Vector3(-15, 0, -15), 8.0)
	await _frames(3)
	_check("a lure doesn't work with the subject right there", w.mode == Watcher.Mode.CHASE,
			"mode %d" % w.mode)
	director.clear()
	await _frames(2)

	# --- A thrown can clatters and can be picked up again --------------------
	await _face(0.0, 0.3)
	eq.throwables = [&"can"] as Array[StringName]
	var can := eq.try_throw()
	var became_pickup := false
	for i in 60 * 8:
		await get_tree().physics_frame
		if not is_instance_valid(can):
			became_pickup = true
			break
	await _frames(2)
	var can_pickups := room.find_children("*", "Pickup", true, false) \
			.filter(func(p): return p.item == &"can")
	_check("a thrown can comes to rest as a pickup", became_pickup and can_pickups.size() == 3,
			"settled %s, %d can pickups%s" % [became_pickup, can_pickups.size(),
			"" if became_pickup else ", speed %.2f at %s" % [can.linear_velocity.length(), can.global_position]])

	# --- Hiding ----------------------------------------------------------------
	player.global_position = Vector3(-17.6, 0, 12)
	await _face(PI / 2.0, 0.0) # Facing -X, toward Locker A.
	_check("locker under the crosshair", eq.looking_at is HidingSpot, eq.looking_at_prompt())
	await _tap("interact")
	_check("E steps into the locker", player.is_hidden())
	var look := -player.camera.global_basis.z
	_check("inside, the subject looks out into the room", look.x > 0.9, str(look))
	_check("the light goes off inside", not player.light_on)
	Input.action_press("flashlight")
	await get_tree().physics_frame
	Input.action_release("flashlight")
	await get_tree().physics_frame
	_check("the light can't be turned on inside", not player.light_on)

	# Watchers around the locker: they search, don't freeze, and can't gather.
	var spot := player.hiding
	var exit := spot.exit_point.global_position
	for a in [0.6, 1.6, 2.6]:
		director.spawn_at(exit + Vector3(cos(a) * 1.6, 0, sin(a) * 1.6))
	await _frames(5)
	var all_search := director.watchers.all(func(x): return x.mode == Watcher.Mode.SEARCH)
	_check("Watchers search once the subject hides", all_search)
	_check("they are never 'watched' from inside", director.watchers.all(func(x): return not x.observed))
	await _frames(60 * 4)
	_check("no gathering while hidden", director.gather == 0.0, "gather %.2f" % director.gather)

	# Reel doesn't work from inside.
	Input.action_press("reel")
	await _frames(60)
	_check("can't reel while hidden", tether.reel_state == Tether.ReelState.IDLE, str(tether.reel_state))
	Input.action_release("reel")

	# Something right outside: the subject can't step out.
	var blocker := director.watchers[0]
	blocker.global_position = exit
	blocker.set_physics_process(false) # Hold it there.
	var blocked := [false]
	eq.exit_blocked.connect(func(): blocked[0] = true)
	await _tap("interact")
	_check("can't step out with something right outside", player.is_hidden() and blocked[0])
	blocker.set_physics_process(true)
	director.clear()
	await _frames(2)

	await _tap("interact")
	_check("E steps out", not player.is_hidden())
	_check("steps out in front of the locker", _flat(player.global_position, exit) < 0.1)
	_check("the exit is in the room, not in the wall", exit.x > -19.0, str(exit))
	var w2 := director.spawn_at(Vector3(-10, 0, 0))
	await _frames(2)
	_check("Watchers hunt again once the subject is out", w2.mode == Watcher.Mode.CHASE)

	print("RESULT: %s" % ("ALL PASSED" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(0 if failures == 0 else 1)
