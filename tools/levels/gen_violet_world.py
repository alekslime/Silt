"""Generates scenes/violet/violet_world.tscn: the Violet world's layout.

Run:  python tools/levels/gen_violet_world.py

Godot coordinates (metres; -Z is ahead from the mirror):
  mirror at the origin in a small square, subject at (0, 0, -2.5)
  an avenue (road x -7..7, pavements to +-13) runs between city blocks to
  the X.E.A. tower: footprint x -20..20, z -130..-170, lobby doors at z -130
  lift shaft at (0, -150), doorway toward the mirror; stops at the lobby
  (y 0), floor 13 (y 40) and floor 74 (y 124). The floors are closer
  together than 74 storeys would be, so the ward is within the 300 m cable:
  about 29 m of it is left when the lift reaches 74.
  floor 13: a dark office, the breaker on the west wall
  floor 74: the recovery ward, tubes either side of the aisle to the windows
Hand edits to the .tscn are overwritten.
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from tscn import Scene, tr  # noqa: E402

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "scenes", "violet", "violet_world.tscn")
SHAFT_Z = -150.0
F13, F74 = 40.0, 124.0
rng = random.Random(1974)

s = Scene()
W = "View/SubViewport/World"

script = s.ext("Script", "res://scenes/violet/violet_world.gd")
post = s.ext("Shader", "res://shaders/ps1_post.gdshader")
concrete = s.ext("Material", "res://materials/concrete_wall.tres")
concrete_floor = s.ext("Material", "res://materials/concrete_floor.tres")
carpet = s.ext("Material", "res://materials/violet_carpet.tres")
ward = s.ext("Material", "res://materials/violet_ward.tres")
mirror = s.ext("PackedScene", "res://scenes/mirror/mirror.tscn")
player = s.ext("PackedScene", "res://scenes/player/player.tscn")
tether = s.ext("Script", "res://scenes/tether/tether.gd")
hud = s.ext("PackedScene", "res://scenes/ui/hud.tscn")
director = s.ext("Script", "res://scenes/unclean/unclean_director.gd")
crowd = s.ext("PackedScene", "res://scenes/unclean/crowd.tscn")
shell = s.ext("PackedScene", "res://assets/models/tower_shell.glb")
blocks = {k: s.ext("PackedScene", f"res://assets/models/block_{k}.glb") for k in "abc"}
car = s.ext("PackedScene", "res://scenes/violet/car.tscn")
wreck = s.ext("PackedScene", "res://assets/models/car_wreck.glb")
lift = s.ext("PackedScene", "res://scenes/violet/lift.tscn")
breaker = s.ext("PackedScene", "res://scenes/violet/breaker.tscn")
tube = s.ext("PackedScene", "res://assets/models/recovery_tube.glb")
tube_glass = s.ext("Material", "res://materials/tube_glass.tres")
tube_fluid = s.ext("Material", "res://materials/tube_fluid.tres")
desk = s.ext("PackedScene", "res://assets/models/office_desk.glb")
partition = s.ext("PackedScene", "res://assets/models/partition.glb")
reception = s.ext("PackedScene", "res://assets/models/reception_desk.glb")
lamp = s.ext("PackedScene", "res://assets/models/street_lamp.glb")
tree = s.ext("PackedScene", "res://assets/models/tree.glb")
directory = s.ext("PackedScene", "res://scenes/violet/directory_document.tscn")
ledger = s.ext("PackedScene", "res://scenes/violet/ledger_document.tscn")
chart = s.ext("PackedScene", "res://scenes/violet/chart_document.tscn")
figure_script = s.ext("Script", "res://scenes/blue/figure.gd")
skin_script = s.ext("Script", "res://scripts/fx/skin.gd")
watcher_model = s.ext("PackedScene", "res://assets/models/watcher.glb")
figure_skin = s.ext("Material", "res://materials/figure_skin.tres")
unclean_skin = s.ext("Material", "res://materials/unclean_skin.tres")
crawler_script = s.ext("Script", "res://scenes/blue/crawler.gd")
crawler_model = s.ext("PackedScene", "res://assets/models/crawler.glb")
crawler_skin = s.ext("Material", "res://materials/crawler_skin.tres")
groan = s.ext("AudioStream", "res://assets/audio/groan.wav")
flicker = s.ext("Script", "res://scripts/fx/flicker.gd")
wind = s.ext("AudioStream", "res://assets/audio/city_wind.wav")
bottle = s.ext("PackedScene", "res://scenes/pickups/bottle_pickup.tscn")
can = s.ext("PackedScene", "res://scenes/pickups/can_pickup.tscn")

s.sub("ShaderMaterial", "post", {
    "shader": post,
    "shader_parameter/color_levels": "32.0",
    "shader_parameter/dither_strength": "1.0",
    "shader_parameter/vignette": "0.5",
    "shader_parameter/grain": "0.06",
    "shader_parameter/chroma_split": "0.0025",
    "shader_parameter/tint": "Vector3(1.0, 0.9, 1.1)",
    "shader_parameter/signal_loss": "0.0",
})
s.sub("ProceduralSkyMaterial", "sky_mat", {
    "sky_top_color": "Color(0.12, 0.09, 0.17, 1)",
    "sky_horizon_color": "Color(0.42, 0.32, 0.46, 1)",
    "ground_bottom_color": "Color(0.07, 0.06, 0.08, 1)",
    "ground_horizon_color": "Color(0.42, 0.32, 0.46, 1)",
    "sun_angle_max": "0.0",
})
s.sub("Sky", "sky", {"sky_material": 'SubResource("sky_mat")'})
s.sub("Environment", "env", {
    "background_mode": "2",
    "sky": 'SubResource("sky")',
    "ambient_light_source": "2",
    "ambient_light_color": "Color(0.5, 0.44, 0.6, 1)",
    "ambient_light_energy": "0.42",
    "tonemap_mode": "2",
    "fog_enabled": "true",
    "fog_light_color": "Color(0.33, 0.27, 0.38, 1)",
    "fog_density": "0.008",
    "fog_sky_affect": "0.6",
})
s.sub("NavigationMesh", "navmesh", {"cell_size": "0.25"})

s.node("VioletWorld", "Node", parent=None, props={
    "script": script, "bake_navigation": "false", "view_distance": "600.0",
    "intro_prompt": '"WASD move · SHIFT sprint · F light · E use · hold R to reel in"'})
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
    "transform": tr(yaw=-70, pitch=-12), "light_color": "Color(0.85, 0.62, 0.7, 1)",
    "light_energy": "0.45", "shadow_enabled": "true", "directional_shadow_max_distance": "160.0"})
s.node("Navigation", "NavigationRegion3D", parent=W, props={
    "unique_name_in_owner": "true", "navigation_mesh": 'SubResource("navmesh")'})


def csg(parent, name, pos, size, op=0, mat=None, unique=False):
    props = {"transform": tr(*pos), "size": f"Vector3({size[0]}, {size[1]}, {size[2]})"}
    if op:
        props["operation"] = str(op)
    if mat:
        props["material"] = mat
    if unique:
        props["unique_name_in_owner"] = "true"
    s.node(name, "CSGBox3D", parent=parent, props=props)


# --- Ground, road ------------------------------------------------------------------------
T = W + "/Terrain"
s.node("Terrain", "CSGCombiner3D", parent=W, props={"use_collision": "true"})
csg(T, "Ground", (0, -2, -100), (900, 4, 900), unique=True)
csg(T, "Pit", (0, -0.55, SHAFT_Z), (2.6, 1.3, 2.4), op=2, mat=concrete)
s.node("Road", "CSGBox3D", parent=W, props={
    "unique_name_in_owner": "true", "transform": tr(0, 0.012, -70), "size": "Vector3(14, 0.02, 120)"})

# --- The tower: lobby walls, floor slabs, the shaft, solid mass between floors ----------------
L = W + "/Lobby"
s.node("Lobby", "CSGCombiner3D", parent=W, props={"use_collision": "true"})
csg(L, "Front", (0, 3, -130), (40.4, 6, 0.4), mat=concrete)
csg(L, "Back", (0, 3, -170), (40.4, 6, 0.4), mat=concrete)
csg(L, "West", (-20, 3, -150), (0.4, 6, 40.4), mat=concrete)
csg(L, "East", (20, 3, -150), (0.4, 6, 40.4), mat=concrete)
csg(L, "Ceiling", (0, 6.2, -150), (40.4, 0.4, 40.4), mat=concrete_floor)
csg(L, "Doors", (0, 2.0, -130), (7, 4, 1), op=2)
csg(L, "WindowL", (-12, 3.1, -130), (11, 3.2, 1), op=2)
csg(L, "WindowR", (12, 3.1, -130), (11, 3.2, 1), op=2)
csg(L, "WindowW", (-20, 3.2, -150), (1, 2.8, 28), op=2)
csg(L, "WindowE", (20, 3.2, -150), (1, 2.8, 28), op=2)
csg(L, "Hole", (0, 6.2, SHAFT_Z), (3.2, 1, 3.0), op=2)


def floor_set(name, y, slab_mat, windows):
    p = W + "/" + name
    s.node(name, "CSGCombiner3D", parent=W, props={"use_collision": "true"})
    h = 3.5
    csg(p, "Slab", (0, y - 0.15, -150), (40, 0.3, 40), mat=slab_mat)
    csg(p, "Ceiling", (0, y + h + 0.15, -150), (40, 0.3, 40), mat=concrete_floor)
    for wn, pos, size in (("South", (0, y + h / 2, -130.2), (40.4, h, 0.4)),
                          ("North", (0, y + h / 2, -169.8), (40.4, h, 0.4)),
                          ("West", (-19.8, y + h / 2, -150), (0.4, h, 40.4)),
                          ("East", (19.8, y + h / 2, -150), (0.4, h, 40.4))):
        csg(p, wn, pos, size, mat=concrete)
    if windows:
        for wn, pos, size in (("WinS", (0, y + 2.0, -130.2), (36, 2.2, 1)), ("WinN", (0, y + 2.0, -169.8), (36, 2.2, 1)),
                              ("WinW", (-19.8, y + 2.0, -150), (1, 2.2, 36)), ("WinE", (19.8, y + 2.0, -150), (1, 2.2, 36))):
            csg(p, wn, pos, size, op=2)
    csg(p, "Hole", (0, y + 1.7, SHAFT_Z), (3.2, 4.4, 3.0), op=2)


floor_set("Floor13", F13, carpet, windows=False)
floor_set("Floor74", F74, ward, windows=True)

S = W + "/Shaft"
s.node("Shaft", "CSGCombiner3D", parent=W, props={"use_collision": "true"})
csg(S, "Outer", (0, 61.4, SHAFT_Z), (3.2, 125.2, 3.0), mat=concrete)
csg(S, "Inner", (0, 61.4, SHAFT_Z), (2.6, 126, 2.4), op=2, mat=concrete)
for i, y in enumerate((0.0, F13, F74)):
    csg(S, f"Doorway{i}", (0, y + 1.2, SHAFT_Z + 1.35), (1.4, 2.4, 0.6), op=2, mat=concrete)
for i, y in enumerate((F13, F74)):
    csg(S, f"Sill{i}", (0, y - 0.1, SHAFT_Z + 1.3), (1.4, 0.2, 0.4), mat=concrete_floor)

# Solid between the floors (no one goes there): the cable can't cut through the building.
s.node("TowerMass", "StaticBody3D", parent=W, props={"collision_layer": "1", "collision_mask": "0"})
for k, (y0, y1) in enumerate(((6.4, F13 - 0.3), (F13 + 3.8, F74 - 0.3))):
    h, cy = y1 - y0, (y0 + y1) / 2
    s.sub("BoxShape3D", f"mass_w{k}", {"size": f"Vector3(18.4, {h:.3f}, 40.4)"})
    s.sub("BoxShape3D", f"mass_ns{k}", {"size": f"Vector3(3.2, {h:.3f}, 18.5)"})
    for n, pos, shape in ((f"W{k}", (-10.8, cy, -150), "w"), (f"E{k}", (10.8, cy, -150), "w"),
                          (f"N{k}", (0, cy, -160.75), "ns"), (f"S{k}", (0, cy, -139.25), "ns")):
        s.node(n, "CollisionShape3D", parent=W + "/TowerMass", props={
            "transform": tr(*pos), "shape": f'SubResource("mass_{shape}{k}")'})
s.node("TowerShell", parent=W, instance=shell, props={"transform": tr(0, 0, SHAFT_Z)})

s.node("Lift", parent=W, instance=lift, props={
    "unique_name_in_owner": "true", "transform": tr(0, 0, SHAFT_Z),
    "stops": f"PackedFloat32Array(0, {F13}, {F74})", "labels": 'PackedStringArray("L", "13", "74")',
    "floors": "PackedInt32Array(1, 13, 74)"})

# --- Lobby ---------------------------------------------------------------------------------
s.node("Reception", parent=W, instance=reception, props={"transform": tr(-8, 0, -141)})
s.node("Directory", parent=W, instance=directory, props={"transform": tr(-8.6, 1.15, -141.1, yaw=12)})
for i, (x, z) in enumerate(((12.5, -138.0), (-15.0, -161.0), (14.0, -164.0))):
    s.node(f"LobbyTree{i + 1}", parent=W, instance=tree, props={"transform": tr(x, 0, z, yaw=rng.uniform(0, 360))})
s.node("LobbyLamp", "OmniLight3D", parent=W, props={
    "transform": tr(0, 5.2, -146), "light_color": "Color(0.85, 0.8, 1, 1)", "light_energy": "0.7",
    "omni_range": "11.0", "script": flicker, "base_energy": "0.7", "dropout_chance": "0.01"})
s.node("Bottle1", parent=W, instance=bottle, props={"transform": tr(-6.6, 1.15, -140.8)})
s.node("Can1", parent=W, instance=can, props={"transform": tr(3.0, 0, -136.0)})

# --- Floor 13: a dark office ---------------------------------------------------------------
desk_boxes = []
k = 0
for x in (-16, -12, -8, 8, 12, 16):
    for z in (-134, -139, -144, -156, -161, -166):
        k += 1
        yaw = 0 if rng.random() < 0.5 else 180
        s.node(f"Desk13_{k}", parent=W, instance=desk, props={"transform": tr(x, F13, z, yaw=yaw + rng.uniform(-6, 6))})
        desk_boxes.append((x - 0.9, z - 1.1, 1.8, 2.2))
        if rng.random() < 0.6:
            k += 1
            s.node(f"Part13_{k}", parent=W, instance=partition, props={"transform": tr(x, F13, z - 2.4)})
            desk_boxes.append((x - 1.0, z - 2.45, 2.0, 0.1))
s.node("Breaker", parent=W, instance=breaker, props={
    "unique_name_in_owner": "true", "transform": tr(-19.55, F13, -160, yaw=90)})
s.node("Emergency", "OmniLight3D", parent=W, props={
    "unique_name_in_owner": "true", "transform": tr(-18.6, F13 + 2.8, -160), "light_color": "Color(1, 0.12, 0.08, 1)",
    "light_energy": "1.2", "omni_range": "7.0", "script": flicker, "base_energy": "1.2", "dropout_chance": "0.02"})
s.node("Floor13Lights", "Node3D", parent=W, props={"unique_name_in_owner": "true"})
for i, (x, z) in enumerate(((-11, -137), (11, -137), (-11, -163), (11, -163), (-11, -150), (11, -150), (0, -136), (0, -164))):
    s.node(f"Tube{i + 1}", "OmniLight3D", parent=W + "/Floor13Lights", props={
        "transform": tr(x, F13 + 3.2, z), "light_color": "Color(0.9, 0.95, 1, 1)", "light_energy": "0.9",
        "omni_range": "11.0"})
cab_box = (-1.7, SHAFT_Z - 1.6, 3.4, 3.6)
s.node("Crowd13", parent=W, instance=crowd, props={
    "unique_name_in_owner": "true", "sight_distance": "3.0", "capacity": "60",
    "obstacles": "Array[AABB]([" + ", ".join(f"AABB({x:.2f}, {F13 - 1}, {z:.2f}, {w}, 6, {d})"
                                             for x, z, w, d in desk_boxes + [cab_box]) + "])"})

# --- Floor 74: the recovery ward -------------------------------------------------------------
for i, z in enumerate((-133.5, -136.5, -139.5, -142.5)):
    for side in (-1, 1):
        name = f"Tube{'L' if side < 0 else 'R'}{i + 1}"
        x = side * 4.5
        yaw = -90 * side  # Fronts face the aisle.
        s.node(name, parent=W, instance=tube, props={"transform": tr(x, F74, z, yaw=yaw)})
        s.node("Glass", parent=f"{W}/{name}", props={"material_override": tube_glass})
        s.node("Fluid", parent=f"{W}/{name}", props={"material_override": tube_fluid})
        if not (i == 3 and side > 0):  # One stands empty, drained.
            s.node(f"Patient{name[4:]}", "Node3D", parent=W, props={
                "transform": tr(x, F74 + 0.36, z, yaw=yaw + rng.uniform(-25, 25), scale=0.92),
                "script": skin_script, "skin": unclean_skin})
            s.node("Model", parent=f"{W}/Patient{name[4:]}", instance=watcher_model)
s.node("Station", parent=W, instance=desk, props={"transform": tr(11, F74, -140)})
s.node("Ledger", parent=W, instance=ledger, props={"transform": tr(10.6, F74 + 0.76, -140.1, yaw=-15)})
s.node("ChartDesk", parent=W, instance=desk, props={"transform": tr(-11, F74, -136, yaw=180)})
s.node("Chart", parent=W, instance=chart, props={"transform": tr(-11.3, F74 + 0.77, -136.1, yaw=170)})
for i, (x, z, yaw) in enumerate(((8, -147, 0), (-8, -147, 0), (13, -133, 90), (-14, -144, 90), (8, -158, 0), (-8, -160, 0))):
    s.node(f"Part74_{i + 1}", parent=W, instance=partition, props={"transform": tr(x, F74, z, yaw=yaw)})
for i, (x, z) in enumerate(((0, -137), (0, -144), (10, -136), (-10, -140), (0, -160))):
    s.node(f"Ward{i + 1}", "OmniLight3D", parent=W, props={
        "transform": tr(x, F74 + 3.2, z), "light_color": "Color(0.85, 0.8, 1, 1)", "light_energy": "0.55",
        "omni_range": "9.0", "script": flicker, "base_energy": "0.55", "dropout_chance": "0.006"})
s.node("Figure", "Node3D", parent=W, props={
    "transform": tr(0, F74, -131.6), "script": figure_script, "skin": figure_skin, "vanish_distance": "9.0"})
s.node("Model", parent=W + "/Figure", instance=watcher_model)

# --- The city --------------------------------------------------------------------------------
avenue = [  # (block, x, z, yaw): the two rows along the avenue, then the square behind the mirror
    ("c", -26, -19, 0), ("a", -23, -41, 0), ("b", -22, -70, 0), ("a", -23, -98, 0), ("c", -26, -120, 0),
    ("b", 22, -25, 0), ("c", 26, -51, 0), ("a", 23, -73, 0), ("b", 22, -101, 0), ("c", 26, -121, 0),
    ("b", 0, 26, 90), ("a", -27, 14, 0), ("a", 27, 14, 0),
]
SIZE = {"a": (18, 18), "b": (16, 26), "c": (24, 14)}
block_boxes = []
for i, (b, x, z, yaw) in enumerate(avenue):
    s.node(f"Block{i + 1}", parent=W, instance=blocks[b], props={"transform": tr(x, 0, z, yaw=yaw)})
    w, d = SIZE[b] if yaw == 0 else SIZE[b][::-1]
    block_boxes.append((x - w / 2, z - d / 2, w, d))
k = 0
for _ in range(60):  # The skyline beyond: out of reach, there to be seen.
    x = rng.choice((-1, 1)) * rng.uniform(42, 150)
    z = rng.uniform(60, -330)
    if abs(x) < 60 and -200 < z < -120:
        continue
    k += 1
    s.node(f"Far{k}", parent=W, instance=blocks[rng.choice("abc")], props={
        "transform": tr(x, 0, z, yaw=rng.choice((0, 90, 180, 270)), scale=rng.uniform(1.1, 2.2))})
for x in range(-60, 61, 30):
    for z in (-200, -235):
        k += 1
        s.node(f"Far{k}", parent=W, instance=blocks[rng.choice("ab")], props={
            "transform": tr(x + rng.uniform(-5, 5), 0, z, yaw=rng.choice((0, 90)), scale=rng.uniform(1.2, 2.4))})

for i, z in enumerate(range(-14, -128, -20)):
    s.node(f"LampL{i + 1}", parent=W, instance=lamp, props={"transform": tr(-11.5, 0, z, yaw=0)})
    s.node(f"LampR{i + 1}", parent=W, instance=lamp, props={"transform": tr(11.5, 0, z - 10, yaw=180)})
k = 0
for z in range(-20, -126, -11):
    for side in (-1, 1):
        if rng.random() < 0.55:
            k += 1
            s.node(f"Tree{k}", parent=W, instance=tree, props={
                "transform": tr(side * rng.uniform(9.5, 12.5), 0, z + rng.uniform(-3, 3), yaw=rng.uniform(0, 360),
                                scale=rng.uniform(0.8, 1.3))})

wrecks = [(-4.8, -96, 168), (5.6, -68, 22), (-10.0, -48, 95), (9.0, -30, 182), (-5.8, -114, 205), (10.5, -86, 3)]
wreck_boxes = []
for i, (x, z, yaw) in enumerate(wrecks):
    s.node(f"Wreck{i + 1}", parent=W, instance=wreck, props={"transform": tr(x, 0, z, yaw=yaw)})
    wreck_boxes.append((x - 2.4, z - 2.4, 4.8, 4.8))
s.node("Car", parent=W, instance=car, props={"unique_name_in_owner": "true", "transform": tr(6, 0, -122, yaw=180)})

tower_walls = [(-20.4, -130.4, 16.9, 0.8), (3.5, -130.4, 16.9, 0.8), (-20.4, -170.4, 40.8, 0.8),
               (-20.4, -170.4, 0.8, 40.8), (19.6, -170.4, 0.8, 40.8), (-9.5, -142, 4.2, 1.6)]
s.node("Crowd", parent=W, instance=crowd, props={
    "unique_name_in_owner": "true", "capacity": "260",
    "obstacles": "Array[AABB]([" + ", ".join(f"AABB({x:.2f}, -1, {z:.2f}, {w}, 8, {d})"
                                             for x, z, w, d in block_boxes + wreck_boxes + tower_walls) + "])"})
for i, (radius, speed, start) in enumerate(((250.0, 1.5, 60.0), (330.0, 1.1, 250.0))):
    s.node(f"Crawler{i + 1}", "Node3D", parent=W, props={
        "script": crawler_script, "center": "Vector3(0, 0, -90)", "radius": f"{radius}", "speed": f"{speed}",
        "start_degrees": f"{start}", "skin": crawler_skin})
    s.node("Model", parent=W + f"/Crawler{i + 1}", instance=crawler_model)
    s.node("Groan", "AudioStreamPlayer3D", parent=W + f"/Crawler{i + 1}", props={
        "transform": tr(0, 5, 0), "stream": groan, "unit_size": "70.0", "max_distance": "700.0"})

s.node("Mirror", parent=W, instance=mirror)
s.node("Player", parent=W, instance=player, props={"unique_name_in_owner": "true", "transform": tr(0, 0, -2.5)})
s.node("Tether", "Node3D", parent=W, props={
    "unique_name_in_owner": "true", "script": tether, "player_path": 'NodePath("../Player")',
    "anchor_path": 'NodePath("../Mirror/Anchor")', "max_length": "300.0", "reel_speed": "4.0"})
s.node("Director", "Node3D", parent=W, props={
    "unique_name_in_owner": "true", "script": director, "player_path": 'NodePath("../Player")',
    "enabled": "false", "start_count": "0"})

s.node("Wind", "AudioStreamPlayer", props={"unique_name_in_owner": "true", "stream": wind,
                                          "volume_db": "-10.0", "autoplay": "true"})
s.node("HUD", instance=hud)

n = s.write(OUT)
print(f"wrote {os.path.normpath(OUT)}: {n} nodes")
