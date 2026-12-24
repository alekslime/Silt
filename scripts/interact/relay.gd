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
		# The nearest node above that answers: the lift, the breaker, the world.
		var n := get_parent()
		while n and not n.has_method(&"prompt_for"):
			n = n.get_parent()
		target = n if n else owner


func interact_prompt() -> String:
	return target.prompt_for(action) if target else ""


func interact(p: Player) -> void:
	if target:
		target.use(action, p)
