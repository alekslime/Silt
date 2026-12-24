extends Level
## The Violet world, after the Violet test log: an overgrown city at dusk and
## the X.E.A. Research Partners tower at the end of its avenue.
##
## The lift goes from the lobby to floor 74, the recovery ward: the tubes,
## the patient ledger, the sin charts. The cable runs down the lift shaft, so
## Control can't reel the subject in from up there; they have to ride down.
## On the way down the lift stops at 13, a floor the panel doesn't have, and
## the power dies. A breaker across the dark office brings it back, if the
## subject can reach it among what stands between the desks.
##
## Back in the lobby the avenue has filled with Unclean. A car is parked at
## the kerb. Control can't reel in a subject in a moving vehicle: drive as
## close to the mirror as you dare, then get out and stand still.

enum Phase { STREET, TOWER, WARD, FLOOR13, DESCENT, CHASE, DONE }

const LOBBY_DOOR_Z := -130.0
const STOP_LOBBY := 0
const STOP_13 := 1
const STOP_74 := 2

@export var street_figures := 16
@export var chase_crowd := 170
@export var floor13_crowd := 22
@export var asphalt_material: Material = preload("res://materials/violet_asphalt.tres")
@export var paving_material: Material = preload("res://materials/violet_paving.tres")

@onready var lift: Lift = %Lift
@onready var car: Car = %Car
@onready var crowd: Crowd = %Crowd
@onready var crowd13: Crowd = %Crowd13
@onready var breaker: Breaker = %Breaker
@onready var floor13_lights: Node3D = %Floor13Lights
@onready var emergency: OmniLight3D = %Emergency
@onready var wind: AudioStreamPlayer = %Wind
@onready var ground: CSGShape3D = %Ground
@onready var road: CSGShape3D = %Road

var phase := Phase.STREET
var _elapsed := 0.0
var _rounds_at_start := 0
var _read := {} ## "ledger", "chart", "directory" -> true
var _visited_13 := false
var _drove := false
var _chase_live := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	ground.material = paving_material
	road.material = asphalt_material
	super()
	_rng.seed = 7474
	_rounds_at_start = player.equipment.rounds
	hud.world_name = "VIOLET"
	hud.set_objective("ENTER THE X.E.A. TOWER")
	player.equipment.document_opened.connect(_on_document)
	lift.arrived.connect(_on_lift_arrived)
	lift.departed.connect(_on_lift_departed)
	lift.snagged.connect(func(): hud.show_prompt("THE CABLE HAS CAUGHT ON SOMETHING — FREE IT FIRST", 3.5))
	breaker.armed = false
	breaker.thrown.connect(_on_breaker)
	car.entered.connect(_on_car_entered)
	car.refused.connect(func(r): hud.show_prompt(r, 2.0))
	floor13_lights.visible = false
	emergency.visible = false
	# A few already stand in the avenue, facing the mirror.
	var placed := 0
	while placed < street_figures:
		var p := Vector3(_rng.randf_range(-12, 12), 0, _rng.randf_range(-30, -120))
		if absf(p.x) < 3.0:
			continue
		crowd.add_figure(p, false)
		placed += 1


func _process(delta: float) -> void:
	super(delta)
	if phase != Phase.DONE:
		_elapsed += delta
	var up := player.global_position.y > 3.0
	tether.reel_lock = "CONTROL CAN'T REEL YOU DOWN A LIFT SHAFT — TAKE THE LIFT DOWN" if up else ""
	match phase:
		Phase.STREET:
			if player.global_position.z < LOBBY_DOOR_Z - 1.0:
				phase = Phase.TOWER
				hud.set_objective("TAKE THE LIFT TO FLOOR 74")
		Phase.CHASE:
			if not _chase_live and player.global_position.z > LOBBY_DOOR_Z + 0.5:
				_start_chase()


func _physics_process(delta: float) -> void:
	super(delta)
	if phase == Phase.DONE and hud._debrief.visible and Input.is_action_just_pressed("interact"):
		get_tree().change_scene_to_file(MENU)


func _on_document(doc: Dictionary) -> void:
	var title := String(doc.get("title", ""))
	if title.contains("LEDGER") and not _read.has("ledger"):
		_read["ledger"] = true
		hud.set_objective("GO BACK DOWN")
		lift.interrupt = STOP_13 # The next ride down stops where it shouldn't.
	elif title.contains("SIN CHART"):
		_read["chart"] = true
	elif title.contains("DIRECTORY"):
		_read["directory"] = true


