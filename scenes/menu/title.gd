extends Control
## The title screen. Behind the menu, through the helmet camera: looking
## straight down a shaft, a rope swaying down into the dark, the lamp
## flickering. Every so often, when the lamp comes back, someone is standing
## at the bottom of the light. Next flicker, they're gone.

const TEST_WORLDS := "res://scenes/menu/test_select.tscn"
const DESCENTS := [
	{"name": "THE THROAT", "depth": "0–100 m", "scene": "res://scenes/throat/throat.tscn"},
	{"name": "THE GALLERIES", "depth": "100–200 m", "scene": ""},
	{"name": "THE TOWN BELOW", "depth": "200–280 m", "scene": ""},
	{"name": "THE BOTTOM", "depth": "no rope", "scene": ""},
]

var _font: Font
var _main: VBoxContainer
var _descents: VBoxContainer
var _lamp: SpotLight3D
var _rope: Node3D
var _figure: Node3D
var _hum: AudioStreamPlayer
var _t := 0.0
var _next_flicker := 4.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rng.randomize()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Consolas", "Courier New", "monospace"])
	_font = font
	_build_shaft()
	_build_menu()


# --- The shaft -----------------------------------------------------------------------------------

func _build_shaft() -> void:
	var view := SubViewportContainer.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.stretch = true
	view.stretch_shrink = 3
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var post := ShaderMaterial.new()
	post.shader = preload("res://shaders/ps1_post.gdshader")
	post.set_shader_parameter("color_levels", 24.0)
	post.set_shader_parameter("dither_strength", 1.0)
	post.set_shader_parameter("vignette", 0.75)
	post.set_shader_parameter("grain", 0.09)
	post.set_shader_parameter("chroma_split", 0.003)
	post.set_shader_parameter("tint", Vector3(1.0, 0.95, 0.85))
	post.set_shader_parameter("signal_loss", 0.0)
	view.material = post
	add_child(view)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(426, 240)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.add_child(vp)
	var world := Node3D.new()
	vp.add_child(world)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.3, 0.28)
	env.ambient_light_energy = 0.05
	env.fog_enabled = true
	env.fog_light_color = Color.BLACK
	env.fog_density = 0.035
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)

	# A square mine shaft lined with timber frames every couple of metres.
	var wall_mat := preload("res://materials/concrete_wall.tres")
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.32, 0.22, 0.13)
	wood.roughness = 1.0
	const W := 2.2
	for side in 4:
		var wall := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(W * 2 + 0.4, 40, 0.2)
		bm.material = wall_mat
		wall.mesh = bm
		wall.position = Vector3(0, -18, 0) + Vector3(sin(side * PI / 2), 0, cos(side * PI / 2)) * (W + 0.1)
		wall.rotation.y = side * PI / 2
		world.add_child(wall)
	var y := -1.2
	while y > -11:
		for side in 4:
			var beam := MeshInstance3D.new()
			var bb := BoxMesh.new()
			bb.size = Vector3(W * 2, 0.22, 0.25)
			bb.material = wood
			beam.mesh = bb
			beam.position = Vector3(0, y + _rng.randf_range(-0.05, 0.05), 0) \
					+ Vector3(sin(side * PI / 2), 0, cos(side * PI / 2)) * (W - 0.12)
			beam.rotation = Vector3(0, side * PI / 2, _rng.randf_range(-0.03, 0.03))
			world.add_child(beam)
		y -= _rng.randf_range(1.6, 2.2)
	var floor := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(W * 2, 0.3, W * 2)
	fm.material = preload("res://materials/concrete_floor.tres")
	floor.mesh = fm
	floor.position = Vector3(0, -11.15, 0)
	world.add_child(floor)

	var cam := Camera3D.new()
	cam.position = Vector3(0.5, 0, 0.3)
	cam.rotation = Vector3(deg_to_rad(-84), deg_to_rad(8), 0)
	cam.fov = 62
	cam.far = 60
	world.add_child(cam)

	_lamp = SpotLight3D.new()
	_lamp.position = Vector3(0.45, 0.1, 0.25)
	_lamp.rotation = Vector3(deg_to_rad(-88), 0, 0)
	_lamp.spot_angle = 24
	_lamp.spot_range = 40
	_lamp.spot_attenuation = 0.6
	_lamp.light_energy = 6.0
	_lamp.light_color = Color(1, 0.94, 0.8)
	world.add_child(_lamp)

	# The rope: hangs from just above the camera down into the dark, swaying.
	_rope = Node3D.new()
	_rope.position = Vector3(0, 0.5, 0)
	world.add_child(_rope)
	var rope_mesh := CylinderMesh.new()
	rope_mesh.top_radius = 0.025
	rope_mesh.bottom_radius = 0.025
	rope_mesh.height = 11.0
	rope_mesh.radial_segments = 4
	var rope_mat := StandardMaterial3D.new()
	rope_mat.albedo_color = Color(0.75, 0.35, 0.12)
	rope_mat.roughness = 0.9
	rope_mesh.material = rope_mat
	var rope := MeshInstance3D.new()
	rope.mesh = rope_mesh
	rope.position = Vector3(0, -5.5, 0)
	_rope.add_child(rope)

	# Someone at the bottom.
	_figure = preload("res://assets/models/watcher.glb").instantiate()
	_figure.position = Vector3(0.9, -11, -0.7)
	# Head back, looking straight up the shaft at you.
	_figure.rotation = Vector3(deg_to_rad(-38), deg_to_rad(215), 0)
	for mi in _figure.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = preload("res://materials/unclean_skin.tres")
	_figure.visible = false
	world.add_child(_figure)

	_hum = AudioStreamPlayer.new()
	_hum.stream = preload("res://assets/audio/wind_loop.wav")
	_hum.volume_db = -16.0
	_hum.autoplay = true
	add_child(_hum)


