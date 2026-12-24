extends Node
## Automated check of the Red world, the finale: the walk in, the terminal,
## and each of its three answers (RELEASE in full, then SEAL and RETURN in a
## fresh world each). Run headless:
##   godot --headless --path . --fixed-fps 60 res://tests/red_test.tscn
## Exits with code 0 on success, 1 on failure.

const WORLD := preload("res://scenes/red/red_world.tscn")
const CENTER := Vector3(0, 0, -92)

var world: Node
var player: Player
var eq: Equipment
var gate: Gate
var tether: Tether
var hud: Hud
var director: UncleanDirector
var failures := 0
var refused: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _load() -> void:
	if world:
		world.queue_free()
		await get_tree().process_frame
	world = WORLD.instantiate()
	add_child(world)
	player = world.get_node("%Player")
	eq = player.equipment
	gate = world.get_node("%Gate")
	tether = world.get_node("%Tether")
	hud = world.get_node("HUD")
	director = world.get_node("%Director")
	refused.clear()
	tether.reel_refused.connect(func(r): refused.append(r))
	await world.ready_to_play
	await _frames(10)
	director.subject_lost.disconnect(world._on_lost)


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


func _key(name: String) -> Node3D:
	return world.get_node("View/SubViewport/World/Console/" + name)


## A figure of ring `i` near the aisle, on the doorway side, and a place in the aisle to shoot it from.
func _aisle_target(i: int) -> Array:
	var ring: Crowd = world.rings[i]
	var best := -1
	var best_x := INF
	for k in ring.count:
		var p := ring.position_of(k)
		if p.z > CENTER.z + 3.0 and absf(p.x) < best_x and not ring.is_resting(k):
			best_x = absf(p.x)
			best = k
	if best < 0:
		return []
	var p := ring.position_of(best)
	return [p, Vector3(0, 0, p.z)]


func _wait_done(seconds: float) -> bool:
	var t := 0
	while t < int(seconds * 60) and not hud._debrief.visible:
		await get_tree().physics_frame
		t += 1
	return hud._debrief.visible


