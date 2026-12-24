class_name Radio
extends Node
## The radio on the subject's chest: Dez at the winch. Lines are queued and
## shown one after another as subtitles, keyed with a squelch at each end and
## an open channel hissing under them. Each line stays up for a time worked
## out from its length unless given one.
##
##   radio.say("Okay. I've got you.")
##   radio.say("Hold still.", 1.5, true)   # interrupts whatever is playing

signal line_started(text: String)
signal line_finished(text: String)
signal queue_empty

@export var speaker := "DEZ"
@export var hud_path: NodePath

@onready var squelch: AudioStreamPlayer = $Squelch
@onready var hiss: AudioStreamPlayer = $Static

var hud: Hud
var _queue: Array[Dictionary] = []
var _current := {}
var _left := 0.0
var _gap := 0.0


func _ready() -> void:
	if not hud_path.is_empty():
		hud = get_node(hud_path) as Hud
	hiss.volume_db = -60.0
	hiss.play()


## Queues a line. `seconds` 0 means "long enough to read".
func say(text: String, seconds := 0.0, interrupt := false) -> void:
	var line := {"text": text, "seconds": seconds if seconds > 0.0 else clampf(1.2 + text.length() * 0.055, 2.0, 7.0)}
	if interrupt:
		_queue.clear()
		if not _current.is_empty():
			_end_line()
		_gap = 0.0
	_queue.append(line)


func is_talking() -> bool:
	return not _current.is_empty() or not _queue.is_empty()


func clear() -> void:
	_queue.clear()
	if not _current.is_empty():
		_end_line()


func _process(delta: float) -> void:
	if not _current.is_empty():
		_left -= delta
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
	if hud:
		hud.show_subtitle("%s:  %s" % [speaker, _current.text])
	line_started.emit(_current.text)


func _end_line() -> void:
	var text: String = _current.get("text", "")
	_current = {}
	squelch.pitch_scale = 0.8
	squelch.play()
	hiss.volume_db = -60.0
	if hud:
		hud.show_subtitle("")
	line_finished.emit(text)
	if _queue.is_empty():
		queue_empty.emit()
