extends Level
## The Yellow world, after the Yellow test log: an office tower that goes on
## for ever, and no cable. The subject comes through the washroom mirror on
## floor 0 and can only leave the same way: by laying the disc back on it.
##
## The terminal greets them by name. The lift goes down to the observation
## deck on −110, which looks out over an atrium where hundreds stand on the
## floor far below, looking up. A diary on the deck: the safe on 54, its
## combination, and "I suspect they are us."
##
## On the way up to 54 the lights go out, and when they come back there are
## fourteen people in the lift who were not there before. They do nothing.
## They stand there, facing the subject, and the doors won't close on them:
## to ride down again the lift has to be cleared. Knock them down with the
## 9mm, fast, or give them rest with the Tears revolver from the safe, at a
## cost that can't be paid back.
##
## Back on floor 0 the office has filled. Get to the mirror.

enum Phase { OFFICE, DECK, RIDE, SAFE, RETURN, DONE }

const STOP_DECK := 0
const STOP_0 := 1
const STOP_54 := 2
const ATRIUM_FLOOR := -80.0

@export var atrium_figures := 300
@export var office_crowd := 30
@export var carpet_material: Material = preload("res://materials/yellow_carpet.tres")

@onready var lift: Lift = %Lift
@onready var crowd: Crowd = %Crowd
@onready var cab_crowd: Crowd = %CabCrowd
@onready var atrium: Crowd = %Atrium
@onready var safe: WallSafe = %Safe
@onready var mirror_exit: Relay = %MirrorExit
@onready var greeting: Document = %Greeting

var phase := Phase.OFFICE
var subject_name := "SUBJECT"
var _elapsed := 0.0
var _rounds_at_start := 0
var _read := {}
var _fourteen := false
var _blackout := false
var _last_lift_y := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	super()
	_rng.seed = 311
	_rounds_at_start = player.equipment.rounds
	hud.world_name = "YELLOW"
	hud.set_objective("TAKE THE LIFT DOWN TO −110")
	var who := OS.get_environment("USERNAME")
	if who == "":
		who = OS.get_environment("USER")
	if who != "":
		subject_name = who.to_upper()
	greeting.text = greeting.text.replace("{NAME}", subject_name)
	mirror_exit.target = self
	player.equipment.document_opened.connect(_on_document)
	player.equipment.picked_up.connect(_on_picked_up)
	lift.arrived.connect(_on_lift_arrived)
	_last_lift_y = lift._y
	# The floor below the deck: everyone who ever worked here, looking up.
	var added := 0
	var tries := 0
	while added < atrium_figures and tries < atrium_figures * 20:
		tries += 1
		var p := Vector3(_rng.randf_range(-36, 36), ATRIUM_FLOOR, _rng.randf_range(-22, 40))
		if atrium.add_ring(p, 0.0, 0.01, 1, 1.3, Vector3.INF, 0.0, false) == 1:
			added += 1


## The mirror (via its Relay).
func prompt_for(_action: StringName) -> String:
	return "LAY THE DISC ON THE MIRROR" if phase != Phase.DONE else ""


func use(_action: StringName, _p: Player) -> void:
	if phase != Phase.DONE:
		_on_returned()


func _process(delta: float) -> void:
	super(delta)
	if phase != Phase.DONE:
		_elapsed += delta


func _physics_process(delta: float) -> void:
	super(delta)
	# Whatever is in the cab rides with it: the fourteen, standing or down.
	var dy := lift._y - _last_lift_y
	_last_lift_y = lift._y
	if dy != 0.0:
		for i in cab_crowd.count:
			var p := cab_crowd.position_of(i)
			if lift.contains(p + Vector3(0, -dy, 0)) or lift.contains(p):
				cab_crowd.shift(i, Vector3(0, dy, 0))
	if _read.has("diary") and not _fourteen and lift.moving and lift.target == STOP_54 \
			and lift.contains(player.global_position) \
			and absf(lift._y - lift.stops[lift.current]) > 6.0:
		_the_fourteen()
	if phase == Phase.DONE and hud._debrief.visible and Input.is_action_just_pressed("interact"):
		get_tree().change_scene_to_file(MENU)


