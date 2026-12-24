"""Generates scenes/yellow/yellow_world.tscn: the Yellow world's layout.

Run:  python tools/levels/gen_yellow_world.py

Godot coordinates (metres). Every floor shares one footprint, x -20..20,
z 0..-40, with the lift shaft at (12, -36) and its doors toward +Z.
  floor 0   (y 0): the washroom with the mirror (north-west corner), offices
  floor 54  (y 30): offices; R. Hale's room in the west with the safe
  floor -110 (y -60): the observation deck, z -26..-40, open to the south
            over the atrium: a void 100 m across whose floor is at y -80
There is no cable in this world; the floors are as close together as the
lift needs them. Hand edits to the .tscn are overwritten.
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from tscn import Scene, tr  # noqa: E402

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "scenes", "yellow", "yellow_world.tscn")
LX, LZ = 12.0, -36.0
Y_DECK, Y_0, Y_54 = -60.0, 0.0, 30.0
ATRIUM = -80.0
rng = random.Random(311)

s = Scene()
W = "View/SubViewport/World"

script = s.ext("Script", "res://scenes/yellow/yellow_world.gd")
post = s.ext("Shader", "res://shaders/ps1_post.gdshader")
carpet = s.ext("Material", "res://materials/yellow_carpet.tres")
wall_m = s.ext("Material", "res://materials/yellow_wall.tres")
ceiling_m = s.ext("Material", "res://materials/yellow_ceiling.tres")
tile = s.ext("Material", "res://materials/yellow_tile.tres")
concrete = s.ext("Material", "res://materials/concrete_wall.tres")
mirror = s.ext("PackedScene", "res://scenes/mirror/mirror.tscn")
player = s.ext("PackedScene", "res://scenes/player/player.tscn")
tether = s.ext("Script", "res://scenes/tether/tether.gd")
hud = s.ext("PackedScene", "res://scenes/ui/hud.tscn")
director = s.ext("Script", "res://scenes/unclean/unclean_director.gd")
crowd = s.ext("PackedScene", "res://scenes/unclean/crowd.tscn")
lift = s.ext("PackedScene", "res://scenes/violet/lift.tscn")
relay = s.ext("Script", "res://scripts/interact/relay.gd")
safe = s.ext("PackedScene", "res://scenes/yellow/safe.tscn")
revolver = s.ext("PackedScene", "res://scenes/pickups/revolver_pickup.tscn")
desk = s.ext("PackedScene", "res://assets/models/office_desk.glb")
partition = s.ext("PackedScene", "res://assets/models/partition.glb")
cabinet = s.ext("PackedScene", "res://assets/models/filing_cabinet.glb")
cooler = s.ext("PackedScene", "res://assets/models/water_cooler.glb")
panel = s.ext("PackedScene", "res://assets/models/ceiling_light.glb")
counter = s.ext("PackedScene", "res://assets/models/sink_counter.glb")
atrium_wall = s.ext("PackedScene", "res://assets/models/atrium_wall.glb")
greeting = s.ext("PackedScene", "res://scenes/yellow/greeting_document.tscn")
diary = s.ext("PackedScene", "res://scenes/yellow/deck_diary_document.tscn")
figure_script = s.ext("Script", "res://scenes/blue/figure.gd")
watcher_model = s.ext("PackedScene", "res://assets/models/watcher.glb")
figure_skin = s.ext("Material", "res://materials/figure_skin.tres")
flicker = s.ext("Script", "res://scripts/fx/flicker.gd")
hum = s.ext("AudioStream", "res://assets/audio/office_hum.wav")
bottle = s.ext("PackedScene", "res://scenes/pickups/bottle_pickup.tscn")
can = s.ext("PackedScene", "res://scenes/pickups/can_pickup.tscn")

s.sub("ShaderMaterial", "post", {
    "shader": post,
    "shader_parameter/color_levels": "32.0",
    "shader_parameter/dither_strength": "1.0",
    "shader_parameter/vignette": "0.5",
    "shader_parameter/grain": "0.06",
    "shader_parameter/chroma_split": "0.0025",
    "shader_parameter/tint": "Vector3(1.08, 1.02, 0.8)",
    "shader_parameter/signal_loss": "0.0",
})
s.sub("Environment", "env", {
    "background_mode": "1",
    "background_color": "Color(0.06, 0.05, 0.03, 1)",
    "ambient_light_source": "2",
    "ambient_light_color": "Color(0.62, 0.56, 0.4, 1)",
    "ambient_light_energy": "0.32",
    "tonemap_mode": "2",
    "fog_enabled": "true",
    "fog_light_color": "Color(0.2, 0.17, 0.1, 1)",
    "fog_density": "0.012",
})
s.sub("NavigationMesh", "navmesh", {"cell_size": "0.25"})
s.sub("BoxShape3D", "mirror_box", {"size": "Vector3(1.2, 2.3, 0.4)"})
s.sub("BoxShape3D", "button", {"size": "Vector3(0.24, 0.13, 0.12)"})

s.node("YellowWorld", "Node", parent=None, props={
    "script": script, "bake_navigation": "false", "view_distance": "260.0",
    "intro_prompt": '"WASD move · SHIFT sprint · F light · E use · no cable here: the mirror is the only way back"'})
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


def csg(parent, name, pos, size, op=0, mat=None):
    props = {"transform": tr(*pos), "size": f"Vector3({size[0]}, {size[1]}, {size[2]})"}
    if op:
        props["operation"] = str(op)
    if mat:
        props["material"] = mat
    s.node(name, "CSGBox3D", parent=parent, props=props)


def office_floor(name, y, z0=0.0, z1=-40.0, south_wall=True):
    """Slab, ceiling, outer walls, a hole for the shaft."""
    p = W + "/" + name
    s.node(name, "CSGCombiner3D", parent=W, props={"use_collision": "true"})
    cz, d = (z0 + z1) / 2, abs(z0 - z1)
    csg(p, "Slab", (0, y - 0.15, cz), (40, 0.3, d), mat=carpet)
    csg(p, "Ceiling", (0, y + 3.35, cz), (40, 0.3, d), mat=ceiling_m)
    walls = [("North", (0, y + 1.6, z1 - 0.1), (40.4, 3.2, 0.2)),
             ("West", (-20.1, y + 1.6, cz), (0.2, 3.2, d)), ("East", (20.1, y + 1.6, cz), (0.2, 3.2, d))]
    if south_wall:
        walls.append(("South", (0, y + 1.6, z0 + 0.1), (40.4, 3.2, 0.2)))
    for wn, pos, size in walls:
        csg(p, wn, pos, size, mat=wall_m)
    csg(p, "Hole", (LX, y + 1.6, LZ), (3.2, 4.0, 3.0), op=2)
    return p


def lights(y, xs, zs, prefix, energy=0.55):
    k = 0
    for x in xs:
        for z in zs:
            k += 1
            s.node(f"{prefix}Panel{k}", parent=W, instance=panel, props={"transform": tr(x, y + 3.17, z)})
            if k % 2 == 1:
                props = {"transform": tr(x, y + 2.9, z), "light_color": "Color(1, 0.93, 0.72, 1)",
                         "light_energy": f"{energy}", "omni_range": "10.0"}
                if rng.random() < 0.3:
                    props.update({"script": flicker, "base_energy": f"{energy}", "dropout_chance": "0.01"})
                s.node(f"{prefix}Light{k}", "OmniLight3D", parent=W, props=props)


def desks(y, prefix, area, skip=lambda x, z: False):
    boxes = []
    k = 0
    for x in range(int(area[0]), int(area[1]) + 1, 4):
        for z in range(int(area[2]), int(area[3]) - 1, -5):
            if skip(x, z):
                continue
            k += 1
            s.node(f"{prefix}Desk{k}", parent=W, instance=desk, props={
                "transform": tr(x, y, z, yaw=(0 if rng.random() < 0.6 else 180) + rng.uniform(-5, 5))})
            boxes.append((x - 0.9, z - 1.1, 1.8, 2.2))
            if rng.random() < 0.5:
                s.node(f"{prefix}Part{k}", parent=W, instance=partition, props={"transform": tr(x, y, z - 2.5)})
                boxes.append((x - 1.0, z - 2.55, 2.0, 0.1))
    return boxes


# --- The shaft and the lift -----------------------------------------------------------------
S = W + "/Shaft"
s.node("Shaft", "CSGCombiner3D", parent=W, props={"use_collision": "true"})
csg(S, "Outer", (LX, (Y_DECK - 1.2 + Y_54 + 4.0) / 2, LZ), (3.2, Y_54 + 4.0 - Y_DECK + 1.2, 3.0), mat=concrete)
csg(S, "Inner", (LX, (Y_DECK - 1.2 + Y_54 + 4.0) / 2, LZ), (2.6, Y_54 + 6.0 - Y_DECK + 1.2, 2.4), op=2, mat=concrete)
for i, y in enumerate((Y_DECK, Y_0, Y_54)):
    csg(S, f"Doorway{i}", (LX, y + 1.2, LZ + 1.35), (1.4, 2.4, 0.6), op=2, mat=concrete)
    csg(S, f"Sill{i}", (LX, y - 0.1, LZ + 1.3), (1.4, 0.2, 0.4), mat=concrete)
s.node("Lift", parent=W, instance=lift, props={
    "unique_name_in_owner": "true", "transform": tr(LX, 0, LZ), "start_stop": "1",
    "stops": f"PackedFloat32Array({Y_DECK}, {Y_0}, {Y_54})", "labels": 'PackedStringArray("-110", "0", "54")',
    "floors": "PackedInt32Array(-110, 0, 54)"})
s.node("Panel", parent=W + "/Lift/Cab", props={"collision_layer": "0"})
for name, label, y in (("Button54", "54", 1.47), ("Button0", "0", 1.3), ("ButtonDeck", "-110", 1.13)):
    s.node(name, "StaticBody3D", parent=W + "/Lift/Cab", props={
        "transform": tr(0.78, y, 0.88), "collision_layer": "16", "collision_mask": "0", "script": relay,
        "target": 'NodePath("../..")', "action": f'&"{label}"'})
    s.node("Shape", "CollisionShape3D", parent=f"{W}/Lift/Cab/{name}", props={"shape": 'SubResource("button")'})
    s.node("Label", "Label3D", parent=f"{W}/Lift/Cab/{name}", props={
        "transform": tr(0, 0, 0.065, yaw=180), "text": f'"{label}"', "pixel_size": "0.0016", "font_size": "40",
        "modulate": "Color(1, 0.85, 0.5, 1)", "outline_size": "0"})

# --- Floor 0: the washroom and the mirror, offices ----------------------------------------------
office_floor("Floor0", Y_0)
F0 = W + "/Floor0"
csg(F0, "WashSouth", (-16, 1.6, -32), (8, 3.2, 0.2), mat=tile)
csg(F0, "WashEast", (-12, 1.6, -36), (0.2, 3.2, 8), mat=tile)
csg(F0, "WashDoor", (-12, 1.1, -33.4), (1, 2.2, 1.1), op=2)
csg(F0, "WashFloor", (-16, 0.01, -36), (7.8, 0.04, 7.8), mat=tile)
s.node("Counter", parent=W, instance=counter, props={"transform": tr(-19.6, 0, -36, yaw=90)})
s.node("Mirror", parent=W, instance=mirror, props={"transform": tr(-16, 0, -39.5, yaw=180)})
s.node("MirrorExit", "StaticBody3D", parent=W, props={
    "unique_name_in_owner": "true", "transform": tr(-16, 1.2, -39.3), "collision_layer": "16",
    "collision_mask": "0", "script": relay})
s.node("Shape", "CollisionShape3D", parent=W + "/MirrorExit", props={"shape": 'SubResource("mirror_box")'})
s.node("WashLight", "OmniLight3D", parent=W, props={
    "transform": tr(-16, 2.9, -36), "light_color": "Color(1, 0.95, 0.8, 1)", "light_energy": "0.6",
    "omni_range": "6.0", "script": flicker, "base_energy": "0.6", "dropout_chance": "0.02"})
s.node("GreetDesk", parent=W, instance=desk, props={"transform": tr(-8, 0, -33)})
s.node("Greeting", parent=W, instance=greeting, props={
    "unique_name_in_owner": "true", "transform": tr(-8.2, 0.76, -33.15)})
desks0 = desks(Y_0, "F0", (-16, 16, -4, -28), skip=lambda x, z: (x <= -12 and z <= -28) or (x >= 8 and z <= -28))
for i, (x, z, yaw) in enumerate(((-19.6, -6, 90), (-19.6, -9, 90), (19.6, -12, -90), (19.6, -15, -90), (-4, -39.6, 0))):
    s.node(f"F0Cabinet{i + 1}", parent=W, instance=cabinet, props={"transform": tr(x, Y_0, z, yaw=yaw)})
s.node("F0Cooler", parent=W, instance=cooler, props={"transform": tr(8.5, Y_0, -33.5)})
lights(Y_0, (-16, -8, 0, 8, 16), (-4, -12, -20, -28), "F0")
s.node("Can1", parent=W, instance=can, props={"transform": tr(-3, 0.76, -18.2)})
s.node("Bottle1", parent=W, instance=bottle, props={"transform": tr(5, 0, -30)})

# --- Floor 54: R. Hale's room and the safe -------------------------------------------------------
office_floor("Floor54", Y_54)
F54 = W + "/Floor54"
csg(F54, "HaleEast", (-10, Y_54 + 1.6, -8), (0.2, 3.2, 12), mat=wall_m)
csg(F54, "HaleSouth", (-15, Y_54 + 1.6, -14), (10, 3.2, 0.2), mat=wall_m)
csg(F54, "HaleDoor", (-10, Y_54 + 1.1, -11.5), (1, 2.2, 1.2), op=2)
s.node("Safe", parent=W, instance=safe, props={"unique_name_in_owner": "true", "transform": tr(-19.65, Y_54 + 0.5, -6, yaw=90)})
s.node("Revolver", parent=W, instance=revolver, props={"transform": tr(-19.7, Y_54 + 0.93, -6, yaw=90)})
s.node("HaleDesk", parent=W, instance=desk, props={"transform": tr(-15, Y_54, -7, yaw=90)})
s.node("HaleCabinet", parent=W, instance=cabinet, props={"transform": tr(-11, Y_54, -2.5, yaw=180)})
s.node("HaleLamp", "OmniLight3D", parent=W, props={
    "transform": tr(-15, Y_54 + 2.6, -7), "light_color": "Color(1, 0.85, 0.6, 1)", "light_energy": "0.6",
    "omni_range": "7.0", "script": flicker, "base_energy": "0.6", "dropout_chance": "0.01"})
desks54 = desks(Y_54, "F54", (-6, 16, -4, -28), skip=lambda x, z: x >= 8 and z <= -28)
lights(Y_54, (-16, -8, 0, 8, 16), (-4, -12, -20, -28), "F54", energy=0.45)

# --- Floor -110: the observation deck over the atrium ---------------------------------------
office_floor("Deck", Y_DECK, z0=-26.0, z1=-40.0, south_wall=False)
D = W + "/Deck"
csg(D, "Railing", (0, Y_DECK + 0.55, -26.1), (40, 1.1, 0.2), mat=wall_m)
s.node("DeckDesk", parent=W, instance=desk, props={"transform": tr(-4, Y_DECK, -29, yaw=180)})
s.node("DeckDiary", parent=W, instance=diary, props={"transform": tr(-3.8, Y_DECK + 0.76, -28.9, yaw=160)})
for i, x in enumerate((-12, 0, 12)):
    s.node(f"DeckLight{i + 1}", "OmniLight3D", parent=W, props={
        "transform": tr(x, Y_DECK + 2.9, -31), "light_color": "Color(1, 0.9, 0.65, 1)", "light_energy": "0.4",
        "omni_range": "9.0"})
s.node("Figure", "Node3D", parent=W, props={
    "transform": tr(17, Y_DECK, -27.5, yaw=90), "script": figure_script, "skin": figure_skin, "vanish_distance": "8.0"})
s.node("Model", parent=W + "/Figure", instance=watcher_model)
# The atrium: three cliffs of windows and a floor far below. Nothing to stand on but the floor.
for name, pos, yaw in (("AtriumSouth", (0, ATRIUM, 74), 180), ("AtriumWest", (-50, ATRIUM, 24), -90),
                       ("AtriumEast", (50, ATRIUM, 24), 90)):
    s.node(name, parent=W, instance=atrium_wall, props={"transform": tr(*pos, yaw=yaw)})
s.node("AtriumFloor", "CSGBox3D", parent=W, props={
    "transform": tr(0, ATRIUM - 0.5, 24), "size": "Vector3(100, 1, 100)", "material": carpet})
for i, (x, z) in enumerate(((-15, -5), (15, -5), (0, 15), (-25, 25), (25, 25), (0, 45))):
    s.node(f"AtriumLight{i + 1}", "OmniLight3D", parent=W, props={
        "transform": tr(x, ATRIUM + 8, z), "light_color": "Color(1, 0.88, 0.6, 1)", "light_energy": "1.6",
        "omni_range": "28.0", "omni_attenuation": "0.5"})

# --- The Unclean -------------------------------------------------------------------------------
def aabbs(boxes, y):
    return "Array[AABB]([" + ", ".join(f"AABB({x:.2f}, {y - 1}, {z:.2f}, {w}, 6, {d})" for x, z, w, d in boxes) + "])"


wash = [(-20.2, -32.2, 8.2, 0.4), (-12.2, -40.2, 0.4, 5.9), (-12.2, -33.0, 0.4, 1.0)]
shaft = [(LX - 1.8, LZ - 1.7, 3.6, 3.5)]
s.node("Crowd", parent=W, instance=crowd, props={
    "unique_name_in_owner": "true", "capacity": "60", "sight_distance": "18.0",
    "obstacles": aabbs(desks0 + wash + shaft, Y_0)})
s.node("CabCrowd", parent=W, instance=crowd, props={"unique_name_in_owner": "true", "capacity": "20"})
s.node("Atrium", parent=W, instance=crowd, props={
    "unique_name_in_owner": "true", "capacity": "320", "sight_distance": "90.0", "los_checks_per_frame": "8"})

s.node("Player", parent=W, instance=player, props={
    "unique_name_in_owner": "true", "transform": tr(-16, 0, -37.6, yaw=180)})
s.node("Tether", "Node3D", parent=W, props={
    "unique_name_in_owner": "true", "script": tether, "player_path": 'NodePath("../Player")',
    "anchor_path": 'NodePath("../Mirror/Anchor")', "enabled": "false"})
s.node("Director", "Node3D", parent=W, props={
    "unique_name_in_owner": "true", "script": director, "player_path": 'NodePath("../Player")',
    "enabled": "false", "start_count": "0"})
s.node("Hum", "AudioStreamPlayer", props={"unique_name_in_owner": "true", "stream": hum,
                                         "volume_db": "-16.0", "autoplay": "true"})
s.node("HUD", instance=hud)

n = s.write(OUT)
print(f"wrote {os.path.normpath(OUT)}: {n} nodes")
