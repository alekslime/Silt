"""Generates scenes/throat/throat.tscn: descent 1, the Throat.

Run:  python tools/levels/gen_throat.py

The topside (tools/levels/topside.py) round a hole at the origin; below its
funnel, a rough shaft (radius 2.4 m) down to a landing at y -60, where the
old mine's top level once opened. For now (roadmap step 2) the way on is
choked with rubble. Hand edits to the .tscn are overwritten.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from tscn import Scene, tr  # noqa: E402
from topside import PULLEY, START, add_topside  # noqa: E402

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "scenes", "throat", "throat.tscn")
BOTTOM = -60.0
rng = random.Random(96)

s = Scene()
W = "View/SubViewport/World"

script = s.ext("Script", "res://scenes/throat/throat.gd")
post = s.ext("Shader", "res://shaders/ps1_post.gdshader")
rock = s.ext("Material", "res://materials/cave_rock.tres")
timber = s.ext("Material", "res://materials/timber.tres")
player = s.ext("PackedScene", "res://scenes/player/player.tscn")
tether = s.ext("Script", "res://scenes/tether/tether.gd")
hud = s.ext("PackedScene", "res://scenes/ui/hud.tscn")
director = s.ext("Script", "res://scenes/unclean/unclean_director.gd")
radio = s.ext("PackedScene", "res://scenes/radio/radio.tscn")
drip = s.ext("AudioStream", "res://assets/audio/hum_loop.wav")

s.sub("ShaderMaterial", "post", {
    "shader": post,
    "shader_parameter/color_levels": "28.0",
    "shader_parameter/dither_strength": "1.0",
    "shader_parameter/vignette": "0.6",
    "shader_parameter/grain": "0.07",
    "shader_parameter/chroma_split": "0.0025",
    "shader_parameter/tint": "Vector3(0.95, 0.97, 1.02)",
    "shader_parameter/signal_loss": "0.0",
})
s.sub("Environment", "env", {
    "background_mode": "1",
    "background_color": "Color(0.012, 0.014, 0.02, 1)",
    "ambient_light_source": "2",
    "ambient_light_color": "Color(0.35, 0.4, 0.5, 1)",
    "ambient_light_energy": "0.12",
    "tonemap_mode": "2",
    "fog_enabled": "true",
    "fog_light_color": "Color(0.03, 0.035, 0.045, 1)",
    "fog_density": "0.02",
})
s.sub("NavigationMesh", "navmesh", {"cell_size": "0.25"})

s.node("Throat", "Node", parent=None, props={
    "script": script, "bake_navigation": "false", "view_distance": "160.0", "bottom_y": f"{BOTTOM}",
    "intro_prompt": '"WASD move · SHIFT sprint · F lamp · E use"'})
s.node("View", "SubViewportContainer", props={
    "texture_filter": "1", "material": 'SubResource("post")', "anchors_preset": "15",
    "anchor_right": "1.0", "anchor_bottom": "1.0", "grow_horizontal": "2", "grow_vertical": "2",
    "mouse_filter": "2", "stretch": "true", "stretch_shrink": "3"})
s.node("SubViewport", "SubViewport", parent="View", props={
    "handle_input_locally": "false", "audio_listener_enable_3d": "true",
    "size": "Vector2i(426, 240)", "render_target_update_mode": "4"})
s.node("World", "Node3D", parent="View/SubViewport")
s.node("WorldEnvironment", "WorldEnvironment", parent=W, props={"environment": 'SubResource("env")'})
s.node("Navigation", "NavigationRegion3D", parent=W, props={
    "unique_name_in_owner": "true", "navigation_mesh": 'SubResource("navmesh")'})

add_topside(s, W, BOTTOM)

# --- Below the funnel: the shaft and the landing ----------------------------------------------
U = W + "/Underground"
s.node("Underground", "CSGCombiner3D", parent=W, props={"use_collision": "true"})
s.node("Block", "CSGBox3D", parent=U, props={
    "transform": tr(0, (BOTTOM - 3 - 8.6) / 2, -2), "size": f"Vector3(20, {abs(BOTTOM - 3 + 8.6)}, 20)",
    "material": rock})
s.node("Shaft", "CSGCylinder3D", parent=U, props={
    "transform": tr(0, (BOTTOM + 2 - 8.0) / 2, 0), "radius": "2.4", "height": f"{abs(BOTTOM + 2 + 8.0) + 2}",
    "sides": "14", "operation": "2", "material": rock})
# Ledges and bulges so the walls don't read as a pipe.
for i in range(10):
    y = rng.uniform(BOTTOM + 6, -12)
    a = rng.uniform(0, 2 * math.pi)
    s.node(f"Bulge{i}", "CSGBox3D", parent=U, props={
        "transform": tr(math.cos(a) * 2.5, y, math.sin(a) * 2.5, yaw=rng.uniform(0, 90)),
        "size": f"Vector3({rng.uniform(0.6, 1.4):.2f}, {rng.uniform(0.4, 1.5):.2f}, {rng.uniform(0.6, 1.4):.2f})",
        "material": rock})
s.node("Landing", "CSGBox3D", parent=U, props={
    "transform": tr(0, BOTTOM + 1.75, -1.5), "size": "Vector3(7, 3.5, 8)", "operation": "2", "material": rock})
s.node("Mouth", "CSGBox3D", parent=U, props={
    "transform": tr(0, BOTTOM + 1.3, -6.5), "size": "Vector3(3, 2.6, 3)", "operation": "2", "material": rock})
# Old timber sets at the mouth, and the rubble that fills it.
for x in (-1.4, 1.4):
    s.node(f"Set{x}", "CSGBox3D", parent=U, props={
        "transform": tr(x, BOTTOM + 1.25, -5.2), "size": "Vector3(0.22, 2.5, 0.22)", "material": timber})
s.node("Cap", "CSGBox3D", parent=U, props={
    "transform": tr(0, BOTTOM + 2.55, -5.2), "size": "Vector3(3.2, 0.24, 0.26)", "material": timber})
for i in range(9):
    s.node(f"Rubble{i}", "CSGBox3D", parent=U, props={
        "transform": tr(rng.uniform(-1.3, 1.3), BOTTOM + rng.uniform(0.2, 2.2), -6.2 - rng.uniform(0, 1.6),
                        yaw=rng.uniform(0, 90), pitch=rng.uniform(-30, 30)),
        "size": f"Vector3({rng.uniform(0.6, 1.3):.2f}, {rng.uniform(0.5, 1.1):.2f}, {rng.uniform(0.6, 1.2):.2f})",
        "material": rock})
s.node("RubbleFill", "CSGBox3D", parent=U, props={
    "transform": tr(0, BOTTOM + 0.8, -7.4), "size": "Vector3(3, 1.6, 1.6)", "material": rock})
s.node("Drip", "AudioStreamPlayer3D", parent=W, props={
    "transform": tr(0, BOTTOM + 2, -3), "stream": drip, "volume_db": "-20.0", "autoplay": "true", "max_distance": "25.0"})

# --- The subject, the rope, the radio ---------------------------------------------------------
x, y, z, yaw = START
s.node("Player", parent=W, instance=player, props={"unique_name_in_owner": "true", "transform": tr(x, y, z, yaw=yaw)})
s.node("Tether", "Node3D", parent=W, props={
    "unique_name_in_owner": "true", "script": tether, "player_path": 'NodePath("../Player")',
    "anchor_path": 'NodePath("../Pulley")', "return_path": 'NodePath("../Landing")', "reel_speed": "3.5",
    "cable_color": "Color(0.75, 0.35, 0.12, 1)"})
s.node("Director", "Node3D", parent=W, props={
    "unique_name_in_owner": "true", "script": director, "player_path": 'NodePath("../Player")',
    "enabled": "false", "start_count": "0"})
s.node("HUD", instance=hud)
s.node("Radio", instance=radio, props={"unique_name_in_owner": "true", "hud_path": 'NodePath("../HUD")'})

n = s.write(OUT)
print(f"wrote {os.path.normpath(OUT)}: {n} nodes")
