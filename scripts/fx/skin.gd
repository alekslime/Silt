extends Node3D
## Puts one material on every mesh under this node (a figure in a tube).

@export var skin: Material


func _ready() -> void:
	_apply(self)


func _apply(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).material_override = skin
		_apply(c)
