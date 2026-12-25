class_name Equipment
extends Node3D
## What the subject carries in their hands, besides the wrist light.
##
## Pistol (fire): 24 rounds for the whole game, no refills. A hit knocks a
## Watcher down for a while; it never kills. The shot is loud: every Watcher
## nearby hurries, and more are drawn in.
##
## Field knife (interact, mashed): not issued, it has to be found. While the
## crowd has hold of you, mashing E saws at them; each press costs breath.
## Fill the meter and you cut free: the Watchers holding you are shoved back
## and knocked down, and the hold resets.
##
## Flares (left mouse, when there's no gun in hand): struck and thrown. A
## burning flare holds every Still in its light (scenes/flare/flare.gd).
##
## Line knife (C, held): saws through the rope at the harness. It can't be
## undone: nothing can haul you up after. Not while hanging on it.
##
## Throw (right mouse): bottles and cans, up to `max_throwables` carried.
## Where one lands, nearby Watchers go to the noise instead of to you.
##
## Interact (E) also picks up whatever is under the crosshair, and steps
## into or out of a hiding spot.
##
## Tears revolver (found in the Yellow world; Q switches to it): needle
## rounds of Tears on a magnetic rail, quiet. A hit gives an Unclean rest:
## it sighs and crumbles, the only thing on the other side that lasts.
## Rounds are few and never come back; how many are left decides the ending.

signal fired(target: Node3D)
signal dry_fired
signal picked_up(item: StringName)
signal broke_free
signal threw(item: StringName)
signal hands_full
signal exit_blocked
signal document_opened(doc: Dictionary)
signal document_closed
signal page_turned
signal door_locked
signal gave_rest
signal switched(weapon: StringName)
signal tears_refused(target: Node)
signal flare_thrown(flare: Flare)
signal no_flares
signal rope_cut
signal cut_refused(reason: String)

@export_group("Pistol")
@export var has_pistol := true
@export var rounds := 24
@export var fire_cooldown := 0.4
@export var shot_range := 40.0
@export var knockdown_seconds := 8.0
@export var noise_radius := 30.0

@export_group("Tears revolver")
@export var has_revolver := false
@export var revolver_cooldown := 0.7

@export_group("Knife")
@export var has_knife := false
@export var struggle_per_press := 0.14
@export var struggle_decay := 0.35 ## Per second, while held.
@export var struggle_breath_cost := 0.35 ## Seconds of sprint per press.
@export var shove_distance := 2.2
@export var shove_down_seconds := 2.5

@export_group("Flares")
@export var flares := 0
@export var max_flares := 6
@export var flare_throw_speed := 9.0
@export var flare_scene: PackedScene = preload("res://scenes/flare/flare.tscn")

@export_group("Line knife")
@export var cut_time := 2.2 ## Seconds of holding C to saw through the rope.

@export_group("Throwing")
@export var max_throwables := 3
@export var throw_speed := 11.0
@export var throwable_scenes := {
	&"bottle": preload("res://scenes/pickups/bottle_throwable.tscn"),
	&"can": preload("res://scenes/pickups/can_throwable.tscn"),
}

@export_group("Interact")
@export var interact_range := 2.2
@export_flags_3d_physics var interact_mask := 16

var player: Player
var director: UncleanDirector
var struggle := 0.0 ## 0..1
var looking_at: Node3D ## A Pickup, HidingSpot, Door, Document or anything in the "interactable" group.
var throwables: Array[StringName] = []
var tears_rounds := 0 ## Rounds for the Tears revolver, found in the worlds.
var reading := {} ## The document open on screen, if any ({title, text}).
var documents: Array[Dictionary] = [] ## Everything read so far.
var weapon := &"pistol" ## &"pistol" or &"revolver".
var cutting := 0.0 ## 0..1 while sawing at the rope.
var _cut_refused := false
var _saw := 0.0

