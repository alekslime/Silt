extends Node
## Automated check of the Amber world and the Unburied. Run headless:
##   godot --headless --path . --fixed-fps 60 res://tests/amber_test.tscn
## Exits with code 0 on success, 1 on failure.

const WORLD := preload("res://scenes/amber/amber_world.tscn")
const STEEPLE := Vector3(35, 0, -230)

var world: Node
var player: Player
var eq: Equipment
var giant: Giant
var tether: Tether
var hud: Hud
var failures := 0
var crushed := 0
var slams: Array[Vector3] = []
var noticed := 0


func _ready() -> void:
	world = WORLD.instantiate()
	add_child(world)
	player = world.get_node("%Player")
	eq = player.equipment
	giant = world.get_node("%Giant")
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


## Puts the subject at p, on the sand there unless `snap` is off (a floor under a roof).
func _put(p: Vector3, yaw := 0.0, pitch := 0.0, snap := true) -> void:
	if snap:
		p.y = giant._ground(p).y + 0.05
	player.global_position = p
	player.velocity = Vector3.ZERO
	player.rotation.y = yaw
	player.head.rotation.x = pitch
	await _frames(3)


func _calm() -> void:
	giant.awareness = 0.0
	giant._cooldown = 0.0
	for i in 2:
		if giant._arms[i].state != Giant.Arm.PLANTED:
			giant._arms[i].state = Giant.Arm.PLANTED
			giant._arms[i].plant = giant._ground(giant._arms[i].pos)
	giant.snd_rumble.stop()


