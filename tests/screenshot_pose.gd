extends Node
## Poses the player behind Pillar1 looking back at the mirror, so a
## screenshot shows the PS1 view, the wrist light and the wrapped cable:
##   godot --path . --fixed-fps 60 res://tests/screenshot_pose.tscn -- --screenshot=C:/tmp/a.png --frames=420

const ROOM := preload("res://scenes/levels/test_room.tscn")

var player: Player


func _ready() -> void:
	process_physics_priority = -10
	var room := ROOM.instantiate()
	add_child(room)
	player = room.get_node("%Player")
	_pose.call_deferred()


func _pose() -> void:
	for target: Vector2 in [Vector2(3, 12), Vector2(3, 4), Vector2(-1.5, 3.0)]:
		for i in 600:
			var p := Vector2(player.global_position.x, player.global_position.z)
			var to := target - p
			if to.length() < 0.05:
				break
			var step := to.limit_length(6.0 / 60.0)
			player.global_position += Vector3(step.x, 0, step.y)
			player.velocity = Vector3.ZERO
			await get_tree().physics_frame
	# Face back toward the mirror (+Z), slightly down.
	player.rotation.y = PI + 0.25
	player.get_node("Head").rotation.x = -0.12
