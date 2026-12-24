class_name Breaker
extends Node3D
## A wall breaker with a lever. E throws it once; `thrown` tells the level.
## The crosshair target is the Relay child ("Handle").

signal thrown

@onready var lever: Node3D = $Model/Lever
@onready var sound: AudioStreamPlayer3D = $Sound

var is_on := false
var armed := true ## False: nothing happens yet, so no prompt.


func _ready() -> void:
	lever.rotation.x = deg_to_rad(150.0) # Down: off.


func prompt_for(_action: StringName) -> String:
	return "THROW THE BREAKER" if armed and not is_on else ""


func use(_action: StringName, _p: Player) -> void:
	if not armed or is_on:
		return
	is_on = true
	sound.play()
	create_tween().tween_property(lever, "rotation:x", 0.0, 0.25) \
			.set_trans(Tween.TRANS_BACK)
	thrown.emit()
