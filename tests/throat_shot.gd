extends Node
## Poses the subject in the Throat for a screenshot:
##   godot --path . --fixed-fps 60 res://tests/throat_shot.tscn -- --shot=start --screenshot=C:/tmp/a.png --frames=200
## Shots: start, camp, gate, catwalk, edge, down, up, bottom, mouth

const WORLD := preload("res://scenes/throat/throat.tscn")

const SHOTS := {
	"start": [Vector3(6, 0, 24), deg_to_rad(14), -0.05],
	"camp": [Vector3(-1.5, 0, 21), deg_to_rad(20), -0.1],
	"gate": [Vector3(1.2, 0, 15.5), deg_to_rad(-10), -0.05],
	"catwalk": [Vector3(0, 0.5, 9.5), 0.0, -0.2],
	"edge": [Vector3(0, 0.5, 1.9), 0.0, -1.1],
	"down": [Vector3(0, -20, 0.5), 0.0, -1.35],
	"up": [Vector3(0, -12, 0.5), 0.0, 1.35],
	"bottom": [Vector3(0, -60, 0.5), 0.0, -0.1],
	"mouth": [Vector3(0.5, -60, -2.5), 0.2, -0.1],
}

var player: Player
var world: Node


func _ready() -> void:
	world = WORLD.instantiate()
	add_child(world)
	player = world.get_node("%Player")
	_pose.call_deferred()


func _pose() -> void:
	var shot := "start"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=")
	var s: Array = SHOTS[shot]
	await world.ready_to_play
	if shot in ["catwalk", "edge", "down", "up", "bottom", "mouth"]:
		world.clip_in()
	for i in 400:
		player.global_position = s[0]
		player.rotation.y = s[1]
		player.head.rotation.x = s[2]
		player.velocity = Vector3.ZERO
		if shot in ["down", "up"]:
			player.rappelling = true
		await get_tree().physics_frame
