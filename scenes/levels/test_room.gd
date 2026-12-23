extends Node
## Gray-box test room for the core systems: PS1 view, player, wrist light
## and tether. Reaching the mirror while reeling resets the run.

@onready var player: Player = %Player
@onready var tether: Tether = %Tether
@onready var hud: Hud = $HUD

var _start: Transform3D


func _ready() -> void:
	_start = player.global_transform
	hud.player = player
	hud.tether = tether
	tether.returned.connect(_on_returned)
	tether.reel_stopped.connect(_on_reel_stopped)
	tether.limit_reached.connect(func(): hud.show_prompt("END OF CABLE", 2.0))
	tether.tugged.connect(func(_s): hud.show_prompt("SOMETHING PULLED THE CABLE", 2.5))
	player.battery_depleted.connect(func(): hud.show_prompt("LIGHT BATTERY DEAD", 3.0))
	hud.show_prompt("WASD move · SHIFT sprint · F light · hold R to reel in", 6.0)


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("debug_tug"):
		tether.tug(5.0)


func _on_reel_stopped(reason: StringName) -> void:
	if reason == &"moved":
		hud.show_prompt("REEL STOPPED — YOU MOVED", 2.0)


func _on_returned() -> void:
	hud.flash_banner("SUBJECT RECOVERED")
	player.global_transform = _start
	player.velocity = Vector3.ZERO
	player.battery = 1.0
	player.set_light(true)
	tether.reset()
