extends Node3D
## A scarecrow in the corn. Whenever nobody is looking at it, it has turned
## a little more toward the subject.

@export var turn_degrees_per_second := 40.0

var player: Player


func _physics_process(delta: float) -> void:
	if player == null:
		player = get_tree().get_first_node_in_group(&"player") as Player
		return
	var head := global_position + Vector3(0, 2.0, 0)
	var cam := player.camera
	if cam.is_position_in_frustum(head):
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, head, 1)
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return # Watched.
	var to := player.global_position - global_position
	var want := atan2(to.x, to.z) # Its face is toward +Z.
	rotation.y = rotate_toward(rotation.y, want, deg_to_rad(turn_degrees_per_second) * delta)
