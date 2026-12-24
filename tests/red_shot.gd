extends Node
## Poses the subject in the Red world for a screenshot:
##   godot --path . --fixed-fps 60 res://tests/red_shot.tscn -- --shot=chamber --screenshot=C:/tmp/a.png --frames=200
## Shots: machine, corridor, doorway, chamber, up, rings, terminal, agent, release

const WORLD := preload("res://scenes/red/red_world.tscn")

const SHOTS := {
	"machine": [Vector3(2.5, 0, -1.0), 0.6, 0.0],
	"corridor": [Vector3(0, 0, -9), 0.0, 0.0],
	"doorway": [Vector3(0, 0, -50), 0.0, 0.12],
	"chamber": [Vector3(0, 0, -54), 0.0, 0.3],
	"up": [Vector3(0, 0, -60), 0.0, 1.05],
	"rings": [Vector3(-1.0, 0, -66), 0.9, -0.05],
	"terminal": [Vector3(0, 0, -83.4), 0.0, -0.25],
	"agent": [Vector3(-2.5, 0, -83.0), -0.4, 0.05],
	"release": [Vector3(0, 0, -70), 0.0, -0.05],
}

var player: Player
var world: Node


func _ready() -> void:
	world = WORLD.instantiate()
	add_child(world)
	player = world.get_node("%Player")
	_pose.call_deferred()


func _pose() -> void:
	var shot := "chamber"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=")
	var s: Array = SHOTS[shot]
	await world.ready_to_play
	var gate: Gate = world.get_node("%Gate")
	if shot == "agent":
		gate.spin.rotation.y = 0.0
		gate.speed = 0.0
	if shot == "release":
		world.use(&"release", player)
		await get_tree().physics_frame
		world.rings[4].give_rest(0)
	for i in 400:
		player.global_position = s[0]
		player.rotation.y = s[1]
		player.head.rotation.x = s[2]
		player.velocity = Vector3.ZERO
		await get_tree().physics_frame