@onready var view_pistol: Node3D = $ViewPistol
@onready var view_knife: Node3D = $ViewKnife
@onready var muzzle_flash: OmniLight3D = $ViewPistol/MuzzleFlash
@onready var snd_shot: AudioStreamPlayer = $Gunshot
@onready var snd_dry: AudioStreamPlayer = $DryClick
@onready var snd_slash: AudioStreamPlayer = $Slash
@onready var snd_pickup: AudioStreamPlayer = $Pickup
@onready var view_revolver: Node3D = $ViewRevolver
@onready var snd_rail: AudioStreamPlayer = $RailShot
@onready var snd_cut: AudioStreamPlayer = $RopeCut

var _cooldown := 0.0
var _pistol_rest: Transform3D
var _knife_rest: Transform3D
var _revolver_rest: Transform3D


func _ready() -> void:
	player = owner as Player
	_pistol_rest = view_pistol.transform
	_knife_rest = view_knife.transform
	_revolver_rest = view_revolver.transform
	muzzle_flash.light_energy = 0.0
	_refresh_view()


func _refresh_view() -> void:
	var armed := not player.is_hidden()
	view_pistol.visible = has_pistol and armed and weapon == &"pistol"
	view_revolver.visible = has_revolver and armed and weapon == &"revolver"
	view_knife.visible = has_knife and (is_held() or cutting > 0.0)


## True while the crowd has hold of the subject.
func is_held() -> bool:
	return director != null and director.gather > 0.0 \
			and director.close_count >= director.gather_count


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if director == null:
		director = get_tree().get_first_node_in_group(&"unclean_director") as UncleanDirector
	_update_looking_at()
	var hidden := player.is_hidden()
	if Input.is_action_just_pressed("fire") and not reading.is_empty() and not Inputs.is_recapture_click():
		page_turned.emit() # Reading: the click turns the page instead.
	elif Input.is_action_just_pressed("fire") and not Inputs.is_recapture_click() and not hidden:
		try_fire()
	if Input.is_action_just_pressed("switch_weapon") and not hidden:
		switch_weapon()
	if Input.is_action_just_pressed("throw") and not Inputs.is_recapture_click() and not hidden:
		try_throw()
	var held := is_held()
	if Input.is_action_just_pressed("interact"):
		if not reading.is_empty():
			reading = {}
			document_closed.emit()
		elif hidden:
			if not player.leave_hiding():
				exit_blocked.emit()
		elif player.vehicle:
			player.vehicle.interact(player) # Get out.
		elif held:
			_struggle_press()
		elif looking_at is Door:
			if (looking_at as Door).locked:
				door_locked.emit()
			(looking_at as Door).interact()
		elif looking_at is Document:
			_read(looking_at)
		elif player.can_climb():
			player.start_climb()
		elif looking_at and looking_at.is_in_group(&"interactable"):
			looking_at.interact(player)
		elif looking_at is HidingSpot:
			player.enter_hiding(looking_at)
		elif looking_at is Pickup:
			collect(looking_at)
	_update_cut(delta, hidden or not reading.is_empty() or held)
	struggle = maxf(struggle - struggle_decay * (1.0 if held else 3.0) * delta, 0.0)
	_refresh_view()


# --- Pistol ---------------------------------------------------------------

func switch_weapon() -> void:
	if not has_revolver:
		return
	weapon = &"pistol" if weapon == &"revolver" and has_pistol else &"revolver"
	_refresh_view()
	switched.emit(weapon)


func try_fire() -> void:
	if weapon == &"revolver" and has_revolver:
		_fire_tears()
		return
	if not has_pistol:
		try_flare()
		return
	if not has_pistol or _cooldown > 0.0:
		return
	_cooldown = fire_cooldown
	if rounds <= 0:
		snd_dry.play()
		dry_fired.emit()
		return
	rounds -= 1
	snd_shot.play()
	_flash()
	_recoil()

	var cam := player.camera
	var from := cam.global_position
	var to := from - cam.global_basis.z * shot_range
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 4)
	q.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	var target: Node3D = null
	if not hit.is_empty() and hit.collider is Watcher:
		target = hit.collider
		(target as Watcher).knock_down(knockdown_seconds)
	elif not hit.is_empty() and director:
		director.hit_crowd(hit.rid, knockdown_seconds)
	if director:
		director.make_noise(player.global_position, noise_radius)
	fired.emit(target)


