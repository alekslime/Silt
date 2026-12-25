class_name Descent
extends Level
## One trip down the hole, from the floodlit fence and back (if you're lucky).
## Every descent shares the topside and the winch:
##
##   1. Topside: the fence, the floodlights, the camp. Dez on the radio.
##   2. Clip in at the winch (E). The gate in the fence opens.
##   3. Walk the catwalk out over the hole and step off the end. The harness
##      catches; S lowers you, W climbs. Dez calls out every ten metres.
##   4. Whatever is down there (each descent's own script).
##   5. Hold R and keep still: Dez hauls you up, counting the rope in. Move
##      and the haul stops. At the top he pulls you onto the catwalk.
##
## Subclasses override the hooks: _intro(), _on_clipped_in(), _on_bottom(),
## _on_hauled_up(); and set `bottom_y`.

const TITLE := "res://scenes/menu/title.tscn"

@export var rim_y := 0.0 ## Ground level at the hole; depth is measured from here.
@export var bottom_y := -60.0 ## Floor of the shaft.
@export var world_name := "HALLOWAY"

@onready var radio: Radio = %Radio
@onready var winch_sound: AudioStreamPlayer3D = %WinchSound
@onready var creak: AudioStreamPlayer3D = %Creak
@onready var clip_sound: AudioStreamPlayer3D = %ClipSound
@onready var gate: Node3D = %Gate
@onready var gate_block: CollisionShape3D = %GateBlock

var clipped := false
var reached_bottom := false
var finished := false
var _depth_called := 0 ## Deepest ten-metre mark called out so far.
var _haul_called := 0 ## Last rope-length mark counted on the way up.
var _creak_in := 2.0
var _near_called := false
var _was_held := false
var _battery_called := false
var _since_flare_line := 99.0
var _since_tug_line := 99.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	super()
	_rng.randomize()
	hud.world_name = world_name
	tether.enabled = false
	player.equipment.has_pistol = false # A rescuer, not a soldier.
	player.harnessed = false # Until clipped in.
	tether.line_cut.connect(_on_line_cut)
	tether.disabled_message = "YOU'RE NOT CLIPPED IN — THE WINCH IS BY THE HOLE"
	tether.reel_started.connect(_on_haul_started)
	tether.reel_stopped.connect(_on_haul_stopped)
	tether.can_be_held = true
	tether.tugged.connect(_on_tugged)
	tether.held_by.connect(_on_line_held)
	tether.let_go.connect(_on_line_let_go)
	tether.limit_reached.connect(func() -> void: radio.say_event(&"limit"))
	var eq := player.equipment
	eq.flare_thrown.connect(_on_flare_thrown)
	eq.broke_free.connect(func() -> void: radio.say_event(&"broke_free", true, 1.5))
	hud.set_objective("CLIP IN AT THE WINCH")
	_intro()


## Topside, before clipping in. Override for each descent.
func _intro() -> void:
	radio.say("You hear me okay?")
	radio.say("Harness is on. Clip in at the winch when you're ready. I'll take the weight.")


## The winch's clip (a Relay on the skid).
func prompt_for(action: StringName) -> String:
	if action == &"clip" and not clipped:
		return "CLIP IN"
	return ""


func use(action: StringName, _p: Player) -> void:
	if action == &"clip" and not clipped:
		clip_in()


func clip_in() -> void:
	clipped = true
	clip_sound.play()
	tether.enabled = true
	player.harnessed = true
	tether.reset()
	gate_block.disabled = true
	var tw := create_tween()
	tw.tween_property(gate, "rotation:y", gate.rotation.y + deg_to_rad(105), 1.6).set_trans(Tween.TRANS_SINE)
	hud.set_objective("WALK OUT ON THE CATWALK AND STEP OFF")
	_on_clipped_in()


func _on_clipped_in() -> void:
	radio.say("Okay. I've got you.", 0.0, true)
	radio.say("Walk out to the end and step off. S to go down, W to come up. I'll feed you line.")


## Cut with the knife. Each descent decides what Dez says.
func _on_line_cut() -> void:
	radio.say_event(&"cut", true)


## Something pulled the line (a hand on it, or a scripted tug).
func _on_tugged(_strength: float) -> void:
	if _since_tug_line > 8.0:
		_since_tug_line = 0.0
		radio.say_event(&"tug", tether.reel_state != Tether.ReelState.REELING)


func _on_line_held(_holder: Node3D) -> void:
	if tether.reel_state == Tether.ReelState.REELING:
		radio.say_event(&"haul_heavy", true)


func _on_line_let_go(_holder: Node3D) -> void:
	if tether.holders.is_empty():
		radio.say_event(&"hold_let_go")


