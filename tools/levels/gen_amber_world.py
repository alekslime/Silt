"""Generates scenes/amber/amber_world.tscn: the Amber world's layout.

Run:  python tools/levels/gen_amber_world.py

Godot coordinates (metres; -Z is ahead from the mirror):
  mirror at the origin, subject at (0, 0, -2.5)
  the steeple at (35, 0, -230), the Tears round on its pedestal (y = 1)
  the Unburied starts ~500 m out and crawls a loop around the area
  three more far out on the horizon, passive
The dunes, steeple, ruins, ribcages and skull come from amber_dunes.glb
(tools/blender/make_amber_world.py). Hand edits to the .tscn are overwritten.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from tscn import Scene, tr, vec3  # noqa: E402

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "scenes", "amber", "amber_world.tscn")
STEEPLE = (35.0, 0.0, -230.0)

s = Scene()
W = "View/SubViewport/World"

script = s.ext("Script", "res://scenes/amber/amber_world.gd")
post = s.ext("Shader", "res://shaders/ps1_post.gdshader")
dunes = s.ext("PackedScene", "res://assets/models/amber_dunes.glb")
mirror = s.ext("PackedScene", "res://scenes/mirror/mirror.tscn")
player = s.ext("PackedScene", "res://scenes/player/player.tscn")
tether = s.ext("Script", "res://scenes/tether/tether.gd")
hud = s.ext("PackedScene", "res://scenes/ui/hud.tscn")
director = s.ext("Script", "res://scenes/unclean/unclean_director.gd")
giant = s.ext("PackedScene", "res://scenes/amber/giant.tscn")
tears = s.ext("PackedScene", "res://scenes/pickups/tears_round_pickup.tscn")
bottle = s.ext("PackedScene", "res://scenes/pickups/bottle_pickup.tscn")
wind = s.ext("AudioStream", "res://assets/audio/sand_wind.wav")

s.sub("ShaderMaterial", "post", {
    "shader": post,
    "shader_parameter/color_levels": "32.0",
    "shader_parameter/dither_strength": "1.0",
    "shader_parameter/vignette": "0.45",
    "shader_parameter/grain": "0.05",
    "shader_parameter/chroma_split": "0.0025",
    "shader_parameter/tint": "Vector3(1.1, 1.0, 0.82)",
    "shader_parameter/signal_loss": "0.0",
})
s.sub("ProceduralSkyMaterial", "sky_mat", {
    "sky_top_color": "Color(0.62, 0.48, 0.3, 1)",
    "sky_horizon_color": "Color(0.92, 0.72, 0.46, 1)",
    "sky_curve": "0.25",
    "ground_bottom_color": "Color(0.45, 0.33, 0.2, 1)",
    "ground_horizon_color": "Color(0.92, 0.72, 0.46, 1)",
    "sun_angle_max": "12.0",
    "sun_curve": "0.08",
})
s.sub("Sky", "sky", {"sky_material": 'SubResource("sky_mat")'})
s.sub("Environment", "env", {
    "background_mode": "2",
    "sky": 'SubResource("sky")',
    "ambient_light_source": "3",
    "ambient_light_color": "Color(0.85, 0.68, 0.48, 1)",
    "ambient_light_sky_contribution": "0.6",
    "ambient_light_energy": "0.32",
    "tonemap_mode": "2",
    "fog_enabled": "true",
    "fog_light_color": "Color(0.86, 0.67, 0.43, 1)",
    "fog_sun_scatter": "0.25",
    "fog_density": "0.0017",
    "fog_sky_affect": "0.6",
})
s.sub("NavigationMesh", "navmesh", {"cell_size": "0.25"})

# Sand blown past the subject in a storm.
s.sub("ParticleProcessMaterial", "storm_pm", {
    "emission_shape": "3",
    "emission_box_extents": "Vector3(4, 6, 30)",
    "direction": "Vector3(1, -0.05, 0.25)",
    "spread": "8.0",
    "initial_velocity_min": "16.0",
    "initial_velocity_max": "26.0",
    "gravity": "Vector3(0, -1, 0)",
})
s.sub("StandardMaterial3D", "storm_mat", {
    "transparency": "1",
    "shading_mode": "0",
    "albedo_color": "Color(0.85, 0.68, 0.45, 0.55)",
    "billboard_mode": "3",
})
s.sub("QuadMesh", "storm_quad", {"material": 'SubResource("storm_mat")', "size": "Vector2(0.5, 0.06)"})

s.node("AmberWorld", "Node", parent=None, props={
    "script": script, "bake_navigation": "false", "view_distance": "2500.0",
    "intro_prompt": '"WASD move · SHIFT sprint · stay out of its sight · hold R to reel in"'})
s.node("View", "SubViewportContainer", props={
    "texture_filter": "1", "material": 'SubResource("post")', "anchors_preset": "15",
    "anchor_right": "1.0", "anchor_bottom": "1.0", "grow_horizontal": "2", "grow_vertical": "2",
    "mouse_filter": "2", "stretch": "true", "stretch_shrink": "3"})
s.node("SubViewport", "SubViewport", parent="View", props={
    "handle_input_locally": "false", "audio_listener_enable_3d": "true",
    "size": "Vector2i(426, 240)", "render_target_update_mode": "4"})
s.node("World", "Node3D", parent="View/SubViewport")
s.node("WorldEnvironment", "WorldEnvironment", parent=W, props={"environment": 'SubResource("env")'})
# A low sun ahead, so the giants stand against it.
s.node("Sun", "DirectionalLight3D", parent=W, props={
    "transform": tr(yaw=165, pitch=-11), "light_color": "Color(1, 0.8, 0.55, 1)",
    "light_energy": "1.3", "shadow_enabled": "true", "directional_shadow_max_distance": "700.0",
    "directional_shadow_mode": "0"})

s.node("Navigation", "NavigationRegion3D", parent=W, props={
    "unique_name_in_owner": "true", "navigation_mesh": 'SubResource("navmesh")'})
s.node("Dunes", parent=W, instance=dunes, props={"unique_name_in_owner": "true"})

s.node("TearsRound", parent=W, instance=tears, props={
    "transform": tr(STEEPLE[0], STEEPLE[1] + 1.0, STEEPLE[2], yaw=20)})
s.node("SteepleLight", "OmniLight3D", parent=W, props={
    "transform": tr(STEEPLE[0], 3.0, STEEPLE[2]), "light_color": "Color(1, 0.75, 0.5, 1)",
    "light_energy": "0.6", "omni_range": "6.0"})
for i, pos in enumerate(((2.5, 0, -6.0), (STEEPLE[0] + 1.5, 0, STEEPLE[2] + 2.0))):
    s.node(f"Bottle{i + 1}", parent=W, instance=bottle, props={"transform": tr(*pos)})

# The Unburied, and the far ones.
# It starts crossing the horizon in front of the mirror, left to right.
route = [(260, 0, -380), (330, 0, -150), (170, 0, -20), (-150, 0, -110), (-300, 0, -330), (-80, 0, -480)]
s.node("Giant", parent=W, instance=giant, props={
    "unique_name_in_owner": "true", "transform": tr(-140, 0, -360, yaw=-80),
    "route": "PackedVector3Array(" + ", ".join(f"{x}, {y}, {z}" for x, y, z in route) + ")"})
s.node("Distant", "Node3D", parent=W, props={"unique_name_in_owner": "true"})
for i, (pos, yaw, r) in enumerate((
        ((-650, 0, -900), 90, [(-650, 0, -900), (250, 0, -950)]),
        ((620, 0, -760), 200, [(620, 0, -760), (700, 0, 200)]),
        ((-560, 0, 470), -30, [(-560, 0, 470), (300, 0, 560)]))):
    s.node(f"Far{i + 1}", parent=W + "/Distant", instance=giant, props={
        "transform": tr(*pos, yaw=yaw), "passive": "true", "crawl_speed": "2.0",
        "route": "PackedVector3Array(" + ", ".join(f"{x}, {y}, {z}" for x, y, z in r) + ")"})

s.node("StormSand", "GPUParticles3D", parent=W, props={
    "unique_name_in_owner": "true", "emitting": "false", "amount": "600", "lifetime": "1.6",
    "visibility_aabb": "AABB(-40, -20, -40, 80, 40, 80)",
    "process_material": 'SubResource("storm_pm")', "draw_pass_1": 'SubResource("storm_quad")'})

s.node("Mirror", parent=W, instance=mirror)
s.node("Player", parent=W, instance=player, props={
    "unique_name_in_owner": "true", "transform": tr(0, 0, -2.5)})
s.node("Tether", "Node3D", parent=W, props={
    "unique_name_in_owner": "true", "script": tether, "player_path": 'NodePath("../Player")',
    "anchor_path": 'NodePath("../Mirror/Anchor")', "max_length": "340.0", "reel_speed": "5.0"})
s.node("Director", "Node3D", parent=W, props={
    "unique_name_in_owner": "true", "script": director, "player_path": 'NodePath("../Player")',
    "enabled": "false", "start_count": "0"})

s.node("Wind", "AudioStreamPlayer", props={"unique_name_in_owner": "true", "stream": wind,
                                          "volume_db": "-10.0", "autoplay": "true"})
s.node("HUD", instance=hud)

n = s.write(OUT)
print(f"wrote {os.path.normpath(OUT)}: {n} nodes")