func _on_document(doc: Dictionary) -> void:
	var title := String(doc.get("title", ""))
	if title.contains("DIARY") and not _read.has("diary"):
		_read["diary"] = true
		safe.known = true
		hud.set_objective("R. HALE'S SAFE — FLOOR 54")
		phase = Phase.RIDE
	elif title.contains("FAITHFUL OS"):
		_read["greeting"] = true


func _on_lift_arrived(stop: int) -> void:
	match stop:
		STOP_DECK:
			if phase == Phase.OFFICE:
				phase = Phase.DECK
				hud.set_objective("THE OBSERVATION DECK")
		STOP_54:
			if phase == Phase.RIDE:
				phase = Phase.SAFE
				hud.set_objective("FIND R. HALE'S SAFE")
		STOP_0:
			if phase == Phase.RETURN and crowd.count == 0:
				_fill_the_office()


## The lights go out between floors; when they come back, there are fourteen.
func _the_fourteen() -> void:
	_fourteen = true
	_blackout = true
	lift.set_power(false)
	player.set_light(false)
	await get_tree().create_timer(2.2).timeout
	var cab := lift.cab
	player.global_position = cab.global_transform * Vector3(0, 0.12, 0.55)
	var spots := [
		Vector2(-0.8, -0.75), Vector2(-0.4, -0.75), Vector2(0.0, -0.75), Vector2(0.4, -0.75), Vector2(0.8, -0.75),
		Vector2(-0.95, -0.3), Vector2(-0.55, -0.3), Vector2(0.0, -0.3), Vector2(0.55, -0.3), Vector2(0.95, -0.3),
		Vector2(-0.95, 0.15), Vector2(0.95, 0.15), Vector2(-0.95, 0.55), Vector2(0.95, 0.55),
	]
	for s: Vector2 in spots:
		cab_crowd.add_figure(cab.global_transform * Vector3(s.x, 0.1, s.y), false)
	lift.set_power(true)
	player.set_light(true)
	_blackout = false


func _on_picked_up(item: StringName) -> void:
	if item != &"revolver":
		return
	phase = Phase.RETURN
	hud.set_objective("BACK TO THE MIRROR — FLOOR 0")
	hud.show_prompt("Q — SWITCH WEAPON · ONE TEARS ROUND GIVES ONE OF THEM REST · 24, NO MORE", 7.0)


func _fill_the_office() -> void:
	var added := 0
	var tries := 0
	while added < office_crowd and tries < office_crowd * 40:
		tries += 1
		var p := Vector3(_rng.randf_range(-18, 8), 0, _rng.randf_range(-3, -30))
		if crowd.add_ring(p, 0.0, 0.01, 1, 1.5, player.global_position, 7.0, false) == 1:
			added += 1
	crowd.activate_all()


func _on_returned() -> void:
	phase = Phase.DONE
	hud.set_objective("")
	for c: Crowd in [crowd, cab_crowd, atrium]:
		c.set_physics_process(false)
	var eq := player.equipment
	var t := int(_elapsed)
	var rested := crowd.rested + cab_crowd.rested + atrium.rested
	var lines := PackedStringArray([
		"SCP-093 — TEST LOG, YELLOW",
		"",
		"Subject returned through a mirror on the far side (no tether).",
		"Time on the far side: %02d:%02d" % [t / 60, t % 60],
		"Rounds fired: %d of %d" % [_rounds_at_start - eq.rounds, _rounds_at_start],
		"Diary, R. Hale, recovered: %s" % ("YES" if _read.has("diary") else "NO"),
		"Tears revolver recovered: %s" % ("YES" if eq.has_revolver else "NO"),
		"Tears rounds remaining: %d of 24" % eq.tears_rounds if eq.has_revolver else "Tears rounds remaining: —",
		"Unclean given rest: %d" % rested,
		"Persons in the lift who were not there before: %s" % ("14" if _fourteen else "none reported"),
		"Terminal addressed the subject as: %s" % subject_name,
		"",
		"Test %s." % ("complete" if eq.has_revolver else "aborted: objective not reached"),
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
