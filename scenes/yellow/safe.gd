class_name WallSafe
extends Node3D
## A wall safe with a four-digit combination. Until the subject knows it,
## E only tries the handle. Once `code` is known (`known = true`), E dials it
## and the door swings open on whatever is inside.

signal opened

@export var code := "0311"

@onready var door: Node3D = $Model/Door
@onready var sound: AudioStreamPlayer3D = $Sound
@onready var locked_sound: AudioStreamPlayer3D = $Locked

var known := false
var is_open := false


func prompt_for(_action: StringName) -> String:
	if is_open:
		return ""
	return "DIAL %s-%s-%s-%s" % [code[0], code[1], code[2], code[3]] if known else "SAFE — LOCKED"


func use(_action: StringName, _p: Player) -> void:
	if is_open:
		return
	if not known:
		locked_sound.play()
		return
	is_open = true
	sound.play()
	# The collision box covers the whole safe; out of the way of what's inside.
	for b in find_children("*", "StaticBody3D", true, false):
		(b as StaticBody3D).collision_layer = 0
	var tw := create_tween()
	tw.tween_interval(1.0)
	tw.tween_property(door, "rotation:y", deg_to_rad(-105.0), 1.2).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(opened.emit)
