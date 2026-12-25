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
var _objective: Label
var _doc_panel: ColorRect
var _doc_title: Label
var _doc_body: Label
var _doc_foot: Label
var _doc_pages := PackedStringArray()
var _doc_page := 0
const PAGE_CHARS := 620
var _debrief: ColorRect
var _debrief_text: Label
var _font: Font
var _subtitle: Label
var _elapsed := 0.0
var _prompt_timer := 0.0


func _ready() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Consolas", "Courier New", "monospace"])

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_font = font
	_rec = _label(root, font, 22, Color(0.9, 0.15, 0.12))
	_rec.position = Vector2(28, 20)

	_objective = _label(root, font, 17, Color(0.82, 0.86, 0.92))
	_objective.position = Vector2(28, 54)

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
	_place(_prompt, Vector2(0.5, 1), Vector2(-450, -250), Vector2(900, 40))

	_subtitle = _label(root, font, 21, Color(0.95, 0.9, 0.72))
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(_subtitle, Vector2(0.5, 1), Vector2(-300, -160), Vector2(600, 110))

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

	_build_document(root, font)
	_build_debrief(root, font)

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


func _build_document(root: Control, font: Font) -> void:
	_doc_panel = ColorRect.new()
	_doc_panel.color = Color(0.74, 0.7, 0.6, 0.97)
	_doc_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_doc_panel)
	_place(_doc_panel, Vector2(0.5, 0.5), Vector2(-320, -270), Vector2(640, 540))
	_doc_title = _paper_label(_doc_panel, font, 22, Vector2(36, 28), Vector2(568, 60))
	_doc_body = _paper_label(_doc_panel, font, 16, Vector2(36, 92), Vector2(568, 390))
	var foot := _paper_label(_doc_panel, font, 15, Vector2(36, 494), Vector2(568, 30))
	foot.text = "E — PUT AWAY"
	_doc_foot = foot
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_doc_panel.visible = false


func _paper_label(parent: Control, font: Font, size: int, pos: Vector2, box: Vector2) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.1, 0.09, 0.08))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = pos
	l.size = box
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _build_debrief(root: Control, font: Font) -> void:
	_debrief = ColorRect.new()
	_debrief.set_anchors_preset(Control.PRESET_FULL_RECT)
	_debrief.color = Color(0.02, 0.02, 0.03, 0.96)
	_debrief.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_debrief)
	_debrief_text = _label(_debrief, font, 20, Color(0.86, 0.86, 0.82))
	_place(_debrief_text, Vector2(0.5, 0.5), Vector2(-360, -220), Vector2(720, 440))
	_debrief_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_debrief.visible = false


func set_objective(text: String) -> void:
	_objective.text = ("▸ " + text) if text != "" else ""


func show_document(doc: Dictionary) -> void:
	_doc_title.text = doc.get("title", "")
	_doc_pages = _paginate(doc.get("text", ""))
	_doc_page = 0
	_show_page()
	_doc_panel.visible = true


## Next page of the open document (wraps to the first).
func next_page() -> void:
	if not _doc_panel.visible or _doc_pages.size() < 2:
		return
	_doc_page = (_doc_page + 1) % _doc_pages.size()
	_show_page()


func _show_page() -> void:
	_doc_body.text = _doc_pages[_doc_page] if _doc_pages.size() > 0 else ""
	if _doc_pages.size() > 1:
		_doc_foot.text = "PAGE %d / %d · CLICK — TURN · E — PUT AWAY" % [_doc_page + 1, _doc_pages.size()]
	else:
		_doc_foot.text = "E — PUT AWAY"


## Splits text into pages at paragraph breaks, about PAGE_CHARS each.
func _paginate(text: String) -> PackedStringArray:
	var pages := PackedStringArray()
	var cur := ""
	for para in text.split("\n\n"):
		if cur != "" and cur.length() + para.length() > PAGE_CHARS:
			pages.append(cur)
			cur = para
		else:
			cur = para if cur == "" else cur + "\n\n" + para
	if cur != "":
		pages.append(cur)
	return pages


func hide_document() -> void:
	_doc_panel.visible = false


func show_debrief(text: String) -> void:
	_debrief_text.text = text
	_debrief.visible = true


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


## Radio speech at the bottom of the screen ("DEZ: ..."); "" clears it.
func show_subtitle(text: String) -> void:
	_subtitle.text = text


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
	_rec.text = ("● REC" if blink else "  REC") + "   HELMET CAM · " + world_name

	var t := int(_elapsed)
	_clock.text = "T+%02d:%02d:%02d" % [t / 3600, (t / 60) % 60, t % 60]

	if player and tether:
		var cable := "ROPE   %6.1f m  %s" % [tether.remaining(), _bar(tether.remaining() / tether.max_length)] \
				if tether.enabled else "ROPE   NONE"
		if tether.cut:
			cable = "ROPE   CUT"
		var light := "LIGHT  %5d %%  %s" % [roundi(player.battery * 100.0), _bar(player.battery)]
		var stam := "BREATH        %s" % _bar(player.stamina / player.stamina_max)
		var lines := [cable, light, stam]
		if tether.enabled and not tether.cut:
			lines.append("SNAGS  %d" % tether.corner_count())
		var eq := player.equipment
		var sel := func(w: StringName) -> String: return "▸" if eq.has_revolver and eq.weapon == w else " "
		if eq.has_pistol:
			lines.append("9MM   %s%d / 24" % [sel.call(&"pistol"), eq.rounds])
		lines.append("FLARES %s" % (str(eq.flares) if eq.flares > 0 else "—"))
		lines.append("KNIFE  %s" % ("YES" if eq.has_knife else "—"))
		var carried := ", ".join(eq.throwables.map(func(i): return String(i).to_upper()))
		lines.append("THROW  %s" % (carried if carried != "" else "—"))
		if eq.has_revolver:
			lines.append("TEARS %s%d / 24" % [sel.call(&"revolver"), eq.tears_rounds])
		elif eq.tears_rounds > 0:
			lines.append("TEARS  %d" % eq.tears_rounds)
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
		if player.is_rappelling():
			return "S LOWER · SHIFT+S FASTER · W CLIMB"
		if eq.is_held():
			if eq.has_knife:
				return "MASH E — CUT FREE  " + _bar(eq.struggle)
			return "THEY HAVE HOLD OF YOU — NOTHING TO CUT FREE WITH"
	if player and player.equipment.cutting > 0.0:
		return "CUTTING THE ROPE — THERE'S NO GOING BACK  " + _bar(player.equipment.cutting)
	var reel := _reel_text()
	if reel != "":
		return reel
	if player and player.equipment.looking_at:
		var what := player.equipment.looking_at_prompt()
		if what != "":
			return "E — " + what
	if player and player.can_climb():
		return "E — TAKE THE ROPE AND CLIMB"
	return ""


func _reel_text() -> String:
	if not tether:
		return ""
	match tether.reel_state:
		Tether.ReelState.CHARGING:
			return "HOLD STILL  " + _bar(tether.reel_charge)
		Tether.ReelState.BLOCKED:
			return "STOP MOVING — THE WINCH CAN'T HAUL YOU WHILE YOU MOVE"
		Tether.ReelState.REELING:
			return "HAULING YOU UP…"
	return ""


static func _bar(f: float, width := 10) -> String:
	var n := clampi(roundi(f * width), 0, width)
	return "[" + "■".repeat(n) + "·".repeat(width - n) + "]"