func _fire_tears() -> void:
	if _cooldown > 0.0:
		return
	_cooldown = revolver_cooldown
	if tears_rounds <= 0:
		snd_dry.play()
		dry_fired.emit()
		return
	var cam := player.camera
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * shot_range, 1 | 4)
	q.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and hit.collider and hit.collider.has_method(&"accepts_tears") and not hit.collider.accepts_tears():
		snd_dry.play() # Not yet: the round won't leave the cylinder.
		tears_refused.emit(hit.collider)
		return
	tears_rounds -= 1
	snd_rail.play()
	var kicked := _revolver_rest
	kicked.origin += Vector3(0, 0.01, 0.03)
	kicked.basis = kicked.basis.rotated(Vector3.RIGHT, 0.15)
	var tw := create_tween()
	tw.tween_property(view_revolver, "transform", kicked, 0.03)
	tw.tween_property(view_revolver, "transform", _revolver_rest, 0.3)
	var target: Node3D = null
	var rested := false
	if not hit.is_empty() and hit.collider and hit.collider.has_method(&"take_tears"):
		target = hit.collider
		target.take_tears()
		rested = true
	elif not hit.is_empty() and hit.collider is Watcher:
		target = hit.collider
		(target as Watcher).rest()
		rested = true
	elif not hit.is_empty() and director:
		rested = director.rest_crowd(hit.rid)
	# No noise: the rail is quiet. Nothing comes running.
	if rested:
		gave_rest.emit()
	fired.emit(target)


func _flash() -> void:
	muzzle_flash.light_energy = 9.0
	var tw := create_tween()
	tw.tween_property(muzzle_flash, "light_energy", 0.0, 0.07)


func _recoil() -> void:
	player.head.rotation.x = minf(player.head.rotation.x + 0.03, deg_to_rad(85))
	var kicked := _pistol_rest
	kicked.origin += Vector3(0, 0.015, 0.06)
	kicked.basis = kicked.basis.rotated(Vector3.RIGHT, 0.35)
	var tw := create_tween()
	tw.tween_property(view_pistol, "transform", kicked, 0.04)
	tw.tween_property(view_pistol, "transform", _pistol_rest, 0.22) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


# --- Throwing -------------------------------------------------------------

func try_throw() -> Throwable:
	if throwables.is_empty():
		return null
	var item: StringName = throwables.pop_back()
	var t := (throwable_scenes[item] as PackedScene).instantiate() as Throwable
	var cam := player.camera
	var forward := -cam.global_basis.z
	var world := player.get_parent()
	t.position = world.to_local(cam.global_position + forward * 0.45 + cam.global_basis.x * 0.15)
	world.add_child(t)
	t.linear_velocity = forward * throw_speed + Vector3.UP * 1.5 + player.velocity
	t.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-4, 4), randf_range(-8, 8))
	threw.emit(item)
	return t


# --- Flares ---------------------------------------------------------------

## Strikes a flare and throws it where the subject is looking.
func try_flare() -> Flare:
	if _cooldown > 0.0:
		return null
	if flares <= 0:
		no_flares.emit()
		return null
	_cooldown = 0.6
	flares -= 1
	var f := flare_scene.instantiate() as Flare
	var cam := player.camera
	var forward := -cam.global_basis.z
	var world := player.get_parent()
	world.add_child(f)
	f.global_transform = Transform3D(cam.global_basis, cam.global_position + forward * 0.5 + cam.global_basis.x * 0.2)
	f.linear_velocity = forward * flare_throw_speed + Vector3.UP * 1.2 + player.velocity
	f.angular_velocity = cam.global_basis.x * randf_range(-6.0, -3.0)
	flare_thrown.emit(f)
	return f


# --- Line knife -----------------------------------------------------------

