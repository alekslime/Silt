class_name Door
extends Node3D
## A hinged door. Interact (E) opens it; a locked one only rattles.
## Watchers open unlocked doors on their own when they reach one, so a door
## that was shut behind you may be standing open when you come back.

signal opened

@export var locked := false
@export var open_angle := -100.0 ## Degrees around the hinge.
@export var number := 0

@onready var panel: Node3D = $Model/Panel
@onready var body: AnimatableBody3D = $PanelBody ## Swings with the panel (a sibling: it only syncs its own transform).
@onready var snd_open: AudioStreamPlayer3D = $OpenSound
@onready var snd_locked: AudioStreamPlayer3D = $LockedSound
@onready var proximity: Area3D = $Proximity

var is_open := false


func _ready() -> void:
	proximity.body_entered.connect(_on_body_near)


func display_prompt() -> String:
	if is_open:
		return ""
	return "LOCKED DOOR" if locked else "OPEN DOOR"


## Returns true if it opened.
func interact() -> bool:
	if is_open:
		return false
	if locked:
		snd_locked.play()
		return false
	open()
	return true


func open() -> void:
	if is_open:
		return
	is_open = true
	snd_open.play()
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "rotation:y", deg_to_rad(open_angle), 1.1)
	tw.tween_property(body, "rotation:y", deg_to_rad(open_angle), 1.1)
	opened.emit()


func _on_body_near(body: Node) -> void:
	if body is Watcher and not locked:
		open()
