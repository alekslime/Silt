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
	radio.say("Your line's gone slack. What happened? ...Talk to me.", 0.0, true)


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


func _on_bottom() -> void:
	radio.say("You're down. %s metres." % _words(int(round(depth()))).capitalize())


func _on_haul_started() -> void:
	_haul_called = int(tether.length / 20.0) * 20 + 20
	radio.say("Hauling. Keep still.", 2.0, true)


func _on_haul_stopped(reason: StringName) -> void:
	if reason == &"moved" and not finished:
		radio.say("You moved. I've stopped. Hold still and I can pull you up.", 0.0, true)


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
