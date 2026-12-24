extends Level
## The Red world, the finale. A machine room, a corridor of pipes, and then
## the chamber: a cylinder of stone eighty metres across whose walls are set
## with thousands of copies of the disc, round a turning pillar that rises
## out of sight. Fused into the pillar's face is the 1972 agent, the figure
## who stood at the edge of every world. He is the seal. He is awake.
##
## Around the pillar, in eleven rings, stand the Unclean. They aren't
## gathering. They are waiting, facing the pillar.
##
## The terminal at the pillar's foot takes one of three commands:
##   SEAL     take his place: lay the disc in the socket in his chest
##   RETURN   leave the gate as it is and signal for the reel
##   RELEASE  (12 Tears or more) give them rest: one round lays a whole ring
##            down, eleven rings, and the agent last
## Control can't reel the subject out of the chamber until they've chosen
## RETURN; from the corridor, before the chamber, the reel still works.

enum Phase { CORRIDOR, CHAMBER, SEAL, RETURN, RELEASE, DONE }

const CENTER := Vector3(0, 0, -92)
const RING_COUNT := 11
const FINAL_LINE := "\"let me sleep now, please… let… me… slee\""
const FINAL_LINE_REST := "\"let me sleep now, please… let… me… sleep.\""

@export var start_tears := 24
@export var release_tears := 12 ## Eleven rings and the agent.
@export var ring_radius := 10.0
@export var ring_step := 2.6
@export var ring_spacing := 1.7
@export var aisle_width := 2.8

@onready var gate: Gate = %Gate
@onready var agent_body: StaticBody3D = %AgentBody
@onready var screen: Label3D = %Screen
@onready var beep: AudioStreamPlayer3D = %Beep

var phase := Phase.CORRIDOR
var rings: Array[Crowd] = []
var _released: Array[bool] = []
var _baseline: Array[int] = []
var _elapsed := 0.0
var _read_report := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	super()
	_rng.seed = 1972
	hud.world_name = "RED"
	hud.set_objective("FOLLOW THE MACHINE ROOM IN")
	var eq := player.equipment
	eq.has_revolver = true
	eq.tears_rounds = start_tears
	eq.weapon = &"revolver"
	eq.document_opened.connect(_on_document)
	eq.tears_refused.connect(_on_tears_refused)
	agent_body.world = self
	for i in RING_COUNT:
		var ring: Crowd = get_node("%%Ring%d" % (i + 1))
		rings.append(ring)
		_released.append(false)
		_baseline.append(0)
	_fill_rings()
	_update_screen()


func _fill_rings() -> void:
	for i in RING_COUNT:
		var r := ring_radius + ring_step * i
		var n := int(TAU * r / ring_spacing)
		var off := _rng.randf() * TAU
		for k in n:
			var a := off + TAU * k / n
			var p := CENTER + Vector3(sin(a), 0, cos(a)) * (r + _rng.randf_range(-0.25, 0.25))
			# The aisle: a way in from the doorway (+Z of the pillar) to the terminal.
			if p.z > CENTER.z and absf(p.x) < aisle_width / 2.0:
				continue
			rings[i].add_figure(p, false)


func _process(delta: float) -> void:
	super(delta)
	if phase != Phase.DONE:
		_elapsed += delta


func _physics_process(delta: float) -> void:
	super(delta)
	if phase == Phase.CORRIDOR and player.global_position.z < -53.0:
		phase = Phase.CHAMBER
		hud.set_objective("THE TERMINAL AT THE FOOT OF THE PILLAR")
	var inside := player.global_position.z < -53.0
	tether.reel_lock = "THE GATE IS WAITING FOR AN ANSWER — USE THE TERMINAL" \
			if inside and phase in [Phase.CHAMBER, Phase.SEAL, Phase.RELEASE] else ""
	if phase == Phase.RELEASE:
		for i in RING_COUNT:
			if not _released[i] and rings[i].rested > _baseline[i]:
				_released[i] = true
				rings[i].rest_ripple(player.global_position, 14.0)
				var left := _rings_left()
				hud.set_objective("GIVE THEM REST · %d RINGS LEFT" % left if left > 0 \
						else "GIVE THE AGENT REST")
	if phase == Phase.DONE and hud._debrief.visible and Input.is_action_just_pressed("interact"):
		get_tree().change_scene_to_file(MENU)


