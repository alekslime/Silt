extends Node
## Poses the subject (and the Unburied) in the Amber world for a screenshot:
##   godot --path . --fixed-fps 60 res://tests/amber_shot.tscn -- --shot=close --screenshot=C:/tmp/a.png --frames=300
## Shots: start, close, under, hand, steeple, storm, back

const WORLD := preload("res://scenes/amber/amber_world.tscn")

# player position, yaw, pitch, giant position (or null), giant yaw (degrees)
const SHOTS := {
	"start": [Vector3(0, 0, -2.5), 0.0, 0.05, Vector3(-140, 0, -360), -80.0],
	"close": [Vector3(0, 0, -40), 0.0, 0.35, Vector3(10, 0, -190), 180.0],
	"under": [Vector3(0, 0, -40), 0.3, 0.75, Vector3(-10, 0, -120), 175.0],
	"hand": [Vector3(0, 0, -40), 0.15, 0.9, Vector3(0, 0, -130), 180.0],
	"steeple": [Vector3(30, 0, -200), 0.1, 0.12, Vector3(200, 0, -420), 200.0],
	"storm": [Vector3(0, 0, -40), 0.0, 0.2, Vector3(10, 0, -190), 180.0],
	"back": [Vector3(20, 0, -150), PI - 0.15, 0.05, Vector3(-200, 0, -60), -100.0],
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
	await get_tree().physics_frame
	var giant: Giant = world.get_node("%Giant")
	giant.teleport(s[3], deg_to_rad(s[4]))
	giant.route = PackedVector3Array()
	if shot == "storm":
		world._storm_left = 30.0
		world.storm = 1.0
	if shot == "hand":
		giant.awareness = 1.0
	else:
		giant.passive = true
	for i in 400:
		player.global_position = s[0]
		player.rotation.y = s[1]
		player.head.rotation.x = s[2]
		player.velocity = Vector3.ZERO
		await get_tree().physics_frame
