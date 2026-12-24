class_name Gate
extends Node3D
## The gate: a stone column turning slowly in the middle of the red room,
## with the 1972 agent fused into its face. Its collision is a plain
## cylinder that doesn't turn; the stone, the agent and the socket in his
## chest ride round on `Spin`.

signal stopped

@export var turn_seconds := 75.0 ## One full turn.
@export var skin: Material

@onready var spin: Node3D = $Spin
@onready var agent: Node3D = $Spin/Agent
@onready var grind: AudioStreamPlayer3D = $Grind
@onready var boom: AudioStreamPlayer3D = $Boom
@onready var sigh: AudioStreamPlayer3D = $Spin/Agent/Sigh

var speed := 1.0 ## Fraction of full speed.
var _stopping := false
var asleep := false


func _ready() -> void:
	if skin:
		for mi in agent.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = skin


func _physics_process(delta: float) -> void:
	if _stopping and speed > 0.0:
		speed = maxf(speed - delta / 4.0, 0.0)
		if speed == 0.0:
			stopped.emit()
	spin.rotation.y = wrapf(spin.rotation.y + TAU / turn_seconds * speed * delta, -PI, PI)
	grind.volume_db = linear_to_db(maxf(speed, 0.001)) - 4.0


## Slows to a halt over a few seconds, wherever it is.
func stop() -> void:
	_stopping = true


## The agent lets go: his head drops, he settles into the stone and is still.
func put_to_sleep() -> void:
	if asleep:
		return
	asleep = true
	sigh.play()
	var model: Node3D = agent.get_node("Model")
	var tw := create_tween().set_parallel()
	tw.tween_property(model, "rotation:x", deg_to_rad(18.0), 3.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(model, "position:y", -0.12, 3.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(model, "scale", Vector3(1.04, 0.94, 1.0), 3.0)
