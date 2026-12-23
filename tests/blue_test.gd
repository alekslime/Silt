extends Node
## End-to-end check of the Blue world: plain, shaft, tunnel, rooms, the
## knife, the crowd and the climb home on the cable. Run headless:
##   godot --headless --path . --fixed-fps 60 res://tests/blue_test.tscn
## Exits with code 0 on success, 1 on failure.

const WORLD := preload("res://scenes/blue/blue_world.tscn")

var world: Node
var player: Player
var eq: Equipment
var director: UncleanDirector
var tether: Tether
var hud: Hud
var failures := 0


func _ready() -> void:
	world = WORLD.instantiate()
	add_child(world)
	player = world.get_node("%Player")
	eq = player.equipment
	director = world.get_node("%Director")
	tether = world.get_node("%Tether")
	hud = world.get_node("HUD")
	_run.call_deferred()


func _check(name: String, ok: bool, detail := "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + ("" if detail == "" else "  (" + detail + ")"))
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _tap(action: String) -> void:
	Input.action_press(action)
	await get_tree().physics_frame
	Input.action_release(action)
	await get_tree().physics_frame


## Tilts the view down step by step until the crosshair finds something of `kind`.
func _look_for(yaw: float, kind: Variant) -> bool:
	player.rotation.y = yaw
	for i in 40:
		player.head.rotation.x = 0.1 - i * 0.04
		await _frames(2)
		if is_instance_of(eq.looking_at, kind):
			return true
	return false


func _run() -> void:
	await world.ready_to_play
	await _frames(30)

	# --- The plain --------------------------------------------------------
	_check("subject stands on the plain", player.is_on_floor() and absf(player.global_position.y) < 0.6,
			"y=%.2f" % player.global_position.y)
	var map := player.get_world_3d().navigation_map
	var top := NavigationServer3D.map_get_closest_point(map, Vector3(0, 0, -20))
	var low := NavigationServer3D.map_get_closest_point(map, Vector3(0, -100, -76))
	_check("navmesh on the plain", top.distance_to(Vector3(0, 0, -20)) < 1.0, str(top))
	_check("navmesh in the tunnel", low.distance_to(Vector3(0, -100, -76)) < 1.0, str(low))
	_check("objective: find the hole", hud._objective.text.contains("HOLE"), hud._objective.text)

	# --- Into the shaft -----------------------------------------------------
	player.global_position = Vector3(0, 0.1, -45)
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	await _frames(10)
	Input.action_press("move_forward")
	for i in 240:
		await get_tree().physics_frame
		if player.is_rappelling():
			break
	Input.action_release("move_forward")
	_check("stepping into the hole catches on the cable", player.is_rappelling(),
			"pos=%s" % player.global_position)
	var y0 := player.global_position.y
	await _frames(60)
	_check("hangs still without input", absf(player.global_position.y - y0) < 0.05,
			"dy=%.2f" % (player.global_position.y - y0))
	_check("objective: lower yourself", hud._objective.text.contains("SHAFT"), hud._objective.text)

	# Lower a little, then climb back some, then lower fast with Shift.
	Input.action_press("move_back")
	await _frames(120)
	Input.action_release("move_back")
	var y1 := player.global_position.y
	_check("S lowers", y1 < y0 - 5.0, "dy=%.2f" % (y1 - y0))
	Input.action_press("move_forward")
	await _frames(60)
	Input.action_release("move_forward")
	_check("W climbs", player.global_position.y > y1 + 1.0, "dy=%.2f" % (player.global_position.y - y1))
	Input.action_press("move_back")
	Input.action_press("sprint")
	var t := 0
	var fast_y := player.global_position.y
	await _frames(30)
	var fast_rate := (fast_y - player.global_position.y) / 0.5
	_check("SHIFT+S lowers fast", fast_rate > 5.0, "%.1f m/s" % fast_rate)
	while t < 3000 and not (player.global_position.y < -99.0 and player.is_on_floor()):
		await get_tree().physics_frame
		t += 1
	Input.action_release("move_back")
	Input.action_release("sprint")
	_check("reaches the bottom of the shaft", player.global_position.y < -99.0 and player.is_on_floor(),
			"y=%.1f after %d frames" % [player.global_position.y, t])
	_check("no longer hanging at the bottom", not player.is_rappelling())
	_check("cable bends over the lip of the hole", tether.corner_count() >= 1,
			"%d corners, length %.0f" % [tether.corner_count(), tether.length])
	await _frames(5)
	_check("the screech plays on arrival", world.get_node("%Screech").playing)
	_check("the figure stands at the end", world.get_node("%Figure").visible)
	_check("objective: search the rooms", hud._objective.text.contains("ROOMS"), hud._objective.text)

	# Climbing back from the bottom.
	_check("can grab the cable at the bottom", player.can_climb())

	# --- The tunnel ---------------------------------------------------------
	player.rotation.y = 0.0
	Input.action_press("move_forward")
	await _frames(240)
	Input.action_release("move_forward")
	await _frames(20)
	_check("walks out into the tunnel", player.global_position.z < -55.0 and player.global_position.y < -99.0,
			str(player.global_position))
	_check("cable bends into the tunnel", tether.corner_count() >= 2, "%d corners" % tether.corner_count())

	# Door 5 is locked, door 3 opens.
	var door5: Door = world.get_node("View/SubViewport/World/Door5")
	player.global_position = Vector3(-0.6, -100, -92)
	await _frames(10)
	var found := await _look_for(PI / 2, Door)
	_check("door 5 under the crosshair", found and eq.looking_at == door5)
	await _tap("interact")
	await _frames(30)
	_check("door 5 stays shut (locked)", not door5.is_open)

	var door3: Door = world.get_node("View/SubViewport/World/Door3")
	player.global_position = Vector3(-0.6, -100, -76)
	await _frames(10)
	found = await _look_for(PI / 2, Door)
	_check("door 3 under the crosshair", found and eq.looking_at == door3)
	await _tap("interact")
	await _frames(90)
	_check("door 3 opens", door3.is_open)
	player.head.rotation.x = 0.0
	Input.action_press("move_forward")
	await _frames(70)
	Input.action_release("move_forward")
	await _frames(20)
	var blocker := ""
	Input.action_press("move_forward")
	await _frames(2)
	for i in player.get_slide_collision_count():
		var col := player.get_slide_collision(i)
		blocker += "%s at %s n=%s; " % [col.get_collider().name, col.get_position(), col.get_normal()]
	Input.action_release("move_forward")
	var panel: Node3D = door3.panel
	blocker += " panel rot=%.2f" % panel.rotation.y
	_check("walks into room 3", player.global_position.x < -2.2, "%s blocked by %s" % [player.global_position, blocker])

	# --- Room 3: the clipping and the knife --------------------------------
	player.global_position = Vector3(-4.8, -100, -74.9)
	await _frames(10)
	found = await _look_for(0.0, Document)
	_check("clipping under the crosshair", found)
	await _tap("interact")
	_check("clipping opens on screen", hud._doc_panel.visible and not eq.reading.is_empty())
	await _tap("interact")
	_check("E puts it away", not hud._doc_panel.visible and eq.documents.size() == 1)

	player.global_position = Vector3(-2.8, -100, -75.4)
	await _frames(10)
	found = await _look_for(0.0, Pickup)
	_check("knife under the crosshair", found and (eq.looking_at as Pickup).item == &"knife")
	await _tap("interact")
	_check("knife taken", eq.has_knife)
	_check("objective: get back", hud._objective.text.contains("MIRROR"), hud._objective.text)
	# Stand in the corridor so the crowd has room, and watch it build.
	player.global_position = Vector3(0, -100, -80)
	await _frames(60 * 5)
	var n := director.watchers.size()
	_check("the crowd builds behind you", n >= 3, "%d watchers" % n)
	var all_below := true
	for w in director.watchers:
		if w.global_position.y > -95.0:
			all_below = false
	_check("all of them down here, none on the plain", all_below)
	director.clear()
	director.enabled = false
	director.burst(0)

	# --- Reeled home ---------------------------------------------------------
	player.global_position = Vector3(0, -100, -62)
	await _frames(30)
	Input.action_press("reel")
	t = 0
	var top_reached := false
	while t < 60 * 90 and not world.phase == world.Phase.DONE:
		await get_tree().physics_frame
		t += 1
		if player.global_position.y > -1.0:
			top_reached = true
	Input.action_release("reel")
	_check("the cable hoists you up the shaft", top_reached, "pos=%s" % player.global_position)
	_check("reeled back to the mirror", world.phase == world.Phase.DONE,
			"after %.1f s, pos=%s, corners=%d" % [t / 60.0, player.global_position, tether.corner_count()])
	_check("debrief shown", hud._debrief.visible and hud._debrief_text.text.contains("Field knife recovered: YES"))

	print("RESULT: " + ("ALL PASSED" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(1 if failures > 0 else 0)
