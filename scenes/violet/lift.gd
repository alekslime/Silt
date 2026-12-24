class_name Lift
extends Node3D
## A lift in a shaft. The node sits at the bottom of the shaft, at the first
## stop's floor level; the doorway faces +Z. `stops` are floor heights above
## it; the landing doors for each are built in _ready (in the shaft wall at
## z = landing_z).
##
## The panel (a Relay on the cab wall, action "use") sends the cab from the
## lowest stop to the highest and from anywhere else back down. A level can
## add a button per floor instead: a Relay whose action is the stop's label.
## The doors won't close while something stands in the cab. A level can make the cab
## stop on the way (`interrupt`), cut its power, and open or close the doors.
##
## The cab and doors are on layer 7 (platforms): the subject stands on them,
## the cable from the mirror passes through them. Whoever stands in the cab
## is carried with it.

signal arrived(stop: int)
signal departed(from: int, to: int)
signal snagged ## The subject's cable caught: the cab went back to the floor it left.

@export var stops: PackedFloat32Array = [0.0, 10.0]
@export var labels: PackedStringArray = ["L", "2"]
@export var floors: PackedInt32Array = [1, 2] ## For the indicator between stops.
@export var start_stop := 0
@export var speed := 6.0
@export var door_seconds := 0.9
@export var landing_z := 1.35
@export var landing_scene: PackedScene = preload("res://assets/models/lift_doors.glb")

@onready var cab: StaticBody3D = $Cab
@onready var door_l: Node3D = $Cab/Model/DoorL
@onready var door_r: Node3D = $Cab/Model/DoorR
@onready var door_shape: CollisionShape3D = $Cab/DoorShape
@onready var light: OmniLight3D = $Cab/Light
@onready var indicator: Label3D = $Cab/Indicator
@onready var motor: AudioStreamPlayer3D = $Cab/Motor
@onready var ding: AudioStreamPlayer3D = $Cab/Ding
@onready var power_sound: AudioStreamPlayer3D = $Cab/PowerDown

var current := 0
var target := -1
var interrupt := -1 ## Stop here on the way past, whatever was pressed.
var moving := false
var busy := false ## Doors moving or cab moving.
var powered := true
var doors_open := false
var _y := 0.0
var _speed := 0.0
var _landings: Array[Node3D] = []
var _landing_shapes: Array[CollisionShape3D] = []
var _player: Player
var _tether: Tether


func _ready() -> void:
	for i in stops.size():
		var l := landing_scene.instantiate() as Node3D
		l.position = Vector3(0, stops[i], landing_z)
		add_child(l)
		_landings.append(l)
		var body := StaticBody3D.new()
		body.collision_layer = 64
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(1.4, 2.3, 0.1)
		shape.shape = b
		shape.position = Vector3(0, stops[i] + 1.15, landing_z)
		body.add_child(shape)
		add_child(body)
		_landing_shapes.append(shape)
	current = start_stop
	_y = stops[current]
	cab.position.y = _y - 0.1
	_set_doors_now(true)


func prompt_for(action: StringName) -> String:
	if not powered:
		return "THE PANEL IS DEAD"
	if busy:
		return ""
	var i := _button_target(action)
	if i == current:
		return "FLOOR " + labels[i]
	if occupied():
		return "SOMETHING IS STANDING IN THE LIFT"
	return "PRESS " + labels[i]


func use(action: StringName, _p: Player) -> void:
	if powered and not busy and not occupied():
		go_to(_button_target(action))


func _button_target(action: StringName) -> int:
	var i := labels.find(String(action))
	return i if i >= 0 else _panel_target()


## Is an Unclean standing (not knocked down) in the cab?
func occupied() -> bool:
	for c in get_tree().get_nodes_in_group(&"crowd"):
		for i in c.count:
			if not c.is_down(i) and contains(c.position_of(i)):
				return true
	return false


func _panel_target() -> int:
	return stops.size() - 1 if current == 0 else 0


