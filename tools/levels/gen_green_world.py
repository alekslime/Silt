"""Generates scenes/green/green_world.tscn: the Green world's layout.

Run:  python tools/levels/gen_green_world.py

Godot coordinates (metres; -Z is ahead from the mirror):
  mirror at the origin, subject at (0, 0, -2.5)
  a dirt road runs to the farmhouse at (0, 0, -112), porch toward the mirror
  barn at (26, 0, -128), windmill at (-22, 0, -98), truck in the yard
  storm shelter behind-left of the house: a ramp down from (-11, 0, -112.6)
  to a room at y = -2.6 where the diary lies on a crate
  cornfields either side of the road, a scarecrow in the left one
Hand edits to the .tscn are overwritten.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from tscn import Scene, tr  # noqa: E402

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "scenes", "green", "green_world.tscn")
HOUSE = (0.0, 0.0, -112.0)
BARN = (26.0, 0.0, -128.0)
rng = random.Random(1953)

s = Scene()
W = "View/SubViewport/World"
T = W + "/Terrain"

script = s.ext("Script", "res://scenes/green/green_world.gd")
post = s.ext("Shader", "res://shaders/ps1_post.gdshader")
concrete = s.ext("Material", "res://materials/concrete_wall.tres")
concrete_floor = s.ext("Material", "res://materials/concrete_floor.tres")
mirror = s.ext("PackedScene", "res://scenes/mirror/mirror.tscn")
player = s.ext("PackedScene", "res://scenes/player/player.tscn")
tether = s.ext("Script", "res://scenes/tether/tether.gd")
hud = s.ext("PackedScene", "res://scenes/ui/hud.tscn")
director = s.ext("Script", "res://scenes/unclean/unclean_director.gd")
crowd = s.ext("PackedScene", "res://scenes/unclean/crowd.tscn")
house = s.ext("PackedScene", "res://assets/models/farmhouse.glb")
barn = s.ext("PackedScene", "res://assets/models/barn.glb")
doors = s.ext("PackedScene", "res://assets/models/cellar_doors.glb")
scarecrow = s.ext("PackedScene", "res://assets/models/scarecrow.glb")
scarecrow_script = s.ext("Script", "res://scenes/green/scarecrow.gd")
corn = s.ext("PackedScene", "res://assets/models/corn.glb")
scatter = s.ext("Script", "res://scripts/fx/scatter.gd")
fence = s.ext("PackedScene", "res://assets/models/fence.glb")
windmill = s.ext("PackedScene", "res://assets/models/windmill.glb")
spin = s.ext("Script", "res://scripts/fx/spin.gd")
truck = s.ext("PackedScene", "res://assets/models/truck.glb")
hay = s.ext("PackedScene", "res://assets/models/hay_bale.glb")
crate = s.ext("PackedScene", "res://assets/models/crate.glb")
photo = s.ext("PackedScene", "res://scenes/green/photo_document.tscn")
diary = s.ext("PackedScene", "res://scenes/green/diary_document.tscn")
figure_script = s.ext("Script", "res://scenes/blue/figure.gd")
watcher_model = s.ext("PackedScene", "res://assets/models/watcher.glb")
figure_skin = s.ext("Material", "res://materials/figure_skin.tres")
crawler_script = s.ext("Script", "res://scenes/blue/crawler.gd")
crawler_model = s.ext("PackedScene", "res://assets/models/crawler.glb")
crawler_skin = s.ext("Material", "res://materials/crawler_skin.tres")
groan = s.ext("AudioStream", "res://assets/audio/groan.wav")
flicker = s.ext("Script", "res://scripts/fx/flicker.gd")
crickets = s.ext("AudioStream", "res://assets/audio/crickets.wav")
creak = s.ext("AudioStream", "res://assets/audio/windmill_creak.wav")
bottle = s.ext("PackedScene", "res://scenes/pickups/bottle_pickup.tscn")
can = s.ext("PackedScene", "res://scenes/pickups/can_pickup.tscn")

s.sub("ShaderMaterial", "post", {
    "shader": post,
    "shader_parameter/color_levels": "32.0",
    "shader_parameter/dither_strength": "1.0",
    "shader_parameter/vignette": "0.5",
    "shader_parameter/grain": "0.06",
    "shader_parameter/chroma_split": "0.0025",
    "shader_parameter/tint": "Vector3(0.88, 1.06, 0.84)",
    "shader_parameter/signal_loss": "0.0",
})
s.sub("ProceduralSkyMaterial", "sky_mat", {
    "sky_top_color": "Color(0.13, 0.16, 0.14, 1)",
    "sky_horizon_color": "Color(0.34, 0.38, 0.31, 1)",
    "ground_bottom_color": "Color(0.08, 0.09, 0.07, 1)",
    "ground_horizon_color": "Color(0.34, 0.38, 0.31, 1)",
    "sun_angle_max": "0.0",
})
s.sub("Sky", "sky", {"sky_material": 'SubResource("sky_mat")'})
s.sub("Environment", "env", {
    "background_mode": "2",
    "sky": 'SubResource("sky")',
    "ambient_light_source": "2",
    "ambient_light_color": "Color(0.45, 0.52, 0.42, 1)",
    "ambient_light_energy": "0.45",
    "tonemap_mode": "2",
    "fog_enabled": "true",
    "fog_light_color": "Color(0.3, 0.34, 0.28, 1)",
    "fog_density": "0.013",
    "fog_sky_affect": "0.5",
})
s.sub("NavigationMesh", "navmesh", {"cell_size": "0.25"})

s.node("GreenWorld", "Node", parent=None, props={
    "script": script, "bake_navigation": "false", "view_distance": "450.0",
    "intro_prompt": '"WASD move · SHIFT sprint · F light · E read · hold R to reel in"'})
s.node("View", "SubViewportContainer", props={
    "texture_filter": "1", "material": 'SubResource("post")', "anchors_preset": "15",
    "anchor_right": "1.0", "anchor_bottom": "1.0", "grow_horizontal": "2", "grow_vertical": "2",
    "mouse_filter": "2", "stretch": "true", "stretch_shrink": "3"})
s.node("SubViewport", "SubViewport", parent="View", props={
    "handle_input_locally": "false", "audio_listener_enable_3d": "true",
    "size": "Vector2i(426, 240)", "render_target_update_mode": "4"})
s.node("World", "Node3D", parent="View/SubViewport")
s.node("WorldEnvironment", "WorldEnvironment", parent=W, props={"environment": 'SubResource("env")'})
s.node("Dusk", "DirectionalLight3D", parent=W, props={
    "transform": tr(yaw=-120, pitch=-14), "light_color": "Color(0.75, 0.8, 0.62, 1)",
    "light_energy": "0.35", "shadow_enabled": "true", "directional_shadow_max_distance": "120.0"})
s.node("Navigation", "NavigationRegion3D", parent=W, props={
    "unique_name_in_owner": "true", "navigation_mesh": 'SubResource("navmesh")'})

# Ground: one big slab with the storm shelter cut into it.
s.node("Terrain", "CSGCombiner3D", parent=W, props={"use_collision": "true"})
s.node("Ground", "CSGBox3D", parent=T, props={
    "unique_name_in_owner": "true", "transform": tr(0, -2, -100), "size": "Vector3(900, 4, 900)"})
s.node("Stairwell", "CSGBox3D", parent=T, props={
    "transform": tr(-11, -0.8, -114.8), "operation": "2", "size": "Vector3(1.6, 3.6, 4.4)",
    "material": concrete})
s.node("ShelterRoom", "CSGBox3D", parent=T, props={
    "transform": tr(-11, -1.425, -118.9), "operation": "2", "size": "Vector3(3, 2.35, 4.2)",
    "material": concrete})
slope_len = math.hypot(4.4, 2.6)
slope = math.degrees(math.atan2(2.6, 4.4))
s.node("Ramp", "CSGBox3D", parent=T, props={
    "transform": tr(-11, -1.3 - 0.17, -114.8, pitch=-slope), "size": f"Vector3(1.6, 0.3, {slope_len + 0.3:.3f})",
    "material": concrete_floor})
s.node("Road", "CSGBox3D", parent=W, props={
    "unique_name_in_owner": "true", "transform": tr(0, 0.012, -52), "size": "Vector3(4, 0.02, 104)"})

# The farm.
s.node("Farmhouse", parent=W, instance=house, props={"transform": tr(*HOUSE)})
s.node("Barn", parent=W, instance=barn, props={"transform": tr(*BARN)})
s.node("CellarDoors", parent=W, instance=doors, props={"transform": tr(-11, 0, -114.8)})
s.node("Truck", parent=W, instance=truck, props={"transform": tr(7.5, 0, -101, yaw=35)})
for i, (x, y, z, yaw) in enumerate(((19.5, 0, -118, 5), (20.6, 0, -118.2, -8), (20.0, 0.5, -118.1, 3),
                                    (31.5, 0, -118.5, 80))):
    s.node(f"Hay{i + 1}", parent=W, instance=hay, props={"transform": tr(x, y, z, yaw=yaw)})
s.node("Windmill", parent=W, instance=windmill, props={"transform": tr(-22, 0, -98, yaw=-30)})
s.node("Rotor", parent=W + "/Windmill", props={"script": spin, "degrees_per_second": "35.0"})
s.node("Creak", "AudioStreamPlayer3D", parent=W + "/Windmill", props={
    "transform": tr(0, 11, 0), "stream": creak, "unit_size": "12.0", "volume_db": "-4.0", "autoplay": "true"})

# Inside: the photograph on the mantel, a lamp.
s.node("Photograph", parent=W, instance=photo, props={"transform": tr(-4.5, 1.42, -112.6, yaw=90)})
s.node("HouseLamp", "OmniLight3D", parent=W, props={
    "transform": tr(1.0, 2.2, -112), "light_color": "Color(1, 0.75, 0.45, 1)", "light_energy": "0.7",
    "omni_range": "7.0", "script": flicker, "base_energy": "0.7", "dropout_chance": "0.004"})
# Below: the diary on a crate, a lantern.
s.node("Crate", parent=W, instance=crate, props={"transform": tr(-11, -2.6, -120.2, yaw=12)})
s.node("Diary", parent=W, instance=diary, props={"transform": tr(-11, -1.9, -120.2, yaw=-20)})
s.node("Lantern", "OmniLight3D", parent=W, props={
    "transform": tr(-10.2, -0.9, -119.0), "light_color": "Color(1, 0.7, 0.4, 1)", "light_energy": "0.8",
    "omni_range": "5.0", "script": flicker, "base_energy": "0.8", "dropout_chance": "0.01"})

# The figure at the top of the barn's ladder.
s.node("Figure", "Node3D", parent=W, props={
    "transform": tr(BARN[0], 3.68, BARN[2] - 1.2, yaw=180), "script": figure_script,
    "skin": figure_skin, "vanish_distance": "8.0"})
s.node("Model", parent=W + "/Figure", instance=watcher_model)

# Fields, fence, scarecrow.
s.node("CornLeft", "MultiMeshInstance3D", parent=W, props={
    "script": scatter, "mesh_scene": corn, "area": "Rect2(-75, -104, 66, 92)", "spacing": "Vector2(1.4, 0.9)",
    "clear": "Array[Vector3]([Vector3(-14, 3.5, -62), Vector3(-22, 5, -98)])", "seed_value": "11"})
s.node("CornRight", "MultiMeshInstance3D", parent=W, props={
    "script": scatter, "mesh_scene": corn, "area": "Rect2(9, -96, 66, 82)", "spacing": "Vector2(1.4, 0.9)",
    "clear": "Array[Vector3]([Vector3(7.5, 6, -101)])", "seed_value": "12"})
k = 0
for side in (-1, 1):
    z = -8.0
    while z > -96.0:
        if rng.random() > 0.18:  # some segments are down
            k += 1
            s.node(f"Fence{k}", parent=W, instance=fence, props={
                "transform": tr(side * 3.4, 0, z, yaw=90 + rng.uniform(-3, 3))})
        z -= 4.0
s.node("Scarecrow", "Node3D", parent=W, props={"transform": tr(-14, 0, -62, yaw=150), "script": scarecrow_script})
s.node("Model", parent=W + "/Scarecrow", instance=scarecrow)

for name, scene, pos in [("Bottle1", bottle, (2.2, 0.8, -110.8)), ("Can1", can, (-1.0, 0, -105.0)),
                         ("Can2", can, (22.0, 0, -121.0)), ("Bottle2", bottle, (-10.2, -2.6, -118.0))]:
    s.node(name, parent=W, instance=scene, props={"transform": tr(*pos)})

# The Unclean: a few in the fields now, three hundred later.
obstacles = [
    (-5.4, -116.4, 10.8, 11.3),   # house and porch
    (19.7, -136.3, 12.6, 16.6),   # barn
    (5.6, -103.2, 3.8, 4.4),      # truck
    (-12.3, -117.4, 2.6, 5.2),    # shelter opening
    (-23.6, -99.6, 3.2, 3.2),     # windmill
]
s.node("Crowd", parent=W, instance=crowd, props={
    "unique_name_in_owner": "true",
    "obstacles": "Array[AABB]([" + ", ".join(f"AABB({x}, -1, {z}, {w}, 8, {d})" for x, z, w, d in obstacles) + "])"})
for i, (radius, speed, start) in enumerate(((230.0, 1.6, 30.0), (310.0, 1.2, 210.0))):
    s.node(f"Crawler{i + 1}", "Node3D", parent=W, props={
        "script": crawler_script, "center": f"Vector3{HOUSE}", "radius": f"{radius}", "speed": f"{speed}",
        "start_degrees": f"{start}", "skin": crawler_skin})
    s.node("Model", parent=W + f"/Crawler{i + 1}", instance=crawler_model)
    s.node("Groan", "AudioStreamPlayer3D", parent=W + f"/Crawler{i + 1}", props={
        "transform": tr(0, 5, 0), "stream": groan, "unit_size": "70.0", "max_distance": "600.0"})

s.node("Mirror", parent=W, instance=mirror)
s.node("Player", parent=W, instance=player, props={"unique_name_in_owner": "true", "transform": tr(0, 0, -2.5)})
s.node("Tether", "Node3D", parent=W, props={
    "unique_name_in_owner": "true", "script": tether, "player_path": 'NodePath("../Player")',
    "anchor_path": 'NodePath("../Mirror/Anchor")', "max_length": "300.0", "reel_speed": "4.0"})
s.node("Director", "Node3D", parent=W, props={
    "unique_name_in_owner": "true", "script": director, "player_path": 'NodePath("../Player")',
    "enabled": "false", "start_count": "0"})

s.node("Crickets", "AudioStreamPlayer", props={"unique_name_in_owner": "true", "stream": crickets,
                                              "volume_db": "-8.0", "autoplay": "true"})
s.node("HUD", instance=hud)

n = s.write(OUT)
print(f"wrote {os.path.normpath(OUT)}: {n} nodes")