func _run() -> void:
	await world.ready_to_play
	await _frames(10)
	# Keep the test in charge of deaths and the weather.
	giant.crushed.disconnect(world._on_crushed)
	giant.crushed.connect(func(): crushed += 1)
	giant.slammed.connect(func(p): slams.append(p))
	giant.noticed.connect(func(): noticed += 1)
	giant.route = PackedVector3Array()
	world._storm_timer = 9999.0
	for g in world.get_node("%Distant").get_children():
		g.set_physics_process(false)

	_check("subject stands on the sand", player.is_on_floor() and absf(player.global_position.y) < 0.6,
			"y=%.2f" % player.global_position.y)
	_check("view reaches the horizon", player.camera.far >= 2000.0, "far=%.0f" % player.camera.far)
	_check("objective: reach the steeple", hud._objective.text.contains("STEEPLE"), hud._objective.text)

	# --- Sight ------------------------------------------------------------
	giant.teleport(Vector3(0, 0, -260), 0.0) # Facing -Z, away... it sees from its head anyway.
	giant.yaw = PI
	giant.teleport(Vector3(0, 0, -260), PI) # Facing the subject (+Z).
	await _put(Vector3(0, 0, -60))
	_calm()
	await _frames(60)
	_check("sees a subject out in the open", giant.sees_player)
	var still := giant.awareness
	_calm()
	Input.action_press("move_left")
	Input.action_press("sprint")
	await _frames(60)
	Input.action_release("move_left")
	Input.action_release("sprint")
	var moving := giant.awareness
	_check("attention grows, faster when moving", still > 0.0 and moving > still * 2.0,
			"still %.3f, sprinting %.3f per second" % [still, moving])

	# Behind the dead giant's skull it can't see you.
	giant.teleport(Vector3(38, 0, -420), PI)
	await _put(Vector3(38, 0, -134))
	await _frames(20)
	_check("a ruin hides you (the skull)", not giant.sees_player)

	# A storm blinds it.
	await _put(Vector3(0, 0, -60))
	giant.teleport(Vector3(0, 0, -260), PI)
	world._storm_left = 30.0
	await _frames(60 * 5)
	_check("a sandstorm blinds it", giant.blind and not giant.sees_player, "storm %.2f" % world.storm)
	var fog: float = world.world_env.environment.fog_density
	_check("the storm closes the view in", fog > world.clear_fog * 5.0, "fog %.4f" % fog)
	world._storm_left = 0.0
	await _frames(60 * 5)
	_check("the storm passes", not giant.blind)

	# --- The hand -------------------------------------------------------------
	# Out in the open and still: it comes down on you.
	await _put(Vector3(0, 0, -175))
	_calm()
	crushed = 0
	slams.clear()
	giant.hear(player.global_position, 1.0)
	await _frames(5)
	_check("full attention raises a hand", noticed >= 1 and giant.is_attacking())
	await _frames(20)
	_check("a shadow falls under the hand", giant._decal.visible)
	for i in 60 * 8:
		await get_tree().physics_frame
		player.global_position.x = 0.0
		player.global_position.z = -175.0
		if crushed > 0:
			break
	_check("standing still under it is death", crushed == 1, "slams %d" % slams.size())

	# Sprinting away from the shadow: it misses, but the ground throws you.
	await _frames(60 * 4)
	_calm()
	await _put(Vector3(0, 0, -175), PI / 2) # Facing -X.
	crushed = 0
	slams.clear()
	giant.hear(player.global_position, 1.0)
	await _frames(70) # The hand rises over the subject: run when it's overhead.
	Input.action_press("move_forward")
	Input.action_press("sprint")
	var t := 0
	while slams.is_empty() and t < 60 * 8:
		await get_tree().physics_frame
		t += 1
	Input.action_release("move_forward")
	Input.action_release("sprint")
	var miss := slams[0].distance_to(player.global_position) if not slams.is_empty() else 0.0
	_check("outrunning the shadow, the hand misses", slams.size() == 1 and crushed == 0 and miss > giant.crush_radius
			and miss < 60.0 and player.global_position.y > -5.0,
			"landed %.1f m away: hand %s, subject %s, giant %s" % [miss, slams[0] if slams.size() else Vector3(), player.global_position, giant.global_position])
	await _frames(10)
	_check("the impact shakes the subject", player._trauma > 0.1, "trauma %.2f" % player._trauma)

	# Under the steeple's roof the hand can't reach you.
	await _frames(60 * 4)
	_calm()
	giant.teleport(STEEPLE + Vector3(0, 0, -90), PI)
	await _put(STEEPLE + Vector3(1.2, 0, 1.2), 0.0, 0.0, false)
	crushed = 0
	slams.clear()
	giant.hear(player.global_position, 1.0)
	t = 0
	while slams.is_empty() and t < 60 * 10:
		await get_tree().physics_frame
		player.global_position.x = STEEPLE.x + 1.2
		player.global_position.z = STEEPLE.z + 1.2
		t += 1
	_check("the hand comes down on the steeple", slams.size() == 1,
			"%s" % (str(slams[0]) if slams.size() > 0 else "no slam"))
	_check("under the roof, the subject lives", crushed == 0)

	# --- The round, and home ----------------------------------------------------
	_calm()
	giant.passive = true
	await _put(STEEPLE + Vector3(0, 0, 1.0), 0.0, 0.0, false)
	var found := false
	for i in 40:
		player.head.rotation.x = 0.1 - i * 0.04
		await _frames(2)
		if eq.looking_at is Pickup:
			found = true
			break
	_check("the Tears round on the pedestal", found and (eq.looking_at as Pickup).item == &"tears_round")
	Input.action_press("interact")
	await _frames(2)
	Input.action_release("interact")
	await _frames(2)
	_check("round taken", eq.tears_rounds == 1)
	_check("the return begins", world.phase == world.Phase.RETURN and giant.awareness_scale > 1.0)
	_check("objective: get back", hud._objective.text.contains("MIRROR"), hud._objective.text)
	world._storm_timer = 0.0
	await _frames(30)
	_check("no more storms", world._storm_left <= 0.0)

	# Reeled home over the dunes (the cable was laid by teleporting, so it
	# runs straight; this checks the drag over open, uneven ground).
	tether.reset()
	await _frames(5)
	await _put(Vector3(10, 0, -120))
	Input.action_press("reel")
	t = 0
	while t < 60 * 90 and world.phase != world.Phase.DONE:
		await get_tree().physics_frame
		t += 1
	Input.action_release("reel")
	_check("reeled home across the dunes", world.phase == world.Phase.DONE,
			"after %.1f s at %s" % [t / 60.0, player.global_position])
	_check("debrief shown", hud._debrief.visible and hud._debrief_text.text.contains("Tears round recovered: YES"))

	print("RESULT: " + ("ALL PASSED" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(1 if failures > 0 else 0)
