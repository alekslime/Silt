extends Node
## Poses the subject in the Violet world for a screenshot:
##   godot --path . --fixed-fps 60 res://tests/violet_shot.tscn -- --shot=avenue --screenshot=C:/tmp/a.png --frames=200
## Shots: avenue, tower, lobby, cab, ward, window, floor13, floor13lit, car, chase

const WORLD := preload("res://scenes/violet/violet_world.tscn")

const SHOTS := {
	"avenue": [Vector3(0, 0, -2.5), 0.0, 0.12],
	"tower": [Vector3(-3, 0, -95), 0.05, 0.45],
	"lobby": [Vector3(4, 0, -133), 0.35, 0.02],
	"cab": [Vector3(0, 0.0, -150.3), PI, 0.05],
	"ward": [Vector3(0, 124, -147.2), PI, -0.05],
	"window": [Vector3(-3, 124, -131.4), PI + 0.25, -0.3],
	"floor13": [Vector3(-2, 40, -147), 0.9, -0.05],
	"floor13lit": [Vector3(-2, 40, -147), 0.9, -0.05],
	"car": [Vector3(3, 0, -128.5), PI * 0.85, -0.15],
	"chase": [Vector3(0, 0, 0), 0.0, 0.0],
}

var player: Player
var world: Node


func _ready() -> void:
	world = WORLD.instantiate()
	add_child(world)
	player = world.get_node("%Player")
	_pose.call_deferred()


func _pose() -> void:
	var shot := "avenue"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=")
	var s: Array = SHOTS[shot]
	await world.ready_to_play
	var lift: Lift = world.get_node("%Lift")
	if shot == "ward" or shot == "window":
		lift._y = 124.0
		lift.cab.position.y = 123.9
		lift.current = 2
		lift._set_doors_now(true)
	if shot.begins_with("floor13"):
		lift._y = 40.0
		lift.cab.position.y = 39.9
		lift.current = 1
		lift._set_doors_now(true)
		player.global_position = Vector3(0, 40.05, -150.3)
		world.phase = world.Phase.FLOOR13
		await world._arrive_at_13()
		if shot == "floor13lit":
			world._on_breaker()
	if shot == "chase":
		world.phase = world.Phase.CHASE
		world._fill_the_avenue()
		var car: Car = world.get_node("%Car")
		player.global_position = Vector3(6, 0, -119)
		await get_tree().physics_frame
		car.enter(player)
		car.global_position = Vector3(1, 0, -60)
		car.rotation.y = PI
		car.speed = 12.0
		for i in 60:
			await get_tree().physics_frame
		return
	for i in 400:
		player.global_position = s[0]
		player.rotation.y = s[1]
		player.head.rotation.x = s[2]
		player.velocity = Vector3.ZERO
		await get_tree().physics_frame
