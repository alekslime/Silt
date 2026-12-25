extends Node
## Automated check of Dez's radio and the line: takes that don't repeat, the
## voice and the winch behind it, check-ins, tugs and hands on the rope. Run:
##   godot --headless --path . --fixed-fps 60 res://tests/line_test.tscn

const ROOM := preload("res://scenes/levels/test_room.tscn")
const RADIO := preload("res://scenes/radio/radio.tscn")

var room: Node
var player: Player
var tether: Tether
var director: UncleanDirector
var radio: Radio
var failures := 0
var heard: Array[String] = []


func _ready() -> void:
	room = ROOM.instantiate()
	room.get_node("%Director").enabled = false
	add_child(room)
	player = room.get_node("%Player")
	tether = room.get_node("%Tether")
	director = room.get_node("%Director")
	radio = RADIO.instantiate()
	add_child(radio)
	radio.line_started.connect(func(t: String) -> void: heard.append(t))
	_run.call_deferred()


func _check(name: String, ok: bool, detail := "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + ("" if detail == "" else "  (" + detail + ")"))
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _in(event: StringName, text: String) -> bool:
	return DezLines.LINES[event].has(text)


func _run() -> void:
	await _frames(20)

	# --- Takes don't repeat until they run out. ---
	var recent := {}
	var takes: Array[String] = []
	var n: int = DezLines.LINES[&"tug"].size()
	for i in n:
		takes.append(DezLines.pick(&"tug", recent))
	var unique := {}
	for t in takes:
		unique[t] = true
	_check("every take once before any repeats", unique.size() == n, "%d of %d" % [unique.size(), n])

	# --- The voice, and the winch behind it. ---
	radio.winch_behind = true
	radio.say("Hauling. Keep still.", 1.0)
	await _frames(5)
	_check("his voice murmurs under the line", radio.voice.playing)
	_check("the winch is behind him while it runs", radio.bed_playing())
	await _frames(80)
	_check("both stop with the line", not radio.voice.playing and not radio.bed_playing())
	radio.say("Hold still. I've got you.", 1.0, false, "none")
	await _frames(5)
	_check("a line can have nothing behind it", radio.voice.playing and not radio.bed_playing())
	await _frames(80)
	radio.winch_behind = false

	# --- Check-ins. ---
	radio.check_in_after = 1.0
	radio.answer_window = 1.5
	radio.check_ins = true
	heard.clear()
	await _frames(100)
	_check("after a quiet spell Dez checks in", heard.size() == 1 and _in(&"check_in", heard[0]), str(heard))
	await _frames(int(60 * (radio._current.get("seconds", 3.0) as float)) + 10)
	radio.key()
	await _frames(10)
	_check("key the radio and he hears you", heard.size() == 2 and _in(&"check_in_answered", heard[1]), str(heard))
	radio.check_ins = false
	await _frames(60 * 5)
	radio.check_ins = true
	heard.clear()
	await _frames(100)
	await _frames(int(60 * (radio._current.get("seconds", 3.0) as float)) + 120)
	_check("no answer and he says so", heard.size() >= 2 and _in(&"check_in_silent", heard[1]), str(heard))
	radio.check_ins = false
	radio.clear()

	# --- A tug pulls you back the way you came. ---
	tether.can_be_held = true
	player.global_position = Vector3(0, player.global_position.y, 0)
	tether.reset()
	await _frames(5)
	await _walk(Vector3(0, 0, -12))
	var back: Vector3 = tether.points.back() - player.global_position
	back.y = 0
	var tugs := [0]
	tether.tugged.connect(func(_s: float) -> void: tugs[0] += 1)
	player.velocity = Vector3.ZERO
	tether.tug(6.0)
	var v := player.velocity
	v.y = 0
	_check("a tug yanks you back along the rope", v.length() > 3.0 and v.normalized().dot(back.normalized()) > 0.9,
			"v %s back %s" % [v, back.normalized()])
	_check("and you feel it", player._trauma > 0.1 and tugs[0] == 1)
	await _frames(30)

	# --- A Still takes hold of the rope while you're away from it. ---
	var mid := tether.closest_on_rope(player.global_position.lerp(tether.points.back() as Vector3, 0.5) + Vector3(0, 1.0, 0))
	var w := director.spawn_at(Vector3(mid.x + 0.4, player.global_position.y, mid.z))
	player.rotation.y = 0.0 # Facing away from it.
	var held := [null]
	tether.held_by.connect(func(h: Node3D) -> void: held[0] = h)
	await _frames(70)
	_check("a Still in reach of the rope takes hold", w.holding_rope and tether.holders.has(w) and held[0] == w,
			"dist to rope %.2f" % tether.distance_to_rope(w.global_position + Vector3(0, 1.1, 0)))
	var normal := tether.reel_speed
	_check("the haul drags with a hand on it", tether.haul_speed() < normal * 0.6, "%.2f of %.2f" % [tether.haul_speed(), normal])
	var at := w.global_position
	tugs[0] = 0
	await _frames(60 * 6)
	_check("it stays holding, it doesn't follow", w.global_position.distance_to(at) < 0.05)
	_check("and it pulls the line", tugs[0] >= 1, "%d tugs" % tugs[0])

	# Go back along the rope and look at it.
	var let := [false]
	tether.let_go.connect(func(_h: Node3D) -> void: let[0] = true)
	player.rotation.y = atan2(-(w.global_position - player.global_position).x, -(w.global_position - player.global_position).z)
	await _frames(90)
	_check("seen from far off, it holds on", not let[0] and w.holding_rope)
	await _walk(Vector3(w.global_position.x, 0, w.global_position.z - 2.6))
	var to_w := w.global_position - player.global_position
	player.rotation.y = atan2(-to_w.x, -to_w.z)
	player.head.rotation.x = -0.05
	await _frames(110)
	_check("look it in the face and it lets go", let[0] and not w.holding_rope and tether.holders.is_empty())
	w.queue_free()
	director.watchers.erase(w)
	await _frames(5)

	# --- Cutting the rope frees it of every hand. ---
	var w2 := director.spawn_at(player.global_position + Vector3(0, 0, -3))
	await _frames(2)
	w2.try_grab_rope(true)
	_check("forced onto the rope", tether.holders.size() == 1)
	tether.cut_line()
	await _frames(5)
	_check("cut, nothing holds the line", tether.holders.is_empty() and not w2.holding_rope)

	print("RESULT: " + ("ALL PASSED" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(1 if failures else 0)


func _walk(to: Vector3, seconds := 10.0) -> void:
	var budget := int(60 * seconds)
	while budget > 0:
		budget -= 1
		var d := Vector2(to.x - player.global_position.x, to.z - player.global_position.z)
		if d.length() < 0.25:
			break
		player.rotation.y = atan2(-d.x, -d.y)
		Input.action_press("move_forward")
		await get_tree().physics_frame
	Input.action_release("move_forward")
	await _frames(20)
