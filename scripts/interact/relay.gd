class_name Relay
extends StaticBody3D
## Something to press or pull (E) that belongs to another node: a lift
## panel, a breaker. The target answers prompt_for(action) with the
## crosshair text ("" for nothing to do) and use(action, player) when used.
## Lives on layer 5 (interactable).

@export var target: Node
@export var action := &"use"


func _ready() -> void:
	add_to_group(&"interactable")
	if target == null:
		target = owner # The scene root: the lift, the breaker.


func interact_prompt() -> String:
	return target.prompt_for(action) if target else ""


func interact(p: Player) -> void:
	if target:
		target.use(action, p)
