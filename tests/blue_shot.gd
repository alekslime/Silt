extends Node
## Poses the subject in the Blue world for a screenshot. Pick the shot with
## --shot=plain|hole|shaft|tunnel|room3|figure, e.g.:
##   godot --path . --fixed-fps 60 res://tests/blue_shot.tscn -- --shot=tunnel --screenshot=C:/tmp/a.png --frames=300

const WORLD := preload("res://scenes/blue/blue_world.tscn")

const SHOTS := {
	"plain": [Vector3(0, 0, -2.5), 0.0, 0.02],
	"back": [Vector3(0, 0, -6), PI, -0.05],
	"hole": [Vector3(0.8, 0, -44.5), 0.0, -0.45],
	"shaft": [Vector3(0, -60, -50), 0.0, 1.2],
	"tunnel": [Vector3(0, -100, -56), 0.0, 0.0],
	"room3": [Vector3(-2.3, -100, -77.2), 2.1, -0.3],
	"figure": [Vector3(0, -100, -102), 0.0, 0.05],
}

var player: Player
var world: Node


func _ready() -> void:
	world = WORLD.instantiate()
	world.get_node("%Director").enabled = false
	add_child(world)
	player = world.get_node("%Player")
	_pose.call_deferred()


func _pose() -> void:
	var shot := "plain"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=")
	var s: Array = SHOTS[shot]
	await world.ready_to_play
	if shot in ["tunnel", "room3", "figure"]:
		world._arrive_in_tunnel()
	if shot == "room3":
		world.get_node("View/SubViewport/World/Door3").open()
	if shot == "shaft":
		player.start_rappel()
	for i in 400:
		player.global_position = s[0]
		player.rotation.y = s[1]
		player.head.rotation.x = s[2]
		player.velocity = Vector3.ZERO
		await get_tree().physics_frame