func _rings_left() -> int:
	return _released.count(false)


func _on_document(doc: Dictionary) -> void:
	if String(doc.get("title", "")).contains("AGENT"):
		_read_report = true


func _update_screen() -> void:
	var last := "[ SEAL · RETURN · RELEASE ]"
	match phase:
		Phase.SEAL:
			last = "> SEAL"
		Phase.RETURN:
			last = "> RETURN"
		Phase.RELEASE:
			last = "> RELEASE"
		Phase.DONE:
			last = ""
	screen.text = "GATE 0\nSEAL: AWAKE\n" + last


func _terminal_page() -> Dictionary:
	var t := player.equipment.tears_rounds
	var text := "\n".join(PackedStringArray([
		"FAITHFUL OS 4.1  ·  GATE 0  ·  RECORDS OF PURIFICATION",
		"",
		"CLEAN ........ 0",
		"UNCLEAN ...... 1 104 331 212",
		"LOST ......... 7 211",
		"",
		"SEAL ......... ATTENDED SINCE 1972. AWAKE.",
		"RINGS ........ %d, WAITING" % RING_COUNT,
		"",
		"Choose with the keys below the screen.",
		"",
		"SEAL — Take the place of the one who holds the gate shut. He may sleep. You will not.",
		"",
		"RETURN — Leave the gate as it is. Control may reel you home.",
		"",
		"RELEASE — Give them the Tears they were promised. One for each ring; the seal last. %d needed. You carry %d." % [release_tears, t],
		"",
		"Every soul is a work in progress.",
	]))
	return {"title": "FAITHFUL OS — GATE 0", "text": text}


# --- The terminal keys and the socket (Relays answer to the world) --------------------------

func prompt_for(action: StringName) -> String:
	var choosing := phase in [Phase.CORRIDOR, Phase.CHAMBER]
	match action:
		&"screen":
			return "READ THE TERMINAL"
		&"seal":
			return "SEAL — TAKE HIS PLACE" if choosing else ""
		&"return":
			return "RETURN — LEAVE THE GATE AS IT IS" if choosing else ""
		&"release":
			if not choosing:
				return ""
			var t := player.equipment.tears_rounds
			return "RELEASE — GIVE THEM REST (%d TEARS)" % t if t >= release_tears \
					else "RELEASE — NEEDS %d TEARS, YOU HAVE %d" % [release_tears, t]
		&"socket":
			return "LAY THE DISC IN THE SOCKET" if phase == Phase.SEAL and gate.speed == 0.0 else ""
	return ""


func use(action: StringName, _p: Player) -> void:
	var choosing := phase in [Phase.CORRIDOR, Phase.CHAMBER]
	match action:
		&"screen":
			var page := _terminal_page()
			player.equipment.reading = page
			player.equipment.document_opened.emit(page)
		&"seal":
			if choosing:
				_choose(Phase.SEAL)
				gate.stop()
				hud.set_objective("LAY THE DISC IN HIS CHEST")
		&"return":
			if choosing:
				_choose(Phase.RETURN)
				for r in rings:
					r.face_point = Vector3.INF # They turn to watch you go.
				hud.set_objective("SIGNAL FOR THE REEL")
		&"release":
			if choosing and player.equipment.tears_rounds >= release_tears:
				_choose(Phase.RELEASE)
				for i in RING_COUNT:
					_baseline[i] = rings[i].rested
				hud.set_objective("GIVE THEM REST · %d RINGS, THE AGENT LAST" % RING_COUNT)
				hud.show_prompt("ONE ROUND FOR EACH RING · THE AGENT LAST", 5.0)
			elif choosing:
				beep.pitch_scale = 0.6
				beep.play()
				hud.show_prompt("NOT ENOUGH TEARS", 2.0)
		&"socket":
			if phase == Phase.SEAL and gate.speed == 0.0:
				_seal()


