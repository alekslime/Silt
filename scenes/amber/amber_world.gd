extends Level
## The Amber world. Ours, not from the test logs: a world of golden dunes
## under a low sun, littered with the bones of giants, where a sunken
## basilica's bell tower still stands. Something enormous lives here.
##
## The subject walks about 230 m to the steeple and takes the Tears round
## kept inside, then is reeled home. The Unburied wanders the dunes; out in
## the open it notices you, and its hand comes down. Dunes, ribs and ruins
## hide you from it, and the sandstorms that blow through blind it, for a
## while. Once the round is taken, the storms stop and it knows.

enum Phase { OUT, RETURN, DONE }

@export var sand_material: Material = preload("res://materials/amber_sand.tres")
@export var stone_material: Material = preload("res://materials/amber_stone.tres")
@export var bone_material: Material = preload("res://materials/amber_bone.tres")
@export var storm_every := Vector2(60.0, 100.0) ## Seconds between storms (random in range).
@export var storm_length := 18.0
@export var clear_fog := 0.0017
@export var storm_fog := 0.05

@onready var dunes: Node3D = %Dunes
@onready var giant: Giant = %Giant
@onready var distant: Node3D = %Distant
@onready var world_env: WorldEnvironment = $View/SubViewport/World/WorldEnvironment
@onready var wind: AudioStreamPlayer = %Wind
@onready var storm_sand: GPUParticles3D = %StormSand

var phase := Phase.OUT
var storm := 0.0 ## Current storm strength, 0..1.
var _storm_timer := 0.0
var _storm_left := 0.0
var _elapsed := 0.0
var _slams := 0
var _rounds_at_start := 0
var _warned := false


func _ready() -> void:
	_dress(dunes)
	super()
	_rounds_at_start = player.equipment.rounds
	_storm_timer = randf_range(storm_every.x, storm_every.y) * 0.6
	hud.world_name = "AMBER"
	hud.set_objective("REACH THE STEEPLE")
	giant.crushed.connect(_on_crushed)
	giant.noticed.connect(func(): hud.show_prompt("IT HAS SEEN YOU — RUN, OR GET UNDER SOMETHING", 3.0))
	giant.slammed.connect(func(_p): _slams += 1)
	player.equipment.fired.connect(func(_t): giant.hear(player.global_position, 0.7))
	player.equipment.picked_up.connect(_on_picked_up)


## Gives the imported landmarks their PS1 materials.
func _dress(root: Node) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		var mat: Material = null
		if n.begins_with("Dunes"):
			mat = sand_material
		elif n.begins_with("Steeple") or n.begins_with("Ruins"):
			mat = stone_material
		elif n.begins_with("Ribs") or n.begins_with("Skull"):
			mat = bone_material
		if mat:
			(mi as MeshInstance3D).material_override = mat


func _process(delta: float) -> void:
	super(delta)
	if phase != Phase.DONE:
		_elapsed += delta
	_update_storm(delta)
	# The picture breaks up while it's looking at you, and badly under a hand.
	var dread := giant.awareness * 0.35 + (0.45 if giant.is_attacking() else 0.0)
	post.set_shader_parameter("signal_loss", maxf(director.signal_level(), dread))
	if giant.awareness > 0.5 and not _warned and not giant.is_attacking():
		_warned = true
		hud.show_prompt("SOMETHING HAS TURNED THIS WAY", 2.5)
	elif giant.awareness < 0.2:
		_warned = false


func _physics_process(delta: float) -> void:
	super(delta)
	if phase == Phase.DONE and hud._debrief.visible and Input.is_action_just_pressed("interact"):
		get_tree().change_scene_to_file(MENU)


func _update_storm(delta: float) -> void:
	if phase == Phase.OUT:
		if _storm_left > 0.0:
			_storm_left -= delta
		else:
			_storm_timer -= delta
			if _storm_timer <= 0.0:
				_storm_left = storm_length
				_storm_timer = randf_range(storm_every.x, storm_every.y)
				hud.show_prompt("SANDSTORM — IT CAN'T SEE YOU", 3.0)
	else:
		_storm_left = 0.0
	var want := 1.0 if _storm_left > 0.0 else 0.0
	storm = move_toward(storm, want, delta / 4.0)
	world_env.environment.fog_density = lerpf(clear_fog, storm_fog, storm * storm)
	giant.blind = storm > 0.55
	wind.volume_db = lerpf(-10.0, 2.0, storm)
	wind.pitch_scale = lerpf(0.9, 1.25, storm)
	storm_sand.global_position = player.global_position + Vector3(0, 2, 0)
	storm_sand.emitting = storm > 0.15


func _on_picked_up(item: StringName) -> void:
	if item != &"tears_round" or phase != Phase.OUT:
		return
	phase = Phase.RETURN
	hud.set_objective("GET BACK TO THE MIRROR — HOLD R TO BE REELED IN")
	hud.show_prompt("THE WIND DIES DOWN", 3.0)
	giant.awareness_scale = 1.8
	giant.awareness = maxf(giant.awareness, 0.7)
	giant.hear(player.global_position, 0.0)
	for g in distant.get_children():
		if g is Giant:
			(g as Giant).awareness = 1.0 # The far ones turn to look.


func _on_returned() -> void:
	phase = Phase.DONE
	hud.set_objective("")
	giant.set_physics_process(false)
	var eq := player.equipment
	var t := int(_elapsed)
	var got := eq.tears_rounds > 0
	var lines := PackedStringArray([
		"SCP-093 — TEST LOG, AMBER (UNLISTED)",
		"",
		"Subject recovered through the mirror.",
		"Time on the far side: %02d:%02d" % [t / 60, t % 60],
		"Rounds fired: %d of %d" % [_rounds_at_start - eq.rounds, _rounds_at_start],
		"Tears round recovered: %s" % ("YES" if got else "NO"),
		"Times the entity struck: %d" % _slams,
		"",
		"Test %s." % ("complete" if got else "aborted: objective not reached"),
		"",
		"E — BACK TO TEST SELECTION",
	])
	hud.show_debrief("\n".join(lines))


func _on_crushed() -> void:
	if phase == Phase.DONE:
		return
	phase = Phase.DONE
	player.shake(1.0)
	hud.flash_banner("SUBJECT LOST", Color.BLACK, Color(0.75, 0.1, 0.08))
	await get_tree().create_timer(2.6).timeout
	get_tree().reload_current_scene()


func _on_lost() -> void:
	_on_crushed()
