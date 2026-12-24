extends Control
## Debug: the test worlds from the old SCP-093 build, kept playable until
## the Tether descents replace them. 1–6 or click to choose; Esc for the title.

const TESTS := [
	{"key": KEY_1, "name": "BLUE", "note": "Test log 093-Blue", "scene": "res://scenes/blue/blue_world.tscn"},
	{"key": KEY_2, "name": "GREEN", "note": "Test log 093-Green", "scene": "res://scenes/green/green_world.tscn"},
	{"key": KEY_3, "name": "VIOLET", "note": "Test log 093-Violet", "scene": "res://scenes/violet/violet_world.tscn"},
	{"key": KEY_4, "name": "YELLOW", "note": "Test log 093-Yellow", "scene": "res://scenes/yellow/yellow_world.tscn"},
	{"key": KEY_5, "name": "RED", "note": "Test log 093-Red · the finale", "scene": "res://scenes/red/red_world.tscn"},
	{"key": KEY_6, "name": "AMBER", "note": "Unlisted. Disc recovered from the Basilica site", "scene": "res://scenes/amber/amber_world.tscn"},
]

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.03)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.position = Vector2(-300, -160)
	box.custom_minimum_size = Vector2(600, 320)
	box.add_theme_constant_override("separation", 18)
	add_child(box)
	_line(box, "TEST WORLDS", 30, Color(0.85, 0.2, 0.15))
	_line(box, "From the old SCP-093 build. Debug only.", 20, Color(0.7, 0.7, 0.7))
	for i in TESTS.size():
		var t: Dictionary = TESTS[i]
		var b := Button.new()
		b.text = "%d   %s   —   %s" % [i + 1, t.name, t.note]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.flat = true
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(_go.bind(t.scene))
		box.add_child(b)
	_line(box, "Esc in a test releases the mouse · Esc here returns to the title.", 15, Color(0.45, 0.45, 0.45))


func _line(parent: Control, text: String, size: int, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().change_scene_to_file("res://scenes/menu/title.tscn")
		return
	if event is InputEventKey and event.pressed:
		for t in TESTS:
			if event.keycode == t.key:
				_go(t.scene)


func _go(scene: String) -> void:
	get_tree().change_scene_to_file(scene)
