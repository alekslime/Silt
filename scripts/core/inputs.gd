extends Node
## Registers the input map in code and collects mouse-look deltas.
##
## Mouse look is gathered here, in the root viewport, so it works no matter
## which SubViewport the player camera lives in (the PS1 view renders the
## world inside one). Gameplay code calls consume_look() once per frame.

const ACTIONS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"sprint": [KEY_SHIFT],
	"flashlight": [KEY_F],
	"reel": [KEY_R],
	"interact": [KEY_E],
	"pause": [KEY_ESCAPE],
	"debug_tug": [KEY_T],
	"switch_weapon": [KEY_Q],
	"cut": [KEY_C],
	"radio": [KEY_V],
}

const MOUSE_ACTIONS := {
	"fire": MOUSE_BUTTON_LEFT,
	"throw": MOUSE_BUTTON_RIGHT,
}

var _look := Vector2.ZERO
## When a click last recaptured the mouse. Gameplay ignores that click.
var last_recapture_ms := -100000


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for action: String in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: Key in ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	for action: String in MOUSE_ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_ACTIONS[action]
		InputMap.action_add_event(action, mb)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_look += (event as InputEventMouseMotion).relative
	elif event is InputEventMouseButton and event.is_pressed():
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			last_recapture_ms = Time.get_ticks_msec()
	elif event.is_action_pressed("pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## True if the click this frame only recaptured the mouse.
func is_recapture_click() -> bool:
	return Time.get_ticks_msec() - last_recapture_ms < 150


## Returns the mouse movement since the last call, in pixels.
func consume_look() -> Vector2:
	var l := _look
	_look = Vector2.ZERO
	return l
