class_name HidingSpot
extends StaticBody3D
## Somewhere to hide: interact (E) to step in, E again to step out.
## Inside, the subject sees out through the vents but cannot watch the
## Watchers (they move freely), and the Watchers lose track of them: they go
## to where the subject was last seen and search around it. Stepping out is
## refused while something stands right outside.
##
## Layers: world (1) for collision, interactable (5) for the crosshair.

@export var display_name := "LOCKER"
@export var exit_clearance := 0.75 ## No Watcher this close to the exit point.
@export var hide_nodes: Array[NodePath] = [] ## Hidden while occupied (the door).

@onready var inside: Marker3D = $Inside
@onready var exit_point: Marker3D = $Exit
@onready var sound: AudioStreamPlayer3D = $Sound

var occupant: Player


## Can the subject step out right now?
func exit_blocked() -> bool:
	var director := get_tree().get_first_node_in_group(&"unclean_director") as UncleanDirector
	if director == null:
		return false
	for w in director.watchers:
		if not w.is_down() and w.global_position.distance_to(exit_point.global_position) < exit_clearance:
			return true
	return false


func set_occupied(p: Player) -> void:
	occupant = p
	for path in hide_nodes:
		var n := get_node_or_null(path) as Node3D
		if n:
			n.visible = p == null
	sound.play()
