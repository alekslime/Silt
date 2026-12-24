extends Node
## Automated check of the Violet world: the tower, the lift, floor 13 and the
## drive home. Run headless:
##   godot --headless --path . --fixed-fps 60 res://tests/violet_test.tscn
## Exits with code 0 on success, 1 on failure.

const WORLD := preload("res://scenes/violet/violet_world.tscn")

var world: Node
var player: Player
var eq: Equipment
var lift: Lift
var car: Car
var crowd: Crowd
var crowd13: Crowd
var director: UncleanDirector
var tether: Tether
var hud: Hud
var failures := 0
var refused: Array[String] = []


func _ready() -> void:
	world = WORLD.instantiate()
	add_child(world)
	player = world.get_node("%Player")
	eq = player.equipment
	lift = world.get_node("%Lift")
	car = world.get_node("%Car")
	crowd = world.get_node("%Crowd")
	crowd13 = world.get_node("%Crowd13")
	director = world.get_node("%Director")
	tether = world.get_node("%Tether")
	hud = world.get_node("HUD")
	tether.reel_refused.connect(func(r): refused.append(r))
	_run.call_deferred()


func _check(name: String, ok: bool, detail := "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + ("" if detail == "" else "  (" + detail + ")"))
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _put(p: Vector3, yaw := 0.0, pitch := 0.0) -> void:
	player.global_position = p
	player.velocity = Vector3.ZERO
	player.rotation.y = yaw
	player.head.rotation.x = pitch
	await _frames(3)


func _tap(action: String) -> void:
	Input.action_press(action)
	await get_tree().physics_frame
	Input.action_release(action)
	await get_tree().physics_frame


## Turns the subject to look straight at `p`.
func _aim(p: Vector3) -> void:
	var eye := player.camera.global_position
	var to := p - eye
	player.rotation.y = atan2(-to.x, -to.z)
	player.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await _frames(2)


## Walks the subject (really: holds W) toward `p` until within `near`.
func _walk_to(p: Vector3, near := 0.6, seconds := 20.0) -> bool:
	Input.action_press("move_forward")
	var t := 0
	var ok := false
	while t < int(seconds * 60):
		var to := p - player.global_position
		to.y = 0.0
		if to.length() < near:
			ok = true
			break
		player.rotation.y = atan2(-to.x, -to.z)
		await get_tree().physics_frame
		t += 1
	Input.action_release("move_forward")
	await _frames(20)
	return ok


func _press_panel() -> void:
	var panel: Node3D = lift.get_node("Cab/Panel")
	await _aim(panel.global_position)
	await _tap("interact")


func _wait_arrival(stop: int, seconds := 60.0) -> bool:
	var t := 0
	while t < int(seconds * 60):
		if not lift.busy and lift.current == stop:
			return true
		await get_tree().physics_frame
		t += 1
	return false


func _run() -> void:
	await world.ready_to_play
	await _frames(10)
	director.subject_lost.disconnect(world._on_lost)
	var lost := [false]
	director.subject_lost.connect(func(): lost[0] = true)

	_check("subject stands in the square", player.is_on_floor() and absf(player.global_position.y) < 0.3)
	_check("a few already stand in the avenue", crowd.count == world.street_figures, "%d" % crowd.count)
	_check("objective: the tower", hud._objective.text.contains("TOWER"), hud._objective.text)

	# --- Into the lobby ---------------------------------------------------------------
	await _put(Vector3(0, 0, -126))
	var walked := await _walk_to(Vector3(-7.6, 0, -139.3))
	_check("walks in through the lobby doors", walked and world.phase == world.Phase.TOWER, "%s" % player.global_position)
	_check("objective: the lift", hud._objective.text.contains("LIFT"), hud._objective.text)
	await _aim(world.get_node("View/SubViewport/World/Directory").global_position)
	await _tap("interact")
	_check("reads the building directory", hud._doc_panel.visible and world._read.has("directory"))
	await _tap("interact")

	# --- Up to 74 --------------------------------------------------------------------------
	walked = await _walk_to(Vector3(0, 0, -150.3), 0.3)
	_check("steps into the lift", walked and lift.contains(player.global_position))
	await _aim(lift.get_node("Cab/Panel").global_position)
	_check("the panel offers 74", eq.looking_at_prompt() == "PRESS 74",
			"%s / %s" % [eq.looking_at_prompt(), eq.looking_at])
	await _press_panel()
	var t := 0
	while t < 120 and not lift.moving:
		await get_tree().physics_frame
		t += 1
	_check("the doors close and the cab rises", lift.moving and not lift.doors_open)
	var arrived := await _wait_arrival(2)
	_check("arrives at 74 with the subject aboard", arrived and absf(player.global_position.y - 124.0) < 0.3,
			"%s" % player.global_position)
	_check("the cable runs down the shaft, with room left on the ward", tether.remaining() > 20.0
			and tether.remaining() < 35.0, "%.1f m left, %d bends" % [tether.remaining(), tether.corner_count()])
	_check("objective: the ledger", hud._objective.text.contains("LEDGER"), hud._objective.text)
	await _tap("reel")
	Input.action_press("reel")
	await _frames(60)
	Input.action_release("reel")
	_check("no reeling from up here", tether.reel_state != tether.ReelState.REELING
			and refused.size() > 0 and refused.back().contains("SHAFT"))

	# --- The ward ------------------------------------------------------------------------------
	await _walk_to(Vector3(0, 124, -147.0), 0.4) # Out through the doors first.
	walked = await _walk_to(Vector3(10.6, 124, -138.9), 0.5)
	_check("walks out among the tubes to the station", walked, "%s, %.1f m left" % [player.global_position, tether.remaining()])
	await _aim(world.get_node("View/SubViewport/World/Ledger").global_position)
	await _tap("interact")
	_check("the patient ledger", hud._doc_panel.visible and world._read.has("ledger"))
	_check("the ledger runs to several pages", hud._doc_pages.size() >= 2, "%d pages" % hud._doc_pages.size())
	await _tap("interact")
	_check("objective: back down", hud._objective.text.contains("DOWN"), hud._objective.text)
	# The cable won't reach the far corner of the ward.
	await _walk_to(Vector3(0, 124, -147.0), 0.5, 25.0) # Back the way it came: no loops round the tubes.
	await _walk_to(Vector3(-16, 124, -146), 0.5, 25.0)
	await _walk_to(Vector3(-18, 124, -167), 0.5, 25.0)
	_check("the cable ends before the far corner", tether.at_limit or tether.remaining() < 1.0,
			"%s, %.1f m left" % [player.global_position, tether.remaining()])

	# --- Down, and 13 -----------------------------------------------------------------------------
	await _walk_to(Vector3(-16, 124, -146), 0.5, 25.0)
	await _walk_to(Vector3(0, 124, -147.0), 0.4, 25.0)
	walked = await _walk_to(Vector3(0, 124, -150.3), 0.3, 30.0)
	_check("back in the lift", walked and lift.contains(player.global_position), "%s" % player.global_position)
	await _press_panel()
	arrived = await _wait_arrival(1)
	_check("the lift stops at 13", arrived and world.phase == world.Phase.FLOOR13
			and absf(player.global_position.y - 40.0) < 0.3, "%s" % player.global_position)
	await _frames(100)
	_check("the power dies", not lift.powered and not lift.light.visible)
	_check("something was waiting on 13", crowd13.count == world.floor13_crowd, "%d" % crowd13.count)
	await _press_panel()
	_check("the panel is dead", lift.current == 1 and not lift.busy and eq.looking_at_prompt().contains("DEAD"),
			eq.looking_at_prompt())
	# Out to the breaker (the crowd would be the hard part; here we skip it).
	crowd13.set_physics_process(false)
	await _put(Vector3(-18.6, 40.05, -160), PI / 2)
	await _aim(world.get_node("%Breaker").global_position + Vector3(0, 1.4, 0))
	_check("the breaker", eq.looking_at_prompt() == "THROW THE BREAKER", eq.looking_at_prompt())
	await _tap("interact")
	_check("the lights and the lift come back", lift.powered and world.floor13_lights.visible)
	crowd13.set_physics_process(true)
	await _put(Vector3(0, 40.05, -150.3), PI)
	await _press_panel()
	t = 0
	while t < 200 and not lift.moving:
		await get_tree().physics_frame
		t += 1
	_check("13 stays behind", crowd13.count == 0 and world.phase == world.Phase.DESCENT)
	arrived = await _wait_arrival(0)
	_check("down to the lobby", arrived and player.global_position.y < 0.3)
	_check("the avenue has filled", crowd.count > 150 and world.phase == world.Phase.CHASE, "%d" % crowd.count)
	_check("objective: the car", hud._objective.text.contains("CAR"), hud._objective.text)

	# --- The car -----------------------------------------------------------------------------
	await _walk_to(Vector3(0, 0, -147.0), 0.4)
	await _walk_to(Vector3(2.0, 0, -129.0), 0.5)
	walked = await _walk_to(Vector3(4.2, 0, -121.0), 0.5)
	await _aim(car.global_position + Vector3(0, 0.9, 0))
	_check("the car", eq.looking_at_prompt() == "DRIVE", eq.looking_at_prompt())
	await _tap("interact")
	_check("gets in and drives", player.vehicle == car and not player.light_on)
	_check("the avenue comes alive", world._chase_live)
	Input.action_press("reel")
	await _frames(60)
	Input.action_release("reel")
	_check("no reeling in a vehicle", tether.reel_state != tether.ReelState.REELING
			and refused.back().contains("VEHICLE"))
	var start := car.global_position
	Input.action_press("move_forward")
	t = 0
	var hits := 0
	var thuds := 0
	while t < 60 * 40 and car.global_position.z < -8.0:
		# Keep to the middle of the road, heading for the mirror.
		var aim := Vector3(0, 0, car.global_position.z + 12.0)
		var to := aim - car.global_position
		var want := atan2(-to.x, -to.z)
		var turn := angle_difference(car.rotation.y, want)
		Input.action_release("move_left")
		Input.action_release("move_right")
		if turn > 0.05:
			Input.action_press("move_left")
		elif turn < -0.05:
			Input.action_press("move_right")
		if car.thud.playing and thuds == 0:
			hits += 1
		thuds = 1 if car.thud.playing else 0
		await get_tree().physics_frame
		t += 1
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("move_forward")
	_check("drives the avenue to the square", car.global_position.z > -8.0,
			"from %s to %s in %.1f s, %d impacts" % [start, car.global_position, t / 60.0, hits])
	_check("ploughs through some of them", hits > 0, "%d" % hits)
	Input.action_press("move_back")
	t = 0
	while t < 180 and absf(car.speed) > 0.5:
		await get_tree().physics_frame
		t += 1
	Input.action_release("move_back")
	await _frames(10)
	await _tap("interact")
	_check("stops and gets out", player.vehicle == null and player.light_on, "speed %.1f" % car.speed)

	# --- Home --------------------------------------------------------------------------------
	Input.action_press("reel")
	t = 0
	while t < 60 * 40 and world.phase != world.Phase.DONE:
		await get_tree().physics_frame
		t += 1
	Input.action_release("reel")
	_check("reeled home", world.phase == world.Phase.DONE, "after %.1f s, gather %.2f" % [t / 60.0, director.gather])
	_check("debrief shown", hud._debrief.visible and hud._debrief_text.text.contains("ward 74, recovered: YES")
			and hud._debrief_text.text.contains("Returned by vehicle: YES"))
	_check("never lost along the way", not lost[0])

	print("RESULT: " + ("ALL PASSED" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(1 if failures > 0 else 0)