func _on_flare_thrown(_f: Flare) -> void:
	if _since_flare_line > 45.0 and depth() > 3.0:
		_since_flare_line = 0.0
		radio.say_event(&"flare")


## A scripted pull from below, for set pieces.
func tug_from_below(strength := 6.0) -> void:
	tether.tug(strength)


func depth() -> float:
	return rim_y - player.global_position.y


func _physics_process(delta: float) -> void:
	super(delta)
	if finished:
		return
	var lowering := player.is_rappelling() and player.velocity.y < -0.1
	var climbing := player.is_rappelling() and player.velocity.y > 0.1
	var hauling := tether.reel_state == Tether.ReelState.REELING
	var winch_on := lowering or climbing or hauling
	radio.winch_behind = winch_on
	radio.check_ins = clipped and not tether.cut and depth() > 3.0 and not hauling
	_since_flare_line += delta
	_since_tug_line += delta
	var held := player.equipment.is_held()
	if held and not _was_held:
		radio.say_event(&"held", true, 2.0)
	_was_held = held
	if not _battery_called and player.battery < 0.15 and depth() > 3.0:
		_battery_called = true
		radio.say_event(&"battery_low")
	if winch_on and not winch_sound.playing:
		winch_sound.play()
	elif not winch_on and winch_sound.playing:
		winch_sound.stop()
	if player.is_rappelling() or hauling:
		_creak_in -= delta
		if _creak_in <= 0.0:
			_creak_in = _rng.randf_range(1.5, 4.5)
			creak.global_position = player.global_position + Vector3(0, 1.8, 0)
			creak.pitch_scale = _rng.randf_range(0.8, 1.15)
			creak.play()
	# Dez calls out the depth every ten metres on the way down.
	var d := depth()
	if lowering and d >= _depth_called + 10.0:
		_depth_called = int(d / 10.0) * 10
		if not radio.is_talking():
			radio.say("%s metres." % _words(_depth_called).capitalize(), 1.8)
	# The bottom.
	if not reached_bottom and player.is_on_floor() and player.global_position.y < bottom_y + 0.5:
		reached_bottom = true
		_on_bottom()
	# On the way up he counts the rope in every twenty metres.
	if hauling:
		var mark := int(tether.length / 20.0) * 20
		if mark < _haul_called and mark > 0:
			_haul_called = mark
			radio.say(_words(mark).capitalize() + "." + (" Keep still." if mark == 40 else ""), 1.6)
		if not _near_called and tether.length < 9.0:
			_near_called = true
			radio.say_event(&"haul_near", false, 1.5)
		if not tether.holders.is_empty() and not radio.is_talking() and _rng.randf() < delta * 0.08:
			radio.say_event(&"haul_heavy")


func _on_bottom() -> void:
	radio.say("You're down. %s metres." % _words(int(round(depth()))).capitalize())


func _on_haul_started() -> void:
	_haul_called = int(tether.length / 20.0) * 20 + 20
	_near_called = tether.length < 9.0
	radio.say_event(&"haul_heavy" if not tether.holders.is_empty() else &"haul_start", true, 2.2)


func _on_haul_stopped(reason: StringName) -> void:
	if reason == &"moved" and not finished:
		radio.say_event(&"haul_moved", true)


func _on_returned() -> void:
	if finished:
		return
	radio.say("Got you. You're up.", 0.0, true)
	_on_hauled_up()


## Back on the catwalk. Override for each descent.
func _on_hauled_up() -> void:
	pass


func _on_lost() -> void:
	if finished:
		return
	finished = true
	radio.clear()
	hud.flash_banner("LOST", Color.BLACK, Color(0.75, 0.1, 0.08))
	await get_tree().create_timer(2.6).timeout
	get_tree().reload_current_scene()


## Fades to black and returns to the title.
func end_to_title(seconds := 3.0) -> void:
	finished = true
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color(0, 0, 0, 0)
	hud.add_child(rect)
	var tw := create_tween()
	tw.tween_property(rect, "color:a", 1.0, seconds)
	await tw.finished
	get_tree().change_scene_to_file(TITLE)


## 40 -> "forty", 62 -> "sixty-two".
static func _words(n: int) -> String:
	const ONES := ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
			"eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen"]
	const TENS := ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]
	if n < 0:
		return "minus " + _words(-n)
	if n < 20:
		return ONES[n]
	if n < 100:
		return TENS[n / 10] + ("" if n % 10 == 0 else "-" + ONES[n % 10])
	if n < 1000:
		return ONES[n / 100] + " hundred" + ("" if n % 100 == 0 else " and " + _words(n % 100))
	return str(n)
