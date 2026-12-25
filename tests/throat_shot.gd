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
	"flare": [Vector3(0.5, -60, 1.5), 0.1, -0.15],
	"kit": [Vector3(-3.4, 0, 18.3), 0.1, -0.75],
	"knife": [Vector3(0.5, -60, 1.5), 0.1, -0.15],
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
	if shot in ["catwalk", "edge", "down", "up", "bottom", "mouth", "flare", "knife"]:
		world.clip_in()
	if shot == "flare":
		var f := preload("res://scenes/flare/flare.tscn").instantiate() as Flare
		world.get_node("View/SubViewport/World").add_child(f)
		f.global_position = Vector3(0.2, -59.7, -3.0)
		f.rotation = Vector3(0, 0.8, 0)
		player.light_on = false
	if shot == "knife":
		player.equipment.has_knife = true
		Input.action_press("cut")
		await get_tree().create_timer(1.2).timeout
		Input.action_release("cut")
		Input.action_press("cut")
	for i in 400:
		player.global_position = s[0]
		player.rotation.y = s[1]
		player.head.rotation.x = s[2]
		player.velocity = Vector3.ZERO
		if shot in ["down", "up"]:
			player.rappelling = true
		await get_tree().physics_frame
