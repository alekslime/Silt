class_name Level
extends Node
## Shared wiring for a playable level: PS1 view, HUD, player, cable, crowd
## and navmesh. A level scene provides these nodes:
##   View (SubViewportContainer with the post-process material)
##   %Player, %Tether, %Director, %Navigation, HUD
## Subclasses override _on_returned / _on_lost and add their own story.

@export var view_distance := 150.0 ## Camera far plane, metres.
@export var bake_navigation := true ## Off for levels without Watchers.
@export var intro_prompt := "WASD move · SHIFT sprint · F light · hold R and keep still to be hauled up"

signal ready_to_play ## Navmesh baked and the crowd placed.

const MENU := "res://scenes/menu/test_select.tscn"

@onready var player: Player = %Player
@onready var tether: Tether = %Tether
@onready var director: UncleanDirector = %Director
@onready var navigation: NavigationRegion3D = %Navigation
@onready var post: ShaderMaterial = $View.material
@onready var hud: Hud = $HUD

var _start: Transform3D


func _ready() -> void:
	_start = player.global_transform
	player.camera.far = view_distance
	hud.player = player
	hud.tether = tether
	tether.returned.connect(_on_returned)
	tether.reel_stopped.connect(_on_reel_stopped)
	tether.limit_reached.connect(func(): hud.show_prompt("END OF THE ROPE", 2.0))
	tether.reel_refused.connect(func(reason): hud.show_prompt(reason, 2.5))
	tether.tugged.connect(func(_s): hud.show_prompt("SOMETHING PULLED THE ROPE", 2.5))
	player.battery_depleted.connect(func(): hud.show_prompt("LIGHT BATTERY DEAD", 3.0))
	director.subject_lost.connect(_on_lost)
	var eq := player.equipment
	eq.broke_free.connect(func(): hud.show_prompt("CUT FREE", 2.0))
	eq.dry_fired.connect(func(): hud.show_prompt("EMPTY", 1.5))
	eq.picked_up.connect(func(item): hud.show_prompt("TOOK " + String(item).to_upper().replace("_", " "), 2.0))
	eq.hands_full.connect(func(): hud.show_prompt("HANDS FULL", 1.5))
	eq.exit_blocked.connect(func(): hud.show_prompt("SOMETHING IS STANDING RIGHT OUTSIDE", 2.5))
	eq.document_opened.connect(func(doc): hud.show_document(doc))
	eq.document_closed.connect(hud.hide_document)
	eq.page_turned.connect(hud.next_page)
	eq.door_locked.connect(func(): hud.show_prompt("LOCKED", 1.5))
	eq.no_flares.connect(func(): hud.show_prompt("NO FLARES LEFT", 1.5))
	eq.cut_refused.connect(func(reason): hud.show_prompt(reason, 2.0))
	eq.rope_cut.connect(func(): hud.show_prompt("THE ROPE IS CUT", 3.0))
	hud.show_prompt(intro_prompt, 6.0)
	_bake_and_start.call_deferred()


func _bake_and_start() -> void:
	# CSG builds its mesh on the next frame; bake after that.
	await get_tree().process_frame
	await get_tree().process_frame
	if not bake_navigation:
		await get_tree().physics_frame
		director.start()
		ready_to_play.emit()
		return
	var map := navigation.get_navigation_map()
	navigation.bake_navigation_mesh(true)
	await navigation.bake_finished
	# The map picks up the new navmesh on a later physics sync; wait until
	# there is navmesh under the subject's feet.
	for i in 120:
		await get_tree().physics_frame
		var here := player.global_position
		if NavigationServer3D.map_get_closest_point(map, here).distance_to(here) < 1.0:
			break
	director.start()
	ready_to_play.emit()


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("debug_tug"):
		tether.tug(5.0)


func _process(_delta: float) -> void:
	post.set_shader_parameter("signal_loss", director.signal_level())
	hud.set_gather(director.gather)


func _on_reel_stopped(reason: StringName) -> void:
	if reason == &"moved":
		hud.show_prompt("HAUL STOPPED — YOU MOVED", 2.0)


func _on_returned() -> void:
	hud.flash_banner("HAULED UP")
	_reset_run()


func _on_lost() -> void:
	hud.flash_banner("LOST", Color.BLACK, Color(0.75, 0.1, 0.08))
	_reset_run()


func _reset_run() -> void:
	director.clear()
	player.global_transform = _start
	player.velocity = Vector3.ZERO
	player.battery = 1.0
	player.set_light(true)
	player.equipment.rounds = 24 # A new run is a new subject. The knife stays found.
	tether.reset()
	await get_tree().physics_frame
	director.start()
