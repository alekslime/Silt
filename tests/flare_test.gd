extends Node
## Automated check of flares and the line knife, in the test room. Run headless:
##   godot --headless --path . --fixed-fps 60 res://tests/flare_test.tscn

const ROOM := preload("res://scenes/levels/test_room.tscn")
const FLARE := preload("res://scenes/flare/flare.tscn")
const CROWD := preload("res://scenes/unclean/crowd.tscn")

var room: Node
var player: Player
var tether: Tether
var director: UncleanDirector
var failures := 0


func _ready() -> void:
	room = ROOM.instantiate()
	room.get_node("%Director").enabled = false
	add_child(room)
	player = room.get_node("%Player")
	tether = room.get_node("%Tether")
	director = room.get_node("%Director")
	_run.call_deferred()


func _check(name: String, ok: bool, detail := "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + ("" if detail == "" else "  (" + detail + ")"))
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _run() -> void:
	await _frames(20)
	player.global_position = Vector3(0, player.global_position.y, -8)
	player.rotation.y = 0.0 # Facing -Z; everything below happens behind.
	tether.reset()
	await _frames(10)
	var p0 := player.global_position
	player.equipment.has_pistol = false

	# --- A Watcher behind the subject walks in, until a flare holds it. ---
	var w := director.spawn_at(p0 + Vector3(0, 0, 9))
	await _frames(60)
	var d0 := _flat(w.global_position, player.global_position)
	await _frames(60)
	var d1 := _flat(w.global_position, player.global_position)
	_check("unwatched, the Watcher comes", d1 < d0 - 0.5, "%.2f -> %.2f" % [d0, d1])

	var f := FLARE.instantiate() as Flare
	room.get_node("%Director").get_parent().add_child(f)
	f.global_position = w.global_position + Vector3(1.5, 0.3, -0.5)
	await _frames(20)
	var held_at := w.global_position
	await _frames(120)
	_check("a burning flare holds it", w.flare_held and w.global_position.distance_to(held_at) < 0.05,
			"held %s moved %.3f" % [w.flare_held, w.global_position.distance_to(held_at)])
	_check("the flare lights the place", f.light.light_energy > 0.0 and f.burning)

	f.age = f.burn_time - 0.05 # Out it goes.
	await _frames(10)
	_check("the flare burns out", not f.burning and not f.light.visible)
	var freed_at := w.global_position
	await _frames(60)
	_check("when it goes out, the Watcher moves at once", w.global_position.distance_to(freed_at) > 0.5,
			"moved %.2f" % w.global_position.distance_to(freed_at))
	w.queue_free()
	director.watchers.erase(w)
	await _frames(5)

	# --- A crowd behind the subject: a flare among them holds them all. ---
	var crowd := CROWD.instantiate() as Crowd
	director.add_child(crowd)
	await _frames(2)
	for i in 6:
		crowd.add_figure(p0 + Vector3(-2.5 + i, 0, 10 + (i % 2)), true, 0.5)
	await _frames(60)
	var before := []
	for i in crowd.count:
		before.append(crowd.position_of(i))
	await _frames(30)
	var moved := 0.0
	for i in crowd.count:
		moved = maxf(moved, crowd.position_of(i).distance_to(before[i]))
	_check("unwatched, the crowd comes", moved > 0.3, "%.2f" % moved)

	var f2 := FLARE.instantiate() as Flare
	director.get_parent().add_child(f2)
	f2.global_position = crowd.position_of(2) + Vector3(0, 0.3, -1.5)
	await _frames(30)
	before.clear()
	for i in crowd.count:
		before.append(crowd.position_of(i))
	await _frames(90)
	moved = 0.0
	for i in crowd.count:
		moved = maxf(moved, crowd.position_of(i).distance_to(before[i]))
	_check("a flare among them holds them all", crowd.held_count() == crowd.count and moved < 0.05,
			"held %d of %d, moved %.3f" % [crowd.held_count(), crowd.count, moved])
	f2.age = f2.burn_time - 0.05
	await _frames(10)
	before.clear()
	for i in crowd.count:
		before.append(crowd.position_of(i))
	await _frames(40)
	var all_moved := true
	for i in crowd.count:
		all_moved = all_moved and crowd.position_of(i).distance_to(before[i]) > 0.2
	_check("it gutters out and they all move at once", crowd.held_count() == 0 and all_moved,
			"held %d" % crowd.held_count())
	crowd.clear()
	crowd.queue_free()
	await _frames(5)

	# --- Throwing flares from the kit. ---
	var eq := player.equipment
	eq.flares = 1
	var out := [0]
	eq.no_flares.connect(func() -> void: out[0] += 1)
	Input.action_press("fire")
	await _frames(2)
	Input.action_release("fire")
	await _frames(40)
	var thrown := get_tree().get_nodes_in_group(&"flares")
	_check("left mouse strikes and throws a flare", eq.flares == 0 and thrown.size() == 1, "%d left, %d lit" % [eq.flares, thrown.size()])
	if thrown.size() == 1:
		var tf := thrown[0] as Flare
		_check("it flies ahead of the subject", _flat(tf.global_position, p0) > 2.0 and (tf.global_position - p0).z < 0.0,
				str(tf.global_position - p0))
		tf.age = tf.burn_time
	await _frames(50)
	Input.action_press("fire")
	await _frames(2)
	Input.action_release("fire")
	await _frames(5)
	_check("with none left it says so", out[0] == 1)

	# --- The line knife. ---
	tether.reset()
	await _frames(5)
	var refusals: Array[String] = []
	eq.cut_refused.connect(func(r: String) -> void: refusals.append(r))
	Input.action_press("cut")
	await _frames(30)
	Input.action_release("cut")
	_check("no knife, no cutting", not tether.cut and eq.cutting == 0.0)
	eq.has_knife = true
	player.rappelling = true
	Input.action_press("cut")
	await _frames(30)
	Input.action_release("cut")
	player.rappelling = false
	await _frames(5)
	_check("won't cut while hanging on it", not tether.cut and refusals.size() == 1 and "HANGING" in refusals[0], str(refusals))
	Input.action_press("cut")
	await _frames(60)
	_check("sawing takes a while", not tether.cut and eq.cutting > 0.3, "%.2f" % eq.cutting)
	Input.action_release("cut")
	await _frames(30)
	_check("letting go stops it", eq.cutting < 0.2, "%.2f" % eq.cutting)
	var cut_sig := [false]
	tether.line_cut.connect(func() -> void: cut_sig[0] = true)
	Input.action_press("cut")
	await _frames(int(60 * (eq.cut_time + 0.3)))
	Input.action_release("cut")
	_check("held long enough, the rope is cut", tether.cut and cut_sig[0])
	_check("off the harness", not player.harnessed)
	var refused := [""]
	tether.reel_refused.connect(func(r: String) -> void: refused[0] = r)
	Input.action_press("reel")
	await _frames(3)
	Input.action_release("reel")
	_check("nobody can haul you now", "CUT" in refused[0] and tether.reel_state == Tether.ReelState.IDLE, refused[0])
	var far := player.global_position + Vector3(0, 0, -15)
	player.global_position = far
	await _frames(10)
	_check("no rope holds you back", player.global_position.distance_to(far) < 0.5)
	var hud := room.get_node("HUD") as Hud
	await _frames(5)
	_check("the gauge says CUT", "ROPE   CUT" in hud._gauge.text, hud._gauge.text.get_slice("\n", 0))

	print("RESULT: " + ("ALL PASSED" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(1 if failures else 0)
