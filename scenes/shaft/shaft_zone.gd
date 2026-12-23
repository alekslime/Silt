class_name ShaftZone
extends Area3D
## The volume of a vertical shaft. A subject inside it who isn't standing on
## something hangs on their cable and can lower or climb (see Player).
## Climbing to within a metre of `top_y` steps them out onto `Exit`.

@export var top_y := 0.0 ## Height of the rim.

@onready var exit_point: Marker3D = $Exit


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2 # The player.
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node) -> void:
	if body is Player:
		(body as Player).shaft = self


func _on_body_exited(body: Node) -> void:
	if body is Player and (body as Player).shaft == self:
		(body as Player).shaft = null