func _on_lift_departed(_from: int, _to: int) -> void:
	if phase == Phase.FLOOR13:
		# The doors are shut: what stood on 13 stays on 13.
		phase = Phase.DESCENT
		crowd13.clear()
		hud.set_objective("")


func _on_lift_arrived(stop: int) -> void:
	match stop:
		STOP_74:
			if phase == Phase.TOWER or phase == Phase.STREET:
				phase = Phase.WARD
				hud.set_objective("FIND THE PATIENT LEDGER")
		STOP_13:
			_arrive_at_13()
		STOP_LOBBY:
			if phase == Phase.DESCENT:
				phase = Phase.CHASE
				hud.set_objective("GET BACK TO THE MIRROR — THE CAR IS OUTSIDE")
				_fill_the_avenue()


func _arrive_at_13() -> void:
	phase = Phase.FLOOR13
	_visited_13 = true
	hud.show_prompt("13", 2.0)
	# Whoever works here has been waiting among the desks.
	var placed := 0
	var tries := 0
	while placed < floor13_crowd and tries < 2000:
		tries += 1
		var p := Vector3(_rng.randf_range(-18.5, 18.5), lift.global_position.y + lift.stops[STOP_13],
				_rng.randf_range(-168.5, -131.5))
		if Vector2(p.x, p.z + 146.0).length() < 6.0: # Not right outside the doors.
			continue
		if crowd13.add_ring(p, 0.0, 0.01, 1, 1.4) == 1:
			placed += 1
	crowd13.activate_all()
	await get_tree().create_timer(1.4).timeout
	lift.set_power(false)
	emergency.visible = true
	breaker.armed = true
	hud.set_objective("THE LIFT HAS NO POWER — FIND THE BREAKER")


func _on_breaker() -> void:
	floor13_lights.visible = true
	emergency.visible = false
	crowd13.sight_distance = 26.0 # In the light they can be watched from across the room.
	lift.set_power(true)
	hud.set_objective("BACK TO THE LIFT — PRESS L")


func _fill_the_avenue() -> void:
	# They came while the subject was upstairs: the length of the avenue, a
	# few already at the lobby doors, a few waiting by the mirror.
	var added := 0
	var tries := 0
	while added < chase_crowd and tries < chase_crowd * 40:
		tries += 1
		var p := Vector3(_rng.randf_range(-12.5, 12.5), 0, _rng.randf_range(-126, -8))
		if crowd.add_ring(p, 0.0, 0.01, 1, 1.5, car.global_position, 4.0, false) == 1:
			added += 1
	crowd.add_ring(Vector3.ZERO, 6.0, 12.0, 8, 1.5, Vector3(0, 0, -2.5), 5.0, false)


func _on_car_entered() -> void:
	_drove = true
	_start_chase()


func _start_chase() -> void:
	if _chase_live or phase != Phase.CHASE:
		return
	_chase_live = true
	crowd.activate_all()


func _on_returned() -> void:
	phase = Phase.DONE
	hud.set_objective("")
	crowd.set_physics_process(false)
	crowd13.set_physics_process(false)
	var eq := player.equipment
	var t := int(_elapsed)
	var yes := func(k: String) -> String: return "YES" if _read.has(k) else "NO"
	var lines := PackedStringArray([
		"SCP-093 — TEST LOG, VIOLET",
		"",
		"Subject recovered through the mirror.",
		"Time on the far side: %02d:%02d" % [t / 60, t % 60],
		"Rounds fired: %d of %d" % [_rounds_at_start - eq.rounds, _rounds_at_start],
		"Patient ledger, ward 74, recovered: %s" % yes.call("ledger"),
		"Sin chart recovered: %s" % yes.call("chart"),
		"Building directory recorded: %s" % yes.call("directory"),
		"Floor 13: %s" % ("SUBJECT REPORTS IT EXISTS" if _visited_13 else "not seen"),
		"Returned by vehicle: %s" % ("YES" if _drove else "NO"),
		"Unclean observed in the avenue: %d" % crowd.count,
		"",
		"Test %s." % ("complete" if _read.has("ledger") else "aborted: objective not reached"),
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