func _choose(p: Phase) -> void:
	phase = p
	beep.pitch_scale = 1.0
	beep.play()
	_update_screen()


# --- The agent ---------------------------------------------------------------------------------

func agent_accepts() -> bool:
	return phase == Phase.RELEASE and _rings_left() == 0


func _on_tears_refused(target: Node) -> void:
	if target == agent_body:
		hud.show_prompt("NOT HIM — NOT YET" if phase == Phase.RELEASE else "THE ROUND WON'T LEAVE THE CYLINDER", 2.5)


func agent_given_rest() -> void:
	gate.stop()
	gate.put_to_sleep()
	hud.set_objective("")
	await get_tree().create_timer(4.0).timeout
	_end(&"rest")


func _seal() -> void:
	phase = Phase.DONE
	gate.boom.play()
	gate.put_to_sleep()
	for r in rings:
		r.face_point = player.global_position # Every one of them turns to the new seal.
	hud.set_objective("")
	await get_tree().create_timer(5.0).timeout
	_end(&"seal")


# --- Endings (#4 gives each its own scene) --------------------------------------------------------

func _on_returned() -> void:
	if phase == Phase.DONE:
		return
	_end(&"return" if phase != Phase.CORRIDOR else &"aborted")


func _end(kind: StringName) -> void:
	phase = Phase.DONE
	_update_screen()
	for r in rings:
		r.set_physics_process(false)
	var eq := player.equipment
	var t := int(_elapsed)
	var rested := 0
	for r in rings:
		rested += r.rested
	var lines := PackedStringArray(["SCP-093 — TEST LOG, RED", ""])
	match kind:
		&"seal":
			lines.append_array(["ENDING — SEAL", "",
				"The disc is in the socket. The agent sleeps.",
				"The gate is attended. The subject did not return.", "", FINAL_LINE])
		&"return":
			lines.append_array(["ENDING — RETURN", "",
				"Subject recovered. Subject stable.",
				"The gate is as it was. The agent is still awake.", "", FINAL_LINE])
		&"rest":
			lines.append_array(["ENDING — REST", "",
				"Unclean given rest: %d. The agent last." % rested,
				"The gate is empty. It does not need a seal.",
				"The disc turned blue in the subject's hand, then clear.", "", FINAL_LINE_REST])
		_:
			lines.append_array(["Subject reeled back before reaching the chamber.", "Test aborted."])
	lines.append_array(["",
		"Time on the far side: %02d:%02d" % [t / 60, t % 60],
		"Tears rounds remaining: %d of 24" % eq.tears_rounds,
		"Agent report recovered: %s" % ("YES" if _read_report else "NO"),
		"", "E — BACK TO TEST SELECTION"])
	await _fade(Color.BLACK if kind != &"rest" else Color.WHITE, 2.5)
	hud.show_debrief("\n".join(lines))


func _fade(color: Color, seconds: float) -> void:
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color(color, 0.0)
	hud.add_child(rect)
	hud.move_child(rect, 0) # Under the debrief panel.
	var tw := create_tween()
	tw.tween_property(rect, "color:a", 1.0, seconds)
	await tw.finished


func _on_lost() -> void:
	if phase == Phase.DONE:
		return
	phase = Phase.DONE
	hud.flash_banner("SUBJECT LOST", Color.BLACK, Color(0.75, 0.1, 0.08))
	await get_tree().create_timer(2.6).timeout
	get_tree().reload_current_scene()
