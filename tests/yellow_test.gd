extends Node
## Automated check of the Yellow world: no cable, the deck over the atrium,
## the fourteen in the lift, the safe on 54 and the way back to the mirror.
## Run headless:
##   godot --headless --path . --fixed-fps 60 res://tests/yellow_test.tscn
## Exits with code 0 on success, 1 on failure.

const WORLD := preload("res://scenes/yellow/yellow_world.tscn")

var world: Node
var player: Player
var eq: Equipment
var lift: Lift
var crowd: Crowd
var cab_crowd: Crowd
var atrium: Crowd
var director: UncleanDirector
var tether: Tether
var hud: Hud
var safe: WallSafe
var failures := 0
var refused: Array[String] = []


func _ready() -> void:
	world = WORLD.instantiate()
	add_child(world)
	player = world.get_node("%Player")
	eq = player.equipment
	lift = world.get_node("%Lift")
	crowd = world.get_node("%Crowd")
	cab_crowd = world.get_node("%CabCrowd")
	atrium = world.get_node("%Atrium")
	director = world.get_node("%Director")
	tether = world.get_node("%Tether")
	hud = world.get_node("HUD")
	safe = world.get_node("%Safe")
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


func _wait_arrival(stop: int, seconds := 60.0) -> bool:
	var t := 0
	while t < int(seconds * 60):
		if not lift.busy and lift.current == stop:
			return true
		await get_tree().physics_frame
		t += 1
	return false


func _press(label: String) -> void:
	await _aim(lift.get_node("Cab/Button" + ("Deck" if label == "-110" else label)).global_position)
	await _tap("interact")


func _standing_in_cab() -> Array[int]:
	var out: Array[int] = []
	for i in cab_crowd.count:
		if not cab_crowd.is_down(i) and not cab_crowd.is_resting(i) and lift.contains(cab_crowd.position_of(i)):
			out.append(i)
	return out


