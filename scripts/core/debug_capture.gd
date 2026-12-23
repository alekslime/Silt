extends Node
## Saves a screenshot and quits when run with user args, e.g.:
##   godot --path . -- --screenshot=C:/tmp/shot.png --frames=90
## Does nothing in normal play.

var _path := ""
var _frames := 90
var _count := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			_path = arg.trim_prefix("--screenshot=")
		elif arg.begins_with("--frames="):
			_frames = int(arg.trim_prefix("--frames="))
	set_process(_path != "")


func _process(_delta: float) -> void:
	_count += 1
	if _count < _frames:
		return
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(_path)
	print("DebugCapture: saved %s (%s)" % [_path, error_string(err)])
	get_tree().quit()
