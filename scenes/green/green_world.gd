extends Level
## The Green world, after the Green test log: a 1950s farm at dusk. A dirt
## road leads from the mirror between cornfields to a farmhouse, a barn and
## a windmill. A few still figures stand far out in the fields, and a
## scarecrow that never seems to face the way it did.
##
## The farmer's diary is in the storm shelter behind the house. Reading it
## is the turn: the crickets stop, and while the subject is below ground
## three hundred Unclean come out of the corn and stand around the house.
## They wait while the subject is inside the house or the shelter; once the
## subject is out in the open they come, the way Watchers do, only when
## unwatched. Get back to the mirror.

enum Phase { ROAD, FARM, RETURN, DONE }

const HOUSE := Vector3(0, 0, -112)

@export var grass_material: Material = preload("res://materials/green_grass.tres")
@export var dirt_material: Material = preload("res://materials/green_dirt.tres")
@export var field_watchers := 14
@export var crowd_size := 300

@onready var crowd: Crowd = %Crowd
@onready var crickets: AudioStreamPlayer = %Crickets
@onready var ground: CSGShape3D = %Ground
@onready var road: CSGShape3D = %Road

var phase := Phase.ROAD
var _elapsed := 0.0
var _rounds_at_start := 0
var _read_photo := false
var _read_diary := false
var _crowd_out := false


func _ready() -> void:
	ground.material = grass_material
	road.material = dirt_material
	super()
	_rounds_at_start = player.equipment.rounds
	hud.world_name = "GREEN"
	hud.set_objective("FOLLOW THE ROAD TO THE FARM")
	player.equipment.document_opened.connect(_on_document)
	# A few of them already stand out in the fields, watching.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1053
	var placed := 0
	while placed < field_watchers:
		var x := rng.randf_range(-90, 90)
		var z := rng.randf_range(-30, -170)
		if absf(x) < 12.0 or Vector2(x - HOUSE.x, z - HOUSE.z).length() < 30.0:
			continue
		crowd.add_figure(Vector3(x, 0, z), false)
		placed += 1


func _process(delta: float) -> void:
	super(delta)
	if phase != Phase.DONE:
		_elapsed += delta
	match phase:
		Phase.ROAD:
			if player.global_position.z < -92.0:
				phase = Phase.FARM
				hud.set_objective("FIND THE FARMER'S DIARY")
		Phase.RETURN:
			# They wait around the house while the subject is in it or below it.
			crowd.waiting = _inside_house() or player.global_position.y < -1.0
	if _crowd_out:
		crickets.volume_db = move_toward(crickets.volume_db, -80.0, 30.0 * delta)


func _physics_process(delta: float) -> void:
	super(delta)
	if phase == Phase.DONE and hud._debrief.visible and Input.is_action_just_pressed("interact"):
		get_tree().change_scene_to_file(MENU)


func _inside_house() -> bool:
	var p := player.global_position - HOUSE
	return absf(p.x) < 5.0 and absf(p.z) < 4.0


func _on_document(doc: Dictionary) -> void:
	var title := String(doc.get("title", ""))
	if title.contains("PHOTOGRAPH"):
		_read_photo = true
	elif title.contains("DIARY") and not _read_diary:
		_read_diary = true
		_release_the_crowd()


func _release_the_crowd() -> void:
	phase = Phase.RETURN
	_crowd_out = true
	hud.set_objective("GET BACK TO THE MIRROR — HOLD R TO BE REELED IN")
	crowd.wait_center = HOUSE
	crowd.waiting = true
	# They come out of the corn while nobody can see: all around the house,
	# none right on top of the subject.
	crowd.add_ring(HOUSE, 24.0, 75.0, crowd_size - crowd.count, 1.3, player.global_position, 14.0)
	crowd.activate_all()


func _on_returned() -> void:
	phase = Phase.DONE
	hud.set_objective("")
	crowd.set_physics_process(false)
	var eq := player.equipment
	var t := int(_elapsed)
	var lines := PackedStringArray([
		"SCP-093 — TEST LOG, GREEN",
		"",
		"Subject recovered through the mirror.",
		"Time on the far side: %02d:%02d" % [t / 60, t % 60],
		"Rounds fired: %d of %d" % [_rounds_at_start - eq.rounds, _rounds_at_start],
		"Farmer's diary recovered: %s" % ("YES" if _read_diary else "NO"),
		"Family photograph recovered: %s" % ("YES" if _read_photo else "NO"),
		"Unclean observed around the house: %d" % crowd.count,
		"",
		"Test %s." % ("complete" if _read_diary else "aborted: objective not reached"),
		"",
		"E — BACK TO TEST SELECTION",
	])
	hud.show_debrief("\n".join(lines))


func _on_lost() -> void:
	if phase == Phase.DONE:
		return
	phase = Phase.DONE
	hud.flash_banner("SUBJECT LOST", Color.BLACK, Color(0.75, 0.1, 0.08))
	await get_tree().create_timer(2.6).timeout
	get_tree().reload_current_scene()
