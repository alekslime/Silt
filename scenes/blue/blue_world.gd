extends Level
## The Blue world, after the Blue test log.
##
## The subject arrives at the mirror on a dark blue plain. A square hole
## about 50 m out drops 100 m into a concrete tunnel with six doors on
## alternating sides and a seventh at the end, where a figure stands. Room 3
## holds a cot, cereal boxes, dried-out water bottles, a newspaper clipping
## and the field knife. Taking the knife is the cue: on the way back the
## crowd builds behind the subject, up to 37, and something pulls the cable.
##
## Reaching the mirror ends the test with a debrief. Being Lost restarts it.

enum Phase { PLAIN, SHAFT, TUNNEL, RETURN, DONE }

@export var ground_material: Material = preload("res://materials/blue_ground.tres")
@export var crowd_size := 37

@onready var plain: Node3D = %Plain
@onready var figure: Figure = %Figure
@onready var crawler: Crawler = %Crawler
@onready var screech: AudioStreamPlayer = %Screech
@onready var wind: AudioStreamPlayer = %Wind
@onready var hum: AudioStreamPlayer = %Hum

var phase := Phase.PLAIN
var _elapsed := 0.0
var _next_tug := 0.0
var _rounds_at_start := 0


func _ready() -> void:
	for mi in plain.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = ground_material
	figure.visible = false
	figure.set_physics_process(false)
	super()
	_rounds_at_start = player.equipment.rounds
	player.equipment.picked_up.connect(_on_picked_up)
	hud.world_name = "BLUE"
	hud.set_objective("FIND THE HOLE")


func _process(delta: float) -> void:
	super(delta)
	if phase != Phase.DONE:
		_elapsed += delta
	_mix_ambience(delta)
	match phase:
		Phase.PLAIN:
			if player.shaft:
				phase = Phase.SHAFT
				hud.set_objective("LOWER YOURSELF DOWN THE SHAFT")
		Phase.SHAFT:
			if player.global_position.y < -95.0 and player.is_on_floor():
				_arrive_in_tunnel()
		Phase.RETURN:
			_next_tug -= delta
			if _next_tug <= 0.0:
				_next_tug = randf_range(12.0, 22.0)
				tether.tug(4.5)


func _physics_process(delta: float) -> void:
	super(delta)
	if phase == Phase.DONE and hud._debrief.visible and Input.is_action_just_pressed("interact"):
		get_tree().change_scene_to_file(MENU)


func _arrive_in_tunnel() -> void:
	phase = Phase.TUNNEL
	screech.play()
	figure.visible = true
	figure.set_physics_process(true)
	hud.set_objective("SEARCH THE ROOMS")


func _on_picked_up(item: StringName) -> void:
	if item == &"knife" and phase == Phase.TUNNEL:
		phase = Phase.RETURN
		_next_tug = randf_range(8.0, 14.0)
		hud.set_objective("GET BACK TO THE MIRROR — HOLD R TO BE REELED IN")
		director.burst(crowd_size, 0.8)
		crawler.groan.play()


## Wind on the plain, hum in the tunnel, crossfaded by depth.
func _mix_ambience(delta: float) -> void:
	var depth := clampf(-player.global_position.y / 100.0, 0.0, 1.0)
	var w := linear_to_db(maxf(1.0 - depth * 1.6, 0.001)) - 6.0
	var h := linear_to_db(maxf((depth - 0.7) / 0.3, 0.001)) - 10.0
	wind.volume_db = lerpf(wind.volume_db, w, 1.0 - exp(-2.0 * delta))
	hum.volume_db = lerpf(hum.volume_db, h, 1.0 - exp(-2.0 * delta))


func _on_returned() -> void:
	phase = Phase.DONE
	hud.set_objective("")
	director.enabled = false
	var eq := player.equipment
	var t := int(_elapsed)
	var lines := PackedStringArray([
		"SCP-093 — TEST LOG, BLUE",
		"",
		"Subject recovered through the mirror.",
		"Time on the far side: %02d:%02d" % [t / 60, t % 60],
		"Rounds fired: %d of %d" % [_rounds_at_start - eq.rounds, _rounds_at_start],
		"Field knife recovered: %s" % ("YES" if eq.has_knife else "NO"),
		"Documents recovered: %d" % eq.documents.size(),
		"Unclean observed: %d" % director.watchers.size(),
		"",
		"Test %s." % ("complete" if eq.has_knife else "aborted: objective not reached"),
		"",
		"E — BACK TO TEST SELECTION",
	])
	hud.show_debrief("\n".join(lines))


func _on_lost() -> void:
	hud.flash_banner("SUBJECT LOST", Color.BLACK, Color(0.75, 0.1, 0.08))
	director.enabled = false
	phase = Phase.DONE
	await get_tree().create_timer(2.6).timeout
	get_tree().reload_current_scene()
