class_name Throwable
extends RigidBody3D
## A thrown bottle or can. When it hits something hard enough it makes a
## noise, and Watchers within `noise_radius` go to the noise instead of the
## subject (UncleanDirector.make_lure). A bottle smashes on the first hit.
## A can clatters, and once it comes to rest it can be picked up again.

@export var item: StringName = &"bottle"
@export var breaks := true
@export var noise_radius := 18.0
@export var lure_seconds := 8.0
@export var min_impact_speed := 2.0
@export var impact_sound: AudioStream
@export var pickup_scene: PackedScene ## Becomes this once it settles (cans).

var _last_speed := 0.0
var _armed := 0.06 ## Ignore contacts right after leaving the hand.
var _since_noise := 10.0
var _still := 0.0


func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 4
	continuous_cd = true
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_armed = maxf(_armed - delta, 0.0)
	_since_noise += delta
	_last_speed = linear_velocity.length()
	if not breaks and pickup_scene:
		_still = _still + delta if (_last_speed < 0.15 or sleeping) else 0.0
		if _still > 0.6:
			_become_pickup()


func _on_body_entered(_body: Node) -> void:
	if _armed > 0.0 or _last_speed < min_impact_speed or _since_noise < 0.25:
		return
	_since_noise = 0.0
	_make_noise()
	if breaks:
		queue_free()


func _make_noise() -> void:
	if impact_sound:
		var snd := AudioStreamPlayer3D.new()
		snd.stream = impact_sound
		snd.unit_size = 8.0
		get_parent().add_child(snd)
		snd.global_position = global_position
		snd.finished.connect(snd.queue_free)
		snd.play()
	var director := get_tree().get_first_node_in_group(&"unclean_director") as UncleanDirector
	if director:
		director.make_lure(global_position, noise_radius, lure_seconds)


func _become_pickup() -> void:
	var p := pickup_scene.instantiate() as Node3D
	p.position = get_parent().to_local(global_position) - Vector3(0, 0.04, 0)
	get_parent().add_child(p)
	queue_free()