func _run() -> void:
	await world.ready_to_play
	await _frames(10)
	director.subject_lost.disconnect(world._on_lost)

	# --- Floor 0: no cable ------------------------------------------------------------
	_check("subject stands in the washroom", player.is_on_floor() and absf(player.global_position.y) < 0.3,
			"%s" % player.global_position)
	_check("the tether is off", not tether.enabled)
	await _tap("reel")
	_check("R explains there is no cable", refused.size() > 0 and refused[-1].contains("NO CABLE"), str(refused))
	_check("the HUD says CABLE NONE", hud._gauge.text.contains("CABLE  NONE"), hud._gauge.text.get_slice("\n", 0))
	_check("the atrium is full", atrium.count == world.atrium_figures, "%d" % atrium.count)
	await _aim(world.get_node("%MirrorExit").global_position)
	_check("the mirror offers the way back", eq.looking_at_prompt() == "LAY THE DISC ON THE MIRROR", eq.looking_at_prompt())

	var walked := await _walk_to(Vector3(-13.4, 0, -33.4), 0.3)
	walked = walked and await _walk_to(Vector3(-10.6, 0, -33.4), 0.4)
	walked = walked and await _walk_to(Vector3(-10.6, 0, -31.2), 0.4)
	_check("walks out of the washroom", walked, "%s" % player.global_position)
	await _walk_to(Vector3(-8.2, 0, -31.9), 0.3)
	await _aim(world.get_node("%Greeting").global_position + Vector3(0, 0.22, 0))
	await _tap("interact")
	var page: String = eq.reading.get("text", "")
	_check("the terminal greets the subject by name", page.contains(world.subject_name) and not page.contains("{NAME}"),
			world.subject_name)
	await _tap("interact")

	# --- Down to the deck ------------------------------------------------------------------
	walked = await _walk_to(Vector3(-8.2, 0, -31.2), 0.5)
	walked = walked and await _walk_to(Vector3(12, 0, -31.2), 0.5)
	walked = walked and await _walk_to(Vector3(12, 0, -35.6), 0.3)
	_check("steps into the lift", walked and lift.contains(player.global_position), "%s" % player.global_position)
	await _aim(lift.get_node("Cab/ButtonDeck").global_position)
	_check("the buttons offer -110", eq.looking_at_prompt().contains("-110"), eq.looking_at_prompt())
	await _press("-110")
	_check("rides down to the deck", await _wait_arrival(0) and player.global_position.y < -59.0,
			"%s" % player.global_position)
	_check("objective: the deck", hud._objective.text.contains("DECK"), hud._objective.text)
	walked = await _walk_to(Vector3(12, -60, -31.5), 0.5)
	walked = walked and await _walk_to(Vector3(-3.0, -60, -30.4), 0.5)
	_check("walks onto the deck", walked, "%s" % player.global_position)
	await _aim(Vector3(0, -80, 10))
	_check("the deck looks out over the atrium", player.global_position.y > -60.5)
	await _aim(world.get_node("View/SubViewport/World/DeckDiary").global_position + Vector3(0, 0.03, 0))
	await _tap("interact")
	_check("reads the diary", world._read.has("diary") and safe.known)
	await _tap("interact")
	_check("objective: the safe on 54", hud._objective.text.contains("54"), hud._objective.text)

	# --- Up to 54, and the fourteen ------------------------------------------------------
	walked = await _walk_to(Vector3(12, -60, -31.5), 0.5)
	walked = walked and await _walk_to(Vector3(12, -60, -35.6), 0.3)
	_check("back in the lift", walked and lift.contains(player.global_position))
	await _press("54")
	var t := 0
	while t < 60 * 30 and not (world._fourteen and not world._blackout):
		await get_tree().physics_frame
		t += 1
	_check("the lights go out on the way up", world._fourteen)
	_check("fourteen stand in the lift", _standing_in_cab().size() == 14, "%d" % _standing_in_cab().size())
	_check("the subject is still in the cab", lift.contains(player.global_position))
	_check("arrives at 54", await _wait_arrival(2) and player.global_position.y > 29.5, "%s" % player.global_position)
	_check("the fourteen rode along", _standing_in_cab().size() == 14, "%d" % _standing_in_cab().size())
	await _press("0")
	await _frames(30)
	_check("the lift won't go while they stand in it", not lift.moving and lift.current == 2)

	# --- The safe --------------------------------------------------------------------------
	for p in [Vector3(12, 30, -31.5), Vector3(-8, 30, -31.5), Vector3(-8, 30, -11.5), Vector3(-13, 30, -11.5),
			Vector3(-17.6, 30, -9.0), Vector3(-18.4, 30, -6.6)]:
		walked = await _walk_to(p, 0.5)
		if not walked:
			break
	_check("walks to R. Hale's room", walked, "%s" % player.global_position)
	await _aim(safe.get_node("Dial/Shape").global_position)
	_check("the dial offers the code", eq.looking_at_prompt() == "DIAL 0-3-1-1", eq.looking_at_prompt())
	await _tap("interact")
	await _frames(150)
	_check("the safe opens", safe.is_open)
	await _aim(world.get_node("View/SubViewport/World/Revolver").global_position)
	_check("the revolver can be taken", eq.looking_at_prompt() == "TAKE TEARS REVOLVER", eq.looking_at_prompt())
	await _tap("interact")
	_check("takes the Tears revolver", eq.has_revolver and eq.tears_rounds == 24 and eq.weapon == &"revolver")
	_check("objective: back to the mirror", hud._objective.text.contains("MIRROR"), hud._objective.text)
	await _tap("switch_weapon")
	_check("Q switches to the 9mm", eq.weapon == &"pistol")
	await _tap("switch_weapon")
	_check("Q switches back to the revolver", eq.weapon == &"revolver")

	# --- Clearing the lift -----------------------------------------------------------------
	for p in [Vector3(-17.6, 30, -9.0), Vector3(-13, 30, -11.5), Vector3(-8, 30, -11.5), Vector3(-8, 30, -31.5), Vector3(12, 30, -31.5)]:
		walked = await _walk_to(p, 0.5)
	await _put(lift.cab.global_transform * Vector3(0, 0.12, 0.55), 0.0)
	_check("back in the lift with them", lift.contains(player.global_position))
	var target: int = _standing_in_cab()[0]
	await _aim(cab_crowd.position_of(target) + Vector3(0, 1.3, 0))
	await _tap("fire")
	await _frames(10)
	_check("a Tears round gives one rest", cab_crowd.rested == 1 and eq.tears_rounds == 23,
			"rested %d, %d left" % [cab_crowd.rested, eq.tears_rounds])
	await _frames(170)
	_check("the one given rest is gone", cab_crowd.count == 13, "%d" % cab_crowd.count)
	await _tap("switch_weapon")
	var shots := 0
	while _standing_in_cab().size() > 0 and shots < 24:
		var s: Array[int] = _standing_in_cab()
		await _aim(cab_crowd.position_of(s[0]) + Vector3(0, 1.3, 0))
		await _tap("fire")
		shots += 1
		await _frames(int(eq.fire_cooldown * 60) + 2)
	_check("the 9mm puts the rest down", _standing_in_cab().is_empty(), "%d shots" % shots)
	await _press("0")
	t = 0
	while t < 60 and not lift.moving:
		await get_tree().physics_frame
		t += 1
	_check("with nobody standing, the lift goes", lift.moving)
	_check("arrives back at 0", await _wait_arrival(1) and absf(player.global_position.y) < 0.5,
			"%s" % player.global_position)
	_check("the office has filled", crowd.count == world.office_crowd, "%d" % crowd.count)

	# --- The mirror ------------------------------------------------------------------------
	await _put(Vector3(-16, 0, -37.4), 0.0)
	await _aim(world.get_node("%MirrorExit").global_position)
	await _tap("interact")
	_check("lays the disc on the mirror", world.phase == world.Phase.DONE)
	var text: String = hud._debrief_text.text
	_check("the debrief is up", hud._debrief.visible)
	_check("the debrief counts the Tears rounds", text.contains("23 of 24"), text)

	print("RESULT: " + ("ALL PASSED" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(0 if failures == 0 else 1)