func _update_cut(delta: float, busy: bool) -> void:
	if not Input.is_action_pressed("cut"):
		_cut_refused = false
		cutting = maxf(cutting - delta * 2.0, 0.0)
		return
	if busy or not has_knife:
		return
	var tether := get_tree().get_first_node_in_group(&"tether") as Tether
	var refuse := ""
	if tether == null or not tether.enabled:
		refuse = "YOU'RE NOT ON THE ROPE"
	elif tether.cut:
		refuse = "THE ROPE IS ALREADY CUT"
	elif player.is_rappelling():
		refuse = "NOT WHILE YOU'RE HANGING ON IT"
	if refuse != "":
		if not _cut_refused:
			_cut_refused = true
			cutting = 0.0
			cut_refused.emit(refuse)
		return
	cutting += delta / cut_time
	_saw -= delta
	if _saw <= 0.0:
		_saw = 0.28
		_knife_jab()
	if cutting >= 1.0:
		cutting = 0.0
		_cut_refused = true # Don't start on nothing while C is still held.
		snd_cut.play()
		tether.cut_line()
		rope_cut.emit()


# --- Knife ----------------------------------------------------------------

func _struggle_press() -> void:
	if not has_knife or player.stamina <= 0.0:
		return
	struggle += struggle_per_press
	player.stamina = maxf(player.stamina - struggle_breath_cost, 0.0)
	_knife_jab()
	if struggle >= 1.0:
		_break_free()


func _break_free() -> void:
	struggle = 0.0
	snd_slash.play()
	var center := player.global_position
	for w in director.watchers_near_player(director.grab_radius + 0.5):
		w.shove(w.global_position - center, shove_distance, shove_down_seconds)
	director.shove_crowds(center, director.grab_radius + 0.5, shove_distance, shove_down_seconds)
	director.break_hold()
	broke_free.emit()


func _knife_jab() -> void:
	var jab := _knife_rest
	jab.origin += Vector3(0.08, 0.03, -0.12)
	jab.basis = jab.basis.rotated(Vector3.UP, -0.6)
	var tw := create_tween()
	tw.tween_property(view_knife, "transform", jab, 0.05)
	tw.tween_property(view_knife, "transform", _knife_rest, 0.12)


# --- Interact -------------------------------------------------------------

func _update_looking_at() -> void:
	looking_at = null
	if player.is_hidden():
		return
	var cam := player.camera
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * interact_range,
			interact_mask | 1)
	q.collide_with_areas = false
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var c: Node = hit.collider
	if c is Pickup or c is HidingSpot or c is Document or c.is_in_group(&"interactable"):
		looking_at = c
	elif c.owner is Door and not (c.owner as Door).is_open:
		looking_at = c.owner


## Text for the crosshair prompt, e.g. "TAKE BOTTLE" or "HIDE IN LOCKER".
func looking_at_prompt() -> String:
	if looking_at is HidingSpot:
		return "HIDE IN " + (looking_at as HidingSpot).display_name
	if looking_at is Pickup:
		return "TAKE " + (looking_at as Pickup).display_name
	if looking_at is Door:
		return (looking_at as Door).display_prompt()
	if looking_at is Document:
		return "READ " + (looking_at as Document).display_name
	if looking_at and looking_at.is_in_group(&"interactable"):
		return looking_at.interact_prompt()
	return ""


func _read(doc: Document) -> void:
	reading = {"title": doc.title, "text": doc.text}
	documents.append(reading)
	snd_pickup.play()
	doc.queue_free()
	looking_at = null
	document_opened.emit(reading)


func collect(p: Pickup) -> void:
	match p.item:
		&"knife", &"line_knife":
			has_knife = true
		&"flares":
			if flares >= max_flares:
				hands_full.emit()
				return
			flares = mini(flares + 3, max_flares)
		&"flare":
			if flares >= max_flares:
				hands_full.emit()
				return
			flares += 1
		&"pistol":
			has_pistol = true
		&"tears_round":
			tears_rounds += 1
		&"revolver":
			has_revolver = true
			tears_rounds += 24
			weapon = &"revolver"
		_:
			if throwable_scenes.has(p.item):
				if throwables.size() >= max_throwables:
					hands_full.emit()
					return
				throwables.append(p.item)
	snd_pickup.play()
	picked_up.emit(p.item)
	p.queue_free()
	looking_at = null
	_refresh_view()
