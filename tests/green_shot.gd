extends Node
## Poses the subject in the Green world for a screenshot:
##   godot --path . --fixed-fps 60 res://tests/green_shot.tscn -- --shot=crowd --screenshot=C:/tmp/a.png --frames=300
## Shots: road, farm, house, shelter, barn, scarecrow, crowd, crowdback

const WORLD := preload("res://scenes/green/green_world.tscn")

const SHOTS := {
	"road": [Vector3(0, 0, -2.5), 0.0, 0.0],
	"farm": [Vector3(1, 0, -80), 0.15, 0.05],
	"house": [Vector3(0.5, 0.06, -110), 1.35, -0.1],
	"shelter": [Vector3(-11, -2.6, -117.6), 0.0, -0.35],
	"barn": [Vector3(26, 0, -118), 0.0, 0.2],
	"scarecrow": [Vector3(-5, 0, -55), 0.75, 0.05],
	"crowd": [Vector3(-11, 0, -110.5), 0.3, 0.02],
	"crowdback": [Vector3(-11, 0, -110.5), PI + 0.4, 0.02],
}

var player: Player
var world: Node


func _ready() -> void:
	world = WORLD.instantiate()
	add_child(world)
	player = world.get_node("%Player")
	_pose.call_deferred()


func _pose() -> void:
	var shot := "road"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=")
	var s: Array = SHOTS[shot]
	await world.ready_to_play
	if shot.begins_with("crowd"):
		player.global_position = Vector3(-11, -2.6, -119)
		await get_tree().physics_frame
		world._release_the_crowd()
		# Let them gather round the house while the subject is below.
		for i in 240:
			await get_tree().physics_frame
	for i in 400:
		player.global_position = s[0]
		player.rotation.y = s[1]
		player.head.rotation.x = s[2]
		player.velocity = Vector3.ZERO
		await get_tree().physics_frame
