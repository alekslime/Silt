extends Node
## The title screen for a screenshot; --figure shows the one at the bottom.
##   godot --path . --fixed-fps 60 res://tests/title_shot.tscn -- --figure --screenshot=C:/tmp/t.png --frames=60

func _ready() -> void:
	var title: Control = preload("res://scenes/menu/title.tscn").instantiate()
	add_child(title)
	if "--figure" in OS.get_cmdline_user_args():
		title.set_process(false)
		title._figure.visible = true
