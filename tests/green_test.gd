extends Node
## Automated check of the Green world and the crowd. Run headless:
##   godot --headless --path . --fixed-fps 60 res://tests/green_test.tscn
## Exits with code 0 on success, 1 on failure.

const WORLD := preload("res://scenes/green/green_world.tscn")
const HOUSE := Vector3(0, 0, -112)

var world: Node
var player: Player
var eq: Equipment
var crowd: Crowd
var director: UncleanDirector
var tether: Tether
var hud: Hud
var failures := 0


func _ready() -> void:
	world = WORLD.instantiate()
	add_child(world)
	player = world.get_node("%Player")
	eq = player.equipment
	crowd = world.get_node("%Crowd")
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


func _look_for(yaw: float, kind: Variant) -> bool:
	player.rotation.y = yaw
	for i in 40:
		player.head.rotation.x = 0.1 - i * 0.04
		await _frames(2)
		if is_instance_of(eq.looking_at, kind):
			return true
	return false


func _yaw_to(p: Vector3) -> float:
	var to := p - player.global_position
	return atan2(-to.x, -to.z)


func _run() -> void:
	await world.ready_to_play
	await _frames(10)
	director.subject_lost.disconnect(world._on_lost)
	var lost := [false]
	director.subject_lost.connect(func(): lost[0] = true)

	_check("subject stands on the road", player.is_on_floor() and absf(player.global_position.y) < 0.3)
	_check("a few already stand in the fields", crowd.count == 14, "%d" % crowd.count)
	_check("crickets in the evening", world.get_node("%Crickets").playing)
	_check("objective: follow the road", hud._objective.text.contains("ROAD"), hud._objective.text)

	# The field figures never come for you before the diary.
	var before := PackedVector3Array()
	for i in crowd.count:
		before.append(crowd.position_of(i))
	await _put(Vector3(0, 0, -20), PI) # Back to the fields.
	await _frames(120)
	var drift := 0.0
	for i in crowd.count:
		drift = maxf(drift, crowd.position_of(i).distance_to(before[i]))
	_check("the field figures stay where they stand", drift < 0.01, "moved %.2f m" % drift)

	# --- The scarecrow -----------------------------------------------------
	var scare: Node3D = world.get_node("View/SubViewport/World/Scarecrow")
	await _put(Vector3(-5, 0, -55))
	player.rotation.y = _yaw_to(scare.global_position)
	await _frames(5)
	scare.rotation.y = _yaw_to(scare.global_position) + 2.0 # Facing well away from you.
	var r0 := scare.rotation.y
	await _frames(60)
	_check("the scarecrow holds still while watched", absf(scare.rotation.y - r0) < 0.001)
	player.rotation.y += PI
	await _frames(240)
	var to := player.global_position - scare.global_position
	var facing := absf(angle_difference(scare.rotation.y, atan2(to.x, to.z)))
	_check("unwatched, it turns to face you", absf(scare.rotation.y - r0) > 0.3 and facing < 0.5,
			"turned %.2f, now %.2f off" % [scare.rotation.y - r0, facing])

	# --- The farm -------------------------------------------------------------
	await _put(Vector3(0, 0, -95))
	await _frames(5)
	_check("objective: find the diary", hud._objective.text.contains("DIARY"), hud._objective.text)
	await _put(Vector3(-3.4, 0.06, -112.6))
	var found := await _look_for(PI / 2, Document)
	_check("the photograph on the mantel", found and (eq.looking_at as Document).title.contains("PHOTOGRAPH"))
	await _tap("interact")
	_check("the photograph reads", hud._doc_panel.visible and world._read_photo)
	await _tap("interact")

	# --- Down into the shelter ---------------------------------------------------
	await _put(Vector3(-11, 0.05, -111.8), 0.0)
	Input.action_press("move_forward")
	var t := 0
	while t < 60 * 6 and player.global_position.y > -2.5:
		await get_tree().physics_frame
		t += 1
	await _frames(40)
	Input.action_release("move_forward")
	_check("walks down the shelter ramp", player.global_position.y < -2.4 and player.is_on_floor(),
			"%s after %.1f s" % [player.global_position, t / 60.0])
	await _put(Vector3(-11, -2.55, -118.9))
	found = await _look_for(0.0, Document)
	_check("the diary on the crate", found and (eq.looking_at as Document).title.contains("DIARY"))
	await _tap("interact")
	_check("the diary opens", hud._doc_panel.visible)
	_check("the diary runs to several pages", hud._doc_pages.size() >= 3, "%d pages" % hud._doc_pages.size())
	await _tap("fire")
	_check("a click turns the page, not the gun", hud._doc_page == 1 and eq.rounds == 24)
	await _tap("interact")
	_check("three hundred come out of the corn", crowd.count == 300, "%d" % crowd.count)
	_check("objective: get back", hud._objective.text.contains("MIRROR"), hud._objective.text)
	await _frames(60 * 6)
	_check("the crickets stop", world.get_node("%Crickets").volume_db < -60.0)
	var inner := INF
	for i in crowd.count:
		inner = minf(inner, Vector2(crowd.position_of(i).x - HOUSE.x, crowd.position_of(i).z - HOUSE.z).length())
	_check("while you're below, they wait around the house", crowd.waiting and inner > 15.0,
			"closest %.1f m from the house" % inner)

	# --- Out in the open with them ------------------------------------------------------
	await _put(Vector3(-11, 0.05, -109.5), 0.0)
	await _frames(5)
	_check("out of the shelter they stop waiting", not crowd.waiting)
	# Pick a figure in view and watch it.
	var watched := -1
	for i in crowd.count:
		var p := crowd.position_of(i)
		if player.camera.is_position_in_frustum(p + Vector3(0, 1.5, 0)) and p.distance_to(player.global_position) < 22.0:
			watched = i
			break
	if watched >= 0:
		await _frames(ceili(float(crowd.count) / crowd.los_checks_per_frame) + 2) # One full sight check.
		var p0 := crowd.position_of(watched)
		await _frames(90)
		var still := crowd.position_of(watched).distance_to(p0)
		player.rotation.y += PI
		await _frames(90)
		var moved := crowd.position_of(watched).distance_to(p0)
		_check("watched, a figure holds still; unwatched, it comes", still < 0.05 and moved > 1.0,
				"watched %.2f m, unwatched %.2f m" % [still, moved])
	else:
		_check("a figure in view to watch", false)

	# Stand still with your back to them: they gather.
	t = 0
	while t < 60 * 30 and director.gather <= 0.2:
		await get_tree().physics_frame
		t += 1
	_check("they take hold of a subject who doesn't move", director.gather > 0.2 and eq.is_held(),
			"gather %.2f after %.1f s, %d close" % [director.gather, t / 60.0, director.close_count])

	# Cut free with the knife.
	eq.has_knife = true
	for i in 40:
		await _tap("interact")
		if director.gather == 0.0:
			break
	await _frames(2)
	_check("the knife cuts free and throws them back", director.gather == 0.0
			and crowd.count_near(player.global_position, director.grab_radius) == 0)

	# A bullet knocks one down.
	var target := -1
	for i in crowd.count:
		var p := crowd.position_of(i)
		if not crowd.is_down(i) and p.distance_to(player.global_position) > 3.0 and p.distance_to(player.global_position) < 15.0:
			target = i
			break
	if target >= 0:
		var aim := crowd.position_of(target) + Vector3(0, 1.2, 0)
		player.rotation.y = _yaw_to(aim)
		var cam := player.camera.global_position
		player.head.rotation.x = atan2(aim.y - cam.y, Vector2(aim.x - cam.x, aim.z - cam.z).length())
		await _frames(30) # Recoil settles; the wrist light lags into place.
		eq._cooldown = 0.0
		var down_before := 0
		for i in crowd.count:
			down_before += 1 if crowd.is_down(i) else 0
		await _tap("fire")
		await _frames(2)
		var down_after := 0
		for i in crowd.count:
			down_after += 1 if crowd.is_down(i) else 0
		# Whoever stood in the line of fire goes down (maybe one in front of the target).
		_check("a bullet knocks a figure down", down_after == down_before + 1 and eq.rounds == 23,
				"%d -> %d down" % [down_before, down_after])
	else:
		_check("a figure to shoot", false)

	# --- Home --------------------------------------------------------------------
	crowd.clear()
	director.break_hold()
	tether.reset()
	await _put(Vector3(0, 0, -100))
	Input.action_press("reel")
	t = 0
	while t < 60 * 60 and world.phase != world.Phase.DONE:
		await get_tree().physics_frame
		t += 1
	Input.action_release("reel")
	_check("reeled home down the road", world.phase == world.Phase.DONE, "after %.1f s" % (t / 60.0))
	_check("debrief shown", hud._debrief.visible and hud._debrief_text.text.contains("Farmer's diary recovered: YES")
			and hud._debrief_text.text.contains("photograph recovered: YES"))
	_check("never lost along the way", not lost[0])

	print("RESULT: " + ("ALL PASSED" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(1 if failures > 0 else 0)