func _run() -> void:
	await _load()

	# --- The walk in -------------------------------------------------------------------
	_check("subject stands by the mirror", player.is_on_floor(), "%s" % player.global_position)
	_check("carries the Tears revolver", eq.has_revolver and eq.tears_rounds == 24 and eq.weapon == &"revolver")
	_check("eleven rings stand round the pillar", world.rings.size() == 11 and world.rings.all(func(r): return r.count > 20),
			str(world.rings.map(func(r): return r.count)))
	var walked := await _walk_to(Vector3(0.2, 0, -29.6), 0.4)
	await _aim(world.get_node("View/SubViewport/World/AgentReport").global_position + Vector3(0, 0.03, 0))
	await _tap("interact")
	_check("reads the agent report", walked and world._read_report, "%s" % player.global_position)
	await _tap("interact")
	walked = await _walk_to(Vector3(0, 0, -57), 0.5)
	_check("walks into the chamber", walked and world.phase == world.Phase.CHAMBER, "%s" % player.global_position)
	await _tap("reel")
	_check("the reel waits for an answer", refused.size() > 0 and refused[-1].contains("TERMINAL"), str(refused))
	walked = await _walk_to(Vector3(0, 0, -83.9), 0.3, 30.0)
	_check("walks the aisle through the rings to the terminal", walked, "%s" % player.global_position)
	var g0 := gate.spin.rotation.y
	await _frames(30)
	_check("the pillar turns", not is_equal_approx(gate.spin.rotation.y, g0))
	await _aim(_key("ScreenRelay").global_position)
	_check("the screen can be read", eq.looking_at_prompt() == "READ THE TERMINAL", eq.looking_at_prompt())
	await _tap("interact")
	_check("the terminal lists Clean, Unclean and Lost", String(eq.reading.get("text", "")).contains("UNCLEAN"))
	await _tap("interact")
	await _aim(_key("KeyRelease").global_position)
	_check("RELEASE is offered with 24 Tears", eq.looking_at_prompt().contains("GIVE THEM REST"), eq.looking_at_prompt())
	await _aim(_key("KeySeal").global_position)
	_check("SEAL is offered", eq.looking_at_prompt().begins_with("SEAL"), eq.looking_at_prompt())
	await _aim(_key("KeyRelease").global_position)
	await _tap("interact")
	_check("RELEASE accepted", world.phase == world.Phase.RELEASE)

	# --- Not him, not yet ------------------------------------------------------------------
	gate.speed = 0.0
	gate.spin.rotation.y = 0.0 # Face the agent toward the doorway for the shot.
	await _walk_to(Vector3(-1.8, 0, -84.2), 0.3)
	await _walk_to(Vector3(-2.0, 0, -85.8), 0.3)
	await _aim(world.get_node("%AgentBody").global_position + Vector3(0, 0.3, 0))
	await _tap("fire")
	await _frames(5)
	_check("the agent won't take a round before the rings", eq.tears_rounds == 24 and world.phase == world.Phase.RELEASE,
			"%d" % eq.tears_rounds)
	await _frames(int(eq.revolver_cooldown * 60) + 2)

	# --- Eleven rings ------------------------------------------------------------------------
	await _walk_to(Vector3(-1.8, 0, -84.2), 0.3)
	await _walk_to(Vector3(0, 0, -83.0), 0.3)
	for i in 11:
		var t: Array = _aisle_target(i)
		if t.is_empty():
			continue
		await _walk_to(t[1], 0.3)
		await _aim(t[0] + Vector3(0, 1.3, 0))
		await _tap("fire")
		await _frames(int(eq.revolver_cooldown * 60) + 4)
	_check("one round for each ring", world._rings_left() == 0 and eq.tears_rounds == 13,
			"%d rings left, %d Tears" % [world._rings_left(), eq.tears_rounds])
	var t2 := 0
	while t2 < 60 * 20 and world.rings.any(func(r): return r.count > 0):
		await get_tree().physics_frame
		t2 += 1
	_check("every ring lets go", world.rings.all(func(r): return r.count == 0),
			str(world.rings.map(func(r): return r.count)))
	_check("objective: the agent", hud._objective.text.contains("AGENT"), hud._objective.text)

	# --- The agent last -------------------------------------------------------------------------
	gate.speed = 0.0
	gate.spin.rotation.y = 0.0
	await _walk_to(Vector3(0, 0, -83.0), 0.3)
	await _walk_to(Vector3(-1.8, 0, -84.2), 0.3)
	await _walk_to(Vector3(-2.0, 0, -85.8), 0.3)
	await _aim(world.get_node("%AgentBody").global_position + Vector3(0, 0.3, 0))
	await _tap("fire")
	_check("the agent takes the last round", eq.tears_rounds == 12 and gate.asleep, "%d" % eq.tears_rounds)
	_check("the REST ending", await _wait_done(12.0) and hud._debrief_text.text.contains("ENDING — REST")
			and hud._debrief_text.text.contains("sleep.\""), hud._debrief_text.text.get_slice("\n", 2))

	# --- SEAL, in a fresh world ----------------------------------------------------------------
	await _load()
	await _put(Vector3(0, 0, -83.9))
	await _aim(_key("KeySeal").global_position)
	await _tap("interact")
	_check("SEAL accepted", world.phase == world.Phase.SEAL)
	await _frames(60 * 5)
	_check("the pillar comes to a stop", gate.speed == 0.0)
	await _tap("reel")
	_check("no reel once you've chosen to stay", refused.size() > 0 and refused[-1].contains("TERMINAL"))
	var front: Vector3 = gate.spin.global_transform * Vector3(0, 0, 6.0)
	await _put(Vector3(front.x, 0, front.z))
	await _aim(world.get_node("View/SubViewport/World/Gate/Spin/Socket").global_position)
	_check("the socket in his chest", eq.looking_at_prompt() == "LAY THE DISC IN THE SOCKET", eq.looking_at_prompt())
	await _tap("interact")
	_check("the agent sleeps", gate.asleep)
	_check("the SEAL ending", await _wait_done(12.0) and hud._debrief_text.text.contains("ENDING — SEAL"))

	# --- RETURN, in a fresh world ---------------------------------------------------------------
	await _load()
	eq.tears_rounds = 5
	await _put(Vector3(0, 0, -83.9))
	await _aim(_key("KeyRelease").global_position)
	_check("RELEASE refused with 5 Tears", eq.looking_at_prompt().contains("NEEDS 12"), eq.looking_at_prompt())
	await _tap("interact")
	_check("nothing chosen", world.phase != world.Phase.RELEASE)
	await _aim(_key("KeyReturn").global_position)
	await _tap("interact")
	_check("RETURN accepted", world.phase == world.Phase.RETURN)
	Input.action_press("reel")
	var ok := await _wait_done(90.0)
	Input.action_release("reel")
	_check("reeled home: the RETURN ending", ok and hud._debrief_text.text.contains("ENDING — RETURN"),
			"%s" % player.global_position)

	print("RESULT: " + ("ALL PASSED" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(0 if failures == 0 else 1)
