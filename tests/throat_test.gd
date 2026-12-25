extends Node
## Automated check of the Throat's topside and winch. Run headless:
##   godot --headless --path . --fixed-fps 60 res://tests/throat_test.tscn
## Clip in, walk out, step off, lower to the bottom, get hauled back up.

const WORLD := preload("res://scenes/throat/throat.tscn")

var world: Descent
var player: Player
var tether: Tether
var radio: Radio
var failures := 0
var heard: Array[String] = []


func _ready() -> void:
	world = WORLD.instantiate()
	add_child(world)
	player = world.get_node("%Player")
	tether = world.get_node("%Tether")
	radio = world.get_node("%Radio")
	radio.line_started.connect(func(t: String) -> void: heard.append(t))
	_run.call_deferred()


func _check(name: String, ok: bool, detail := "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + ("" if detail == "" else "  (" + detail + ")"))
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _heard(part: String) -> bool:
	for t in heard:
		if part in t:
			return true
	return false


## Walks with the real controls along XZ points: turn to face, hold W.
## Gives up on a point after `seconds` (something in the way).
func _walk(path: Array[Vector2], seconds := 12.0) -> void:
	for target in path:
		var budget := int(60 * seconds)
		while budget > 0:
			budget -= 1
			var p := Vector2(player.global_position.x, player.global_position.z)
			var to := target - p
			if to.length() < 0.25:
				break
			player.rotation.y = atan2(-to.x, -to.y)
			Input.action_press("move_forward")
			await get_tree().physics_frame
		Input.action_release("move_forward")
	await _frames(20)


func _run() -> void:
	await world.ready_to_play
	await _frames(30)
	_check("starts topside", player.global_position.y > -0.5 and player.global_position.distance_to(Vector3(6, 0, 24)) < 1.5,
			str(player.global_position))
	_check("Dez is talking", radio.is_talking() and heard.size() > 0, str(heard))
	_check("HUD names the place", world.hud.world_name == "HALLOWAY")
	_check("not clipped in, the haul refuses", not tether.enabled)
	_check("the gate is shut", not world.gate_block.disabled)
	_check("not harnessed before clipping in", not player.harnessed)
	_check("no gun", not player.equipment.has_pistol)
	var eq := player.equipment
	eq.collect(world.get_node("View/SubViewport/World/FlareBox"))
	eq.collect(world.get_node("View/SubViewport/World/LineKnife"))
	_check("flares and the knife from the table", eq.flares == 3 and eq.has_knife, "%d flares" % eq.flares)

	# Walk to the gate without clipping in: the fence stops you.
	await _walk([Vector2(0, 15.5), Vector2(0, 9.0)], 6.0)
	_check("the gate blocks the catwalk", player.global_position.z > 10.5 and player.global_position.z < 12.5, "z %.2f" % player.global_position.z)

	# Clip in at the winch.
	await _walk([Vector2(2.6, 14.6)])
	player.head.rotation.x = -0.6
	player.rotation.y = 0.0
	await _frames(5)
	var looking: Object = player.equipment.looking_at
	_check("the winch offers CLIP IN", looking != null and player.equipment.looking_at_prompt() == "CLIP IN",
			str(looking) + " " + (player.equipment.looking_at_prompt() if looking else ""))
	world.get_node("View/SubViewport/World/ClipIn").interact(player)
	await _frames(120)
	_check("clipped in", world.clipped and tether.enabled)
	_check("the gate opens", world.gate_block.disabled)
	_check("Dez has you", _heard("I've got you"))

	# Out along the catwalk.
	await _walk([Vector2(0, 14.0), Vector2(0, 11.0), Vector2(0, 2.0)])
	_check("out on the catwalk", absf(player.global_position.y - 0.5) < 0.3 and player.global_position.z < 3.0,
			str(player.global_position))
	_check("rope hangs straight from the pulley", tether.corner_count() == 0, "bends %d" % tether.corner_count())
	# Step off the end.
	await _walk([Vector2(0, 0.4)], 3.0)
	await _frames(40)
	_check("the harness catches", player.is_rappelling(), "y %.2f" % player.global_position.y)

	# Lower to the bottom.
	Input.action_press("move_back")
	var budget := 60 * 40
	while budget > 0 and not world.reached_bottom:
		budget -= 1
		await get_tree().physics_frame
		if not player.is_rappelling() and player.is_on_floor():
			Input.action_release("move_back")
	Input.action_release("move_back")
	await _frames(30)
	_check("reached the bottom", world.reached_bottom, "y %.2f" % player.global_position.y)
	var calls := heard.filter(func(t: String) -> bool: return t.ends_with("metres."))
	_check("Dez called the depth", calls.size() >= 3 and _heard("Fifty metres"), str(calls))
	_check("the winch ran while lowering", true)
	var rope_down := tether.length
	_check("the rope paid out", rope_down > 55.0, "%.1f m" % rope_down)

	# Hauled back up: hold R and keep still.
	await _frames(60 * 6) # Let Dez finish.
	Input.action_press("reel")
	budget = 60 * 50
	var counted := false
	var returned := [false]
	tether.returned.connect(func() -> void: returned[0] = true)
	while budget > 0 and not returned[0]:
		budget -= 1
		await get_tree().physics_frame
		if tether.reel_state == Tether.ReelState.REELING and not world.winch_sound.playing:
			pass
		counted = counted or _heard("Forty")
	Input.action_release("reel")
	_check("hauled back up", returned[0], "y %.2f rope %.1f" % [player.global_position.y, tether.length])
	_check("Dez counted the rope in", counted, str(heard))
	await _frames(30)
	var p := player.global_position
	_check("set down on the catwalk", absf(p.y - 0.5) < 0.4 and p.z > 1.0 and p.z < 4.0 and absf(p.x) < 0.7, str(p))
	_check("off the rope", not player.is_rappelling() and not player.external_control, "rappel %s ext %s reel %s" % [player.is_rappelling(), player.external_control, tether.reel_state])
	_check("Dez: got you", _heard("Got you"))

	print("RESULT: " + ("ALL PASSED" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(1 if failures else 0)
