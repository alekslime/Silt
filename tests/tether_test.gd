extends Node
## Automated check of the tether in the test room. Run headless:
##   godot --headless --path . --fixed-fps 60 res://tests/tether_test.tscn
## Prints PASS/FAIL lines and exits with code 0 on success, 1 on failure.

const ROOM := preload("res://scenes/levels/test_room.tscn")

var room: Node
var player: Player
var tether: Tether
var failures := 0


func _ready() -> void:
	process_physics_priority = -10 # Move the player before it and the tether update.
	room = ROOM.instantiate()
	room.get_node("%Director").enabled = false # No crowd during cable checks.
	add_child(room)
	player = room.get_node("%Player")
	tether = room.get_node("%Tether")
	_run.call_deferred()


func _check(name: String, ok: bool, detail := "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + ("" if detail == "" else "  (" + detail + ")"))
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Walk the player (by small teleports) along a path of XZ points.
func _walk(path: Array[Vector2], speed := 4.0) -> int:
	var max_corners := 0
	for target in path:
		var budget := 60 * 20 # The cable limit can stop us reaching a target.
		while budget > 0:
			budget -= 1
			var p := Vector2(player.global_position.x, player.global_position.z)
			var to := target - p
			if to.length() < 0.05:
				break
			var step := to.limit_length(speed / 60.0)
			player.global_position += Vector3(step.x, 0, step.y)
			player.velocity = Vector3.ZERO
			await get_tree().physics_frame
			max_corners = maxi(max_corners, tether.corner_count())
	await _frames(2)
	return max_corners


func _run() -> void:
	await _frames(10)
	_check("starts with no corners", tether.corner_count() == 0, str(tether.corner_count()))
	var start_len := tether.length
	_check("starts short", start_len < 3.0, "%.2f m" % start_len)

	# Walk behind Pillar1 (at 0, 8) from the east side and out to the west.
	var peak := await _walk([Vector2(3, 12), Vector2(3, 4), Vector2(0, 4), Vector2(-3, 4)])
	_check("wraps around the pillar", peak >= 1, "peak %d corners" % peak)
	if OS.get_cmdline_user_args().has("--verbose"):
		for pt in tether.points: print("   point ", pt)
	_check("still wrapped behind pillar", tether.corner_count() >= 1, str(tether.corner_count()))
	var straight := Vector2(tether.anchor.global_position.x, tether.anchor.global_position.z) \
			.distance_to(Vector2(-3, 4))
	_check("wrapped length longer than straight line", tether.length > straight,
			"%.2f vs %.2f" % [tether.length, straight])

	# Go back the way we came: the cable should unwrap fully.
	await _walk([Vector2(0, 4), Vector2(3, 4), Vector2(3, 12)])
	_check("unwraps on the way back", tether.corner_count() == 0, str(tether.corner_count()))

	# Wrap again, then reel in from behind the pillar.
	await _walk([Vector2(3, 4), Vector2(0, 4), Vector2(-3, 4)])
	var returned := [false]
	tether.returned.connect(func(): returned[0] = true)
	Input.action_press("reel")
	for i in 60 * 20:
		await get_tree().physics_frame
		if returned[0]:
			break
	Input.action_release("reel")
	_check("reel brings subject back to the mirror", returned[0])

	# Reel refuses to start while moving.
	Input.action_press("move_forward")
	Input.action_press("reel")
	await _frames(60)
	_check("reel blocked while moving", tether.reel_state == Tether.ReelState.BLOCKED,
			str(tether.reel_state))
	Input.action_release("reel")
	Input.action_release("move_forward")
	await _frames(30)

	# Cable limit: shorten the cable so the walk below runs out of it.
	tether.max_length = 30.0
	tether.reset()
	await _frames(2)
	await _walk([Vector2(-12, 14), Vector2(-14, -2), Vector2(0, -4), Vector2(0, -15), Vector2(15, -18)], 6.0)
	_check("length never exceeds the limit", tether.length <= tether.max_length + 0.1,
			"%.2f / %.0f m" % [tether.length, tether.max_length])
	_check("limit flag set", tether.at_limit)

	print("RESULT: %s" % ("ALL PASSED" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(0 if failures == 0 else 1)