func go_to(i: int) -> void:
	if i == current or busy:
		return
	busy = true
	target = i
	await set_doors(false)
	moving = true
	_speed = 0.0
	motor.play()
	departed.emit(current, i)


func set_power(on: bool) -> void:
	if powered == on:
		return
	powered = on
	light.visible = on
	indicator.visible = on
	if not on:
		power_sound.play()


## Is `p` standing inside the cab?
func contains(p: Vector3) -> bool:
	var l := cab.to_local(p)
	return absf(l.x) < 1.1 and absf(l.z) < 1.0 and l.y > -0.3 and l.y < 2.6


func set_doors(open: bool) -> void:
	if doors_open == open:
		return
	doors_open = open
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	var x := 0.85 if open else 0.3
	t.tween_property(door_l, "position:x", -x, door_seconds)
	t.tween_property(door_r, "position:x", x, door_seconds)
	var land := _landings[current]
	t.tween_property(land.get_node("DoorL"), "position:x", -x, door_seconds)
	t.tween_property(land.get_node("DoorR"), "position:x", x, door_seconds)
	if not open:
		door_shape.disabled = false
		_landing_shapes[current].disabled = false
	await t.finished
	if open:
		door_shape.disabled = true
		_landing_shapes[current].disabled = true


func _set_doors_now(open: bool) -> void:
	doors_open = open
	var x := 0.85 if open else 0.3
	door_l.position.x = -x
	door_r.position.x = x
	for i in _landings.size():
		var o := open and i == current
		_landings[i].get_node("DoorL").position.x = -0.85 if o else -0.3
		_landings[i].get_node("DoorR").position.x = 0.85 if o else 0.3
		_landing_shapes[i].disabled = o
	door_shape.disabled = open


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
	if moving:
		var goal_i := target
		if interrupt >= 0 and interrupt != current:
			var lo := minf(_y, stops[target])
			var hi := maxf(_y, stops[target])
			if stops[interrupt] > lo - 0.01 and stops[interrupt] < hi + 0.01:
				goal_i = interrupt
		var goal := stops[goal_i]
		var dist := absf(goal - _y)
		var cap := minf(speed, sqrt(2.0 * 2.0 * dist) + 0.3) # Ease in and out.
		_speed = move_toward(_speed, cap, 3.0 * delta)
		var step := minf(_speed * delta, dist) * signf(goal - _y)
		var carried := _player != null and contains(_player.global_position)
		if carried:
			if _tether == null:
				_tether = get_tree().get_first_node_in_group(&"tether") as Tether
			if _tether:
				_tether.tighten() # The cable is drawn down the shaft after the cab.
				var feet := _player.global_position
				if target != current and _tether.length_at(feet + Vector3(0, step, 0)) > _tether.max_length - 0.2 \
						and _tether.length_at(feet + Vector3(0, step, 0)) > _tether.length_at(feet):
					# Caught on something out there: back to where it came from.
					target = current
					interrupt = interrupt if interrupt != current else -1
					snagged.emit()
					return
		_y += step
		cab.position.y = _y - 0.1
		if carried:
			_player.global_position.y += step
		if absf(goal - _y) < 0.001:
			_arrive(goal_i)
	indicator.text = _floor_text()


func _arrive(i: int) -> void:
	moving = false
	_speed = 0.0
	current = i
	target = -1
	if interrupt == i:
		interrupt = -1
	motor.stop()
	ding.play()
	arrived.emit(i)
	if powered:
		await set_doors(true)
	busy = false


func _floor_text() -> String:
	var f := float(floors[0])
	for i in range(stops.size() - 1):
		if _y >= stops[i] - 0.01 and _y <= stops[i + 1] + 0.01:
			f = lerpf(floors[i], floors[i + 1], inverse_lerp(stops[i], stops[i + 1], _y))
			break
	if _y > stops[stops.size() - 1]:
		f = floors[floors.size() - 1]
	var n := roundi(f)
	var s := "L" if n <= 1 and labels.has("L") else str(n)
	if moving:
		s = ("▲ " if target >= 0 and stops[target] > _y else "▼ ") + s
	return s
