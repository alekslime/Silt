class_name Hud
extends CanvasLayer
## Head-camera overlay and wrist gauge. Drawn at full resolution on top of
## the low-res world so the text stays readable.

@export var world_name := "BLUE"

var player: Player
var tether: Tether

var _rec: Label
var _clock: Label
var _gauge: Label
var _prompt: Label
var _fade: ColorRect
var _dark: ColorRect ## Closes in while the crowd has hold of you.
var _banner: Label
var _dot: ColorRect ## Aiming dot while the pistol is out.
var _vents: ColorRect ## The view out of a hiding spot.
var _elapsed := 0.0
var _prompt_timer := 0.0


func _ready() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Consolas", "Courier New", "monospace"])

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_rec = _label(root, font, 22, Color(0.9, 0.15, 0.12))
	_rec.position = Vector2(28, 20)

	_clock = _label(root, font, 18, Color(0.92, 0.92, 0.88))
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(_clock, Vector2(1, 0), Vector2(-300, 20), Vector2(272, 40))

	_gauge = _label(root, font, 18, Color(0.85, 0.82, 0.6))
	_place(_gauge, Vector2(0, 1), Vector2(28, -198), Vector2(620, 178))

	_dot = ColorRect.new()
	_dot.color = Color(0.95, 0.92, 0.85, 0.55)
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_dot)
	_place(_dot, Vector2(0.5, 0.5), Vector2(-2, -2), Vector2(4, 4))

	_prompt = _label(root, font, 20, Color(0.95, 0.95, 0.95))
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_prompt, Vector2(0.5, 1), Vector2(-450, -190), Vector2(900, 40))

	_vents = ColorRect.new()
	_vents.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vents.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vent_mat := ShaderMaterial.new()
	vent_mat.shader = preload("res://shaders/vent_slats.gdshader")
	_vents.material = vent_mat
	_vents.visible = false
	root.add_child(_vents)
	root.move_child(_vents, 0) # Under the text.

	_dark = ColorRect.new()
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.color = Color(0, 0, 0, 0)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_dark)

	_fade = ColorRect.new()
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.color = Color(1, 1, 1, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade)

	_banner = _label(root, font, 30, Color(0.1, 0.1, 0.1))
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_banner, Vector2(0.5, 0.5), Vector2(-400, -20), Vector2(800, 40))
	_banner.add_theme_constant_override("outline_size", 0)


func _label(parent: Control, font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## Pins a control to an anchor point of the screen with a fixed-size box.
static func _place(c: Control, anchor: Vector2, offset: Vector2, box: Vector2) -> void:
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x + box.x
	c.offset_bottom = offset.y + box.y


func show_prompt(text: String, seconds := 2.0) -> void:
	_prompt.text = text
	_prompt_timer = seconds


func flash_banner(text: String, bg := Color.WHITE, fg := Color(0.1, 0.1, 0.1)) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", fg)
	_fade.color = Color(bg, 1.0)
	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(_fade, "color:a", 0.0, 1.2)
	tw.parallel().tween_property(_banner, "modulate:a", 0.0, 1.2).from(1.0)


func set_gather(v: float) -> void:
	_dark.color.a = v * 0.85


func _process(delta: float) -> void:
	_elapsed += delta
	var blink := fmod(_elapsed, 1.2) < 0.7
	_rec.text = ("● REC" if blink else "  REC") + "   CH-093 / " + world_name

	var t := int(_elapsed)
	_clock.text = "T+%02d:%02d:%02d" % [t / 3600, (t / 60) % 60, t % 60]

	if player and tether:
		var cable := "CABLE  %6.1f m  %s" % [tether.remaining(), _bar(tether.remaining() / tether.max_length)]
		var light := "LIGHT  %5d %%  %s" % [roundi(player.battery * 100.0), _bar(player.battery)]
		var stam := "BREATH        %s" % _bar(player.stamina / player.stamina_max)
		var bends := "BENDS  %d" % tether.corner_count()
		var lines := [cable, light, stam, bends]
		var eq := player.equipment
		lines.append("9MM    %s" % (("%d / 24" % eq.rounds) if eq.has_pistol else "—"))
		lines.append("KNIFE  %s" % ("YES" if eq.has_knife else "—"))
		var carried := ", ".join(eq.throwables.map(func(i): return String(i).to_upper()))
		lines.append("THROW  %s" % (carried if carried != "" else "—"))
		_gauge.text = "\n".join(lines)
		_dot.visible = eq.has_pistol and not player.is_hidden()
		_vents.visible = player.is_hidden()
		_gauge.add_theme_color_override("font_color",
				Color(0.95, 0.35, 0.25) if tether.at_limit else Color(0.85, 0.82, 0.6))

	_prompt_timer -= delta
	var live := _live_prompt()
	if live != "":
		_prompt.text = live
	elif _prompt_timer <= 0.0:
		_prompt.text = ""


## Prompts that last as long as their situation does, most urgent first.
func _live_prompt() -> String:
	if player:
		var eq := player.equipment
		if player.is_hidden():
			return "E — STEP OUT"
		if eq.is_held():
			if eq.has_knife:
				return "MASH E — CUT FREE  " + _bar(eq.struggle)
			return "THEY HAVE HOLD OF YOU — NOTHING TO CUT FREE WITH"
	var reel := _reel_text()
	if reel != "":
		return reel
	if player and player.equipment.looking_at:
		return "E — " + player.equipment.looking_at_prompt()
	return ""


func _reel_text() -> String:
	if not tether:
		return ""
	match tether.reel_state:
		Tether.ReelState.CHARGING:
			return "HOLD STILL  " + _bar(tether.reel_charge)
		Tether.ReelState.BLOCKED:
			return "STOP MOVING — CONTROL CAN'T REEL A MOVING SUBJECT"
		Tether.ReelState.REELING:
			return "REELING IN…"
	return ""


static func _bar(f: float, width := 10) -> String:
	var n := clampi(roundi(f * width), 0, width)
	return "[" + "■".repeat(n) + "·".repeat(width - n) + "]"
