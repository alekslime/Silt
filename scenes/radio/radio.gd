class_name Radio
extends Node
## The radio on the subject's chest: Dez at the winch. Lines are queued and
## shown one after another as subtitles, keyed with a squelch at each end and
## an open channel hissing under them, with his voice murmuring through it
## (too muffled to make out; the subtitle is what he says).
##
## When the winch is running (`winch_behind`, set by the descent), you can
## hear it behind him on every line. The real Dez always has the winch
## behind him. A line can say otherwise ("bed": "none").
##
##   radio.say("Okay. I've got you.")
##   radio.say("Hold still.", 1.5, true)      # interrupts whatever is playing
##   radio.say_event(&"tug")                  # a take from DezLines
##
## Check-ins: while `check_ins` is on and nobody has said anything for
## `check_in_after` seconds, Dez asks if you're there. Key the radio (V)
## within `answer_window` seconds and he hears you.

signal line_started(text: String)
signal line_finished(text: String)
signal queue_empty
signal keyed ## The subject clicked the radio (V).

@export var speaker := "DEZ"
@export var hud_path: NodePath
@export var check_ins := false
@export var check_in_after := 50.0
@export var answer_window := 9.0

@onready var squelch: AudioStreamPlayer = $Squelch
@onready var hiss: AudioStreamPlayer = $Static
@onready var voice: AudioStreamPlayer = $Voice
@onready var bed: AudioStreamPlayer = $WinchBed
@onready var click: AudioStreamPlayer = $Click

var hud: Hud
var winch_behind := false
var quiet := 0.0 ## Seconds since anyone said anything.
var awaiting_answer := 0.0 ## > 0 while Dez waits for a click.
var _queue: Array[Dictionary] = []
var _current := {}
var _left := 0.0
var _gap := 0.0
var _recent := {}
var _since_keyed_reply := 99.0


func _ready() -> void:
	if not hud_path.is_empty():
		hud = get_node(hud_path) as Hud
	hiss.volume_db = -60.0
	hiss.play()


## Queues a line. `seconds` 0 means "long enough to read". `bed`: "auto"
## (the winch behind him if it's running), "winch" or "none".
func say(text: String, seconds := 0.0, interrupt := false, bed_mode := "auto", who := "") -> void:
	if text == "":
		return
	var line := {
		"text": text,
		"seconds": seconds if seconds > 0.0 else clampf(1.2 + text.length() * 0.055, 2.0, 7.0),
		"bed": bed_mode,
		"who": who if who != "" else speaker,
	}
	if interrupt:
		_queue.clear()
		if not _current.is_empty():
			_end_line()
		_gap = 0.0
	_queue.append(line)


## Says a take of `event` from DezLines that hasn't been used lately.
func say_event(event: StringName, interrupt := false, seconds := 0.0) -> String:
	var text := DezLines.pick(event, _recent)
	say(text, seconds, interrupt)
	return text


func is_talking() -> bool:
	return not _current.is_empty() or not _queue.is_empty()


func clear() -> void:
	_queue.clear()
	if not _current.is_empty():
		_end_line()


## The subject keys the radio: a click down the line.
func key() -> void:
	click.play()
	keyed.emit()
	quiet = 0.0
	if awaiting_answer > 0.0:
		awaiting_answer = 0.0
		say_event(&"check_in_answered", true)
	elif not is_talking() and _since_keyed_reply > 20.0:
		_since_keyed_reply = 0.0
		say_event(&"keyed", false, 1.4)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("radio"):
		key()


func _process(delta: float) -> void:
	_since_keyed_reply += delta
	if is_talking():
		quiet = 0.0
	else:
		quiet += delta
	if awaiting_answer > 0.0 and _current.is_empty():
		awaiting_answer -= delta
		if awaiting_answer <= 0.0:
			say_event(&"check_in_silent")
	if check_ins and quiet > check_in_after and awaiting_answer <= 0.0:
		quiet = 0.0
		say_event(&"check_in")
		awaiting_answer = answer_window

	if not _current.is_empty():
		_left -= delta
		_update_bed()
		if _left <= 0.0:
			_end_line()
			_gap = 0.35
		return
	_gap -= delta
	if _gap > 0.0:
		return
	if _queue.is_empty():
		return
	_current = _queue.pop_front()
	_left = _current.seconds
	squelch.pitch_scale = 1.0
	squelch.play()
	hiss.volume_db = -22.0
	voice.play(randf() * 5.0)
	_update_bed()
	if hud:
		hud.show_subtitle("%s:  %s" % [_current.who, _current.text])
	line_started.emit(_current.text)


## Is the winch audible behind the line being spoken?
func bed_playing() -> bool:
	return bed.playing


func _update_bed() -> void:
	var mode: String = _current.get("bed", "auto")
	var want := mode == "winch" or (mode == "auto" and winch_behind)
	if want and not bed.playing:
		bed.play(randf() * 2.5)
	elif not want and bed.playing:
		bed.stop()


func _end_line() -> void:
	var text: String = _current.get("text", "")
	_current = {}
	squelch.pitch_scale = 0.8
	squelch.play()
	hiss.volume_db = -60.0
	voice.stop()
	bed.stop()
	if hud:
		hud.show_subtitle("")
	line_finished.emit(text)
	if _queue.is_empty():
		queue_empty.emit()
