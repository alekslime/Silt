class_name Figure
extends Node3D
## A single still figure, seen at a distance in every test log. In the Blue
## tunnel it stands before the seventh door. It never comes closer. Once you
## have seen it, it is gone the moment you look away, or if you get near.

signal vanished

@export var vanish_distance := 15.0
@export var skin: Material

var player: Player
var seen := false


func _ready() -> void:
	if skin:
		for mi in find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = skin


func _physics_process(_delta: float) -> void:
	if not visible:
		return
	if player == null:
		player = get_tree().get_first_node_in_group(&"player") as Player
		return
	var head := global_position + Vector3(0, 1.75, 0)
	var cam := player.camera
	var observed := cam.is_position_in_frustum(head)
	if observed:
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, head, 1)
		observed = player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	if observed:
		seen = true
	var near := global_position.distance_to(player.global_position) < vanish_distance
	if near or (seen and not observed):
		vanish()


func vanish() -> void:
	visible = false
	set_physics_process(false)
	vanished.emit()