func _process(delta: float) -> void:
	_t += delta
	_rope.rotation = Vector3(sin(_t * 0.7) * 0.012, 0, sin(_t * 0.43 + 1.0) * 0.015)
	_next_flicker -= delta
	if _next_flicker <= 0.0:
		_next_flicker = _rng.randf_range(5.0, 11.0)
		_flicker()


## The lamp stutters out and back. Sometimes someone is there when it comes back.
func _flicker() -> void:
	var tw := create_tween()
	for i in _rng.randi_range(2, 4):
		tw.tween_property(_lamp, "light_energy", 0.0, 0.04)
		tw.tween_interval(_rng.randf_range(0.05, 0.25))
		tw.tween_property(_lamp, "light_energy", 6.0, 0.03)
		tw.tween_interval(_rng.randf_range(0.03, 0.12))
	tw.tween_property(_lamp, "light_energy", 0.0, 0.04)
	tw.tween_interval(0.5)
	tw.tween_callback(func(): _figure.visible = not _figure.visible and _rng.randf() < 0.6)
	tw.tween_property(_lamp, "light_energy", 6.0, 0.05)


# --- The menu ----------------------------------------------------------------------------------

func _build_menu() -> void:
	var title := _label(self, "TETHER", 96, Color(0.92, 0.9, 0.85))
	title.position = Vector2(80, 70)
	var tag := _label(self, "\"Hold still and I can pull you up.\"", 22, Color(0.6, 0.58, 0.55))
	tag.position = Vector2(86, 190)

	_main = _column(Vector2(86, 330))
	_button(_main, "DESCEND", _show_descents)
	_button(_main, "TEST WORLDS  (OLD BUILD)", func(): get_tree().change_scene_to_file(TEST_WORLDS))
	_button(_main, "QUIT", func(): get_tree().quit())

	_descents = _column(Vector2(86, 300))
	for i in DESCENTS.size():
		var d: Dictionary = DESCENTS[i]
		var b := _button(_descents, "%d   %-16s %s" % [i + 1, d.name, d.depth], _start.bind(d.scene))
		if d.scene == "":
			b.disabled = true
			b.text += "   — not built yet"
	_button(_descents, "BACK", _show_main)
	_descents.visible = false
	_show_main()


func _column(pos: Vector2) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.position = pos
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	return box


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_color_override("font_color", Color(0.7, 0.68, 0.64))
	b.add_theme_color_override("font_hover_color", Color(1, 0.98, 0.92))
	b.add_theme_color_override("font_focus_color", Color(1, 0.98, 0.92))
	b.add_theme_color_override("font_disabled_color", Color(0.32, 0.31, 0.3))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(action)
	b.focus_entered.connect(func(): b.text = "▸ " + b.text.trim_prefix("  "))
	b.focus_exited.connect(func(): b.text = "  " + b.text.trim_prefix("▸ "))
	b.text = "  " + b.text
	b.mouse_entered.connect(b.grab_focus)
	parent.add_child(b)
	return b


func _label(parent: Control, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 3)
	l.add_theme_constant_override("shadow_offset_y", 3)
	parent.add_child(l)
	return l


func _show_main() -> void:
	_descents.visible = false
	_main.visible = true
	_main.get_child(0).grab_focus.call_deferred()


func _show_descents() -> void:
	_main.visible = false
	_descents.visible = true
	_descents.get_child(_descents.get_child_count() - 1).grab_focus.call_deferred()


func _start(scene: String) -> void:
	if scene != "":
		get_tree().change_scene_to_file(scene)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _descents.visible:
		_show_main()
