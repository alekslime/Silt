extends Node
## Poses the subject in the Yellow world for a screenshot:
##   godot --path . --fixed-fps 60 res://tests/yellow_shot.tscn -- --shot=deck --screenshot=C:/tmp/a.png --frames=200
## Shots: washroom, office, deck, atrium, fourteen, safe, revolver, return

const WORLD := preload("res://scenes/yellow/yellow_world.tscn")

const SHOTS := {
	"washroom": [Vector3(-14, 0, -34), 0.6, 0.0],
	"office": [Vector3(4, 0, -32), PI - 0.3, 0.0],
	"deck": [Vector3(4, -60, -36), PI + 0.15, -0.05],
	"atrium": [Vector3(0, -60, -26.8), PI, -0.55],
	"fourteen": [Vector3(0, 0, 0), PI, -0.05],
	"safe": [Vector3(-17.5, 30, -6.0), PI / 2, -0.25],
	"revolver": [Vector3(4, 0, -32), PI - 0.3, 0.0],
	"return": [Vector3(10, 0, -31), PI + 0.8, 0.0],
}

var player: Player
var world: Node


func _ready() -> void:
	world = WORLD.instantiate()
	add_child(world)
	player = world.get_node("%Player")
	_pose.call_deferred()


func _pose() -> void:
	var shot := "washroom"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=")
	var s: Array = SHOTS[shot]
	await world.ready_to_play
	var lift: Lift = world.get_node("%Lift")
	if shot == "fourteen":
		world._read["diary"] = true
		player.global_position = lift.cab.global_transform * Vector3(0, 0.12, 0)
		await get_tree().physics_frame
		lift.go_to(2)
		while not world._fourteen or world._blackout:
			await get_tree().physics_frame
		for i in 30:
			player.rotation.y = 0.0
			player.head.rotation.x = -0.1
			await get_tree().physics_frame
		return
	if shot == "safe":
		world.get_node("%Safe").known = true
		world.get_node("%Safe").use(&"use", player)
	if shot == "revolver" or shot == "return":
		player.equipment.collect(world.get_node("View/SubViewport/World/Revolver"))
	if shot == "return":
		world.phase = world.Phase.RETURN
		world._fill_the_office()
	for i in 400:
		player.global_position = s[0]
		player.rotation.y = s[1]
		player.head.rotation.x = s[2]
		player.velocity = Vector3.ZERO
		await get_tree().physics_frame
