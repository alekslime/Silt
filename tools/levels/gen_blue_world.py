"""Generates scenes/blue/blue_world.tscn: the Blue world's layout.

Run:  python tools/levels/gen_blue_world.py

Layout (Godot coordinates, metres; -Z is "ahead" from the mirror):
  mirror at the origin, subject at (0, 0, -2.5)
  hole: 4 x 4 m centred on (0, 0, -50), 100 m deep (floor at y = -100)
  tunnel: 3 m wide, 3 m high, from the shaft (z = -52) to z = -122
  six doors on alternating sides at z = -60 .. -100, room 3 on the left
  at z = -76; the seventh door at the far end, where the figure stands
Editing the layout here and re-running keeps it consistent. Hand edits to
the .tscn are overwritten.
"""
import math
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "scenes", "blue", "blue_world.tscn")

ext = []          # (type, path)
subs = []         # raw sub_resource blocks
nodes = []        # raw node blocks


def ext_res(kind, path):
    for i, (k, p) in enumerate(ext):
        if p == path:
            return f'ExtResource("{i + 1}")'
    ext.append((kind, path))
    return f'ExtResource("{len(ext)}")'


def tr(x=0.0, y=0.0, z=0.0, yaw=0.0, pitch=0.0, roll=0.0, scale=1.0):
    """Transform3D text (rows of the basis, then origin). yaw about Y, then pitch about X."""
    cy, sy = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    cp, sp = math.cos(math.radians(pitch)), math.sin(math.radians(pitch))
    cr, sr = math.cos(math.radians(roll)), math.sin(math.radians(roll))
    ry = [[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]
    rx = [[1, 0, 0], [0, cp, -sp], [0, sp, cp]]
    rz = [[cr, -sr, 0], [sr, cr, 0], [0, 0, 1]]

    def mul(a, b):
        return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
    m = mul(mul(ry, rx), rz)
    vals = [m[i][j] * scale for i in range(3) for j in range(3)] + [x, y, z]
    return "Transform3D(" + ", ".join(f"{v:.6g}" if abs(v) > 1e-9 else "0" for v in vals) + ")"


def node(name, kind=None, parent=".", instance=None, props=None):
    head = f'[node name="{name}"'
    if kind:
        head += f' type="{kind}"'
    if parent is not None:
        head += f' parent="{parent}"'
    if instance:
        head += f" instance={instance}"
    head += "]"
    body = "".join(f"{k} = {v}\n" for k, v in (props or {}).items())
    nodes.append(head + "\n" + body)


def sub(kind, sid, props):
    body = "".join(f"{k} = {v}\n" for k, v in props.items())
    subs.append(f'[sub_resource type="{kind}" id="{sid}"]\n{body}')


W = "View/SubViewport/World"
NAV = W + "/Navigation"
UG = NAV + "/Underground"

# --- Resources --------------------------------------------------------------
script = ext_res("Script", "res://scenes/blue/blue_world.gd")
post = ext_res("Shader", "res://shaders/ps1_post.gdshader")
wall = ext_res("Material", "res://materials/concrete_wall.tres")
floor_mat = ext_res("Material", "res://materials/concrete_floor.tres")
mirror = ext_res("PackedScene", "res://scenes/mirror/mirror.tscn")
player = ext_res("PackedScene", "res://scenes/player/player.tscn")
tether = ext_res("Script", "res://scenes/tether/tether.gd")
hud = ext_res("PackedScene", "res://scenes/ui/hud.tscn")
director = ext_res("Script", "res://scenes/unclean/unclean_director.gd")
plain = ext_res("PackedScene", "res://assets/models/blue_plain.glb")
door = ext_res("PackedScene", "res://scenes/props/door.tscn")
shaft_zone = ext_res("Script", "res://scenes/shaft/shaft_zone.gd")
figure_script = ext_res("Script", "res://scenes/blue/figure.gd")
watcher_model = ext_res("PackedScene", "res://assets/models/watcher.glb")
figure_skin = ext_res("Material", "res://materials/figure_skin.tres")
crawler_script = ext_res("Script", "res://scenes/blue/crawler.gd")
crawler_model = ext_res("PackedScene", "res://assets/models/crawler.glb")
crawler_skin = ext_res("Material", "res://materials/crawler_skin.tres")
groan = ext_res("AudioStream", "res://assets/audio/groan.wav")
screech = ext_res("AudioStream", "res://assets/audio/screech.wav")
wind = ext_res("AudioStream", "res://assets/audio/wind_loop.wav")
hum = ext_res("AudioStream", "res://assets/audio/hum_loop.wav")
flicker = ext_res("Script", "res://scripts/fx/flicker.gd")
cot = ext_res("PackedScene", "res://assets/models/cot.glb")
cereal = ext_res("PackedScene", "res://assets/models/cereal_box.glb")
water = ext_res("PackedScene", "res://assets/models/water_bottle.glb")
clipping = ext_res("PackedScene", "res://scenes/blue/clipping_document.tscn")
knife = ext_res("PackedScene", "res://scenes/pickups/knife_pickup.tscn")
bottle = ext_res("PackedScene", "res://scenes/pickups/bottle_pickup.tscn")
can = ext_res("PackedScene", "res://scenes/pickups/can_pickup.tscn")
locker = ext_res("PackedScene", "res://scenes/hiding/locker.tscn")

sub("ShaderMaterial", "post", {
    "shader": post,
    "shader_parameter/color_levels": "32.0",
    "shader_parameter/dither_strength": "1.0",
    "shader_parameter/vignette": "0.5",
    "shader_parameter/grain": "0.06",
    "shader_parameter/chroma_split": "0.0025",
    "shader_parameter/tint": "Vector3(0.8, 0.92, 1.18)",
    "shader_parameter/signal_loss": "0.0",
})
sub("ProceduralSkyMaterial", "sky_mat", {
    "sky_top_color": "Color(0.03, 0.05, 0.1, 1)",
    "sky_horizon_color": "Color(0.1, 0.14, 0.22, 1)",
    "ground_bottom_color": "Color(0.02, 0.03, 0.05, 1)",
    "ground_horizon_color": "Color(0.1, 0.14, 0.22, 1)",
    "sun_angle_max": "0.0",
})
sub("Sky", "sky", {"sky_material": 'SubResource("sky_mat")'})
sub("Environment", "env", {
    "background_mode": "2",
    "sky": 'SubResource("sky")',
    "ambient_light_source": "2",
    "ambient_light_color": "Color(0.3, 0.38, 0.55, 1)",
    "ambient_light_energy": "0.4",
    "tonemap_mode": "2",
    "fog_enabled": "true",
    "fog_light_color": "Color(0.09, 0.12, 0.19, 1)",
    "fog_density": "0.009",
    "fog_sky_affect": "0.6",
    "volumetric_fog_enabled": "true",
    "volumetric_fog_density": "0.01",
    "volumetric_fog_albedo": "Color(0.75, 0.8, 0.9, 1)",
    "volumetric_fog_length": "48.0",
})
sub("NavigationMesh", "navmesh", {
    "geometry_parsed_geometry_type": "1",
    "cell_size": "0.25",
    "cell_height": "0.25",
    "agent_height": "1.75",
    "agent_radius": "0.5",
    "agent_max_climb": "0.25",
    "agent_max_slope": "40.0",
    "filter_baking_aabb": "AABB(-60, -102, -140, 120, 112, 200)",
})
sub("BoxShape3D", "shaft_shape", {"size": "Vector3(3.9, 100.4, 3.9)"})

# --- Scene tree ----------------------------------------------------------------
node("BlueWorld", "Node", parent=None, props={"script": script, "view_distance": "600.0",
     "intro_prompt": '"WASD move · SHIFT sprint · F light · RMB throw · hold R to reel in"'})
node("View", "SubViewportContainer", props={
    "texture_filter": "1", "material": 'SubResource("post")', "anchors_preset": "15",
    "anchor_right": "1.0", "anchor_bottom": "1.0", "grow_horizontal": "2", "grow_vertical": "2",
    "mouse_filter": "2", "stretch": "true", "stretch_shrink": "3"})
node("SubViewport", "SubViewport", parent="View", props={
    "handle_input_locally": "false", "audio_listener_enable_3d": "true",
    "size": "Vector2i(426, 240)", "render_target_update_mode": "4"})
node("World", "Node3D", parent="View/SubViewport")
node("WorldEnvironment", "WorldEnvironment", parent=W, props={"environment": 'SubResource("env")'})
node("Moon", "DirectionalLight3D", parent=W, props={
    "transform": tr(yaw=150, pitch=-35), "light_color": "Color(0.55, 0.65, 0.9, 1)",
    "light_energy": "0.35", "light_volumetric_fog_energy": "0.2"})

node("Navigation", "NavigationRegion3D", parent=W, props={
    "unique_name_in_owner": "true", "navigation_mesh": 'SubResource("navmesh")'})
node("Plain", parent=NAV, instance=plain, props={"unique_name_in_owner": "true"})

# Underground: one solid block with the shaft, tunnel and rooms cut out of it.
node("Underground", "CSGCombiner3D", parent=NAV, props={"use_collision": "true"})
node("Block", "CSGBox3D", parent=UG, props={
    "transform": tr(0, -53.5, -85), "size": "Vector3(16, 95, 82)", "material": wall})
node("Collar", "CSGBox3D", parent=UG, props={
    "transform": tr(0, -3.025, -50), "size": "Vector3(6, 5.95, 6)", "material": wall})


def cut(name, center, size, mat=wall):
    node(name, "CSGBox3D", parent=UG, props={
        "transform": tr(*center), "operation": "2", "size": f"Vector3({size[0]}, {size[1]}, {size[2]})",
        "material": mat})


cut("Shaft", (0, -47.5, -50), (4, 105, 4))
cut("Corridor", (0, -98.5, -87), (3, 3, 70.4))

DOORS = [  # number, z, side (-1 left / +1 right), locked
    (1, -60, -1, False), (2, -68, 1, False), (3, -76, -1, False),
    (4, -84, 1, False), (5, -92, -1, True), (6, -100, 1, False),
]
for num, z, side, locked in DOORS:
    cut(f"Room{num}", (side * 3.9, -98.5, z), (4, 3, 4))
    cut(f"Doorway{num}", (side * 1.7, -98.95, z), (0.5, 2.1, 1.0))
cut("Alcove7", (0, -98.95, -122.3), (1.0, 2.1, 0.3))

# Shaft volume (rappelling) and its exit onto the rim, on the mirror side.
node("ShaftZone", "Area3D", parent=W, props={"transform": tr(0, -50, -50), "script": shaft_zone})
node("Collision", "CollisionShape3D", parent=W + "/ShaftZone", props={"shape": 'SubResource("shaft_shape")'})
node("Exit", "Marker3D", parent=W + "/ShaftZone", props={"transform": tr(0, 50, 3.3)})

# Doors. Their local +Z points into the room: they swing inward.
for num, z, side, locked in DOORS:
    node(f"Door{num}", parent=W, instance=door, props={
        "transform": tr(side * 1.7, -100, z, yaw=90 * side), "locked": "true" if locked else "false",
        "number": str(num)})
node("Door7", parent=W, instance=door, props={
    "transform": tr(0, -100, -122.2, yaw=180), "locked": "true", "number": "7"})

# The figure before the seventh door, faintly lit red.
node("Figure", "Node3D", parent=W, props={
    "unique_name_in_owner": "true", "transform": tr(0, -100, -120.9, yaw=180),
    "script": figure_script, "skin": figure_skin})
node("Model", parent=W + "/Figure", instance=watcher_model)
node("DoorLight", "OmniLight3D", parent=W, props={
    "transform": tr(0, -97.6, -120.6), "light_color": "Color(0.8, 0.2, 0.15, 1)",
    "light_energy": "0.6", "omni_range": "5.0"})

# Lights: a pale glow from the hole, a dim one at its bottom, two failing lamps.
node("HoleGlow", "OmniLight3D", parent=W, props={
    "transform": tr(0, -7, -50), "light_color": "Color(0.7, 0.8, 1, 1)", "light_energy": "0.6",
    "omni_range": "9.0"})
node("ShaftBottomLight", "OmniLight3D", parent=W, props={
    "transform": tr(0, -97.5, -50), "light_color": "Color(0.6, 0.7, 1, 1)", "light_energy": "0.5",
    "omni_range": "7.0"})
for i, z in enumerate((-66, -104)):
    node(f"Lamp{i + 1}", "OmniLight3D", parent=W, props={
        "transform": tr(0, -97.3, z), "light_color": "Color(0.75, 0.85, 1, 1)", "light_energy": "0.5",
        "omni_range": "6.0", "script": flicker, "base_energy": "0.5"})

# Room 3: the cot, cereal, water bottles, the clipping and the knife.
R3 = (-3.9, -100, -76)
node("Cot", parent=W, instance=cot, props={"transform": tr(R3[0] - 0.9, R3[1], R3[2] + 0.2)})
for i, (dx, dz, yaw) in enumerate(((0.9, -1.5, 10), (1.15, -1.55, -20), (1.5, -1.6, 75))):
    node(f"Cereal{i + 1}", parent=W, instance=cereal, props={
        "transform": tr(R3[0] + dx, R3[1], R3[2] + dz, yaw=yaw)})
for i, (dx, dz, yaw) in enumerate(((0.3, 1.4, 30), (0.6, 1.6, 100), (1.3, 1.2, -60))):
    node(f"Water{i + 1}", parent=W, instance=water, props={
        "transform": tr(R3[0] + dx, R3[1] + 0.035, R3[2] + dz, yaw=yaw, pitch=90)})
node("Clipping", parent=W, instance=clipping, props={
    "transform": tr(R3[0] - 0.9, R3[1] + 0.49, R3[2] + 0.1, yaw=15)})
node("KnifePickup", parent=W, instance=knife, props={
    "transform": tr(R3[0] + 1.1, R3[1], R3[2] - 0.4, yaw=40)})

# Things to throw and places to hide.
for name, scene, pos in [
    ("Bottle1", bottle, (-4.5, -100, -60.8)), ("Can1", can, (-3.2, -100, -59.1)),
    ("Can2", can, (4.4, -100, -67.0)), ("Bottle2", bottle, (3.0, -100, -84.9)),
    ("Can3", can, (0.9, -100, -112.0)), ("Bottle3", bottle, (-1.1, -100, -55.0)),
]:
    node(name, parent=W, instance=scene, props={"transform": tr(*pos)})
node("Locker2", parent=NAV, instance=locker, props={"transform": tr(5.55, -100, -68, yaw=90)})
node("Locker6", parent=NAV, instance=locker, props={"transform": tr(5.55, -100, -100, yaw=90)})

# The crawler, far out on the plain.
node("Crawler", "Node3D", parent=W, props={
    "unique_name_in_owner": "true", "script": crawler_script, "skin": crawler_skin})
node("Model", parent=W + "/Crawler", instance=crawler_model)
node("Groan", "AudioStreamPlayer3D", parent=W + "/Crawler", props={
    "transform": tr(0, 5, 0), "stream": groan, "unit_size": "80.0", "max_distance": "600.0",
    "volume_db": "4.0"})

node("Mirror", parent=W, instance=mirror)
node("Player", parent=W, instance=player, props={
    "unique_name_in_owner": "true", "transform": tr(0, 0, -2.5)})
node("Tether", "Node3D", parent=W, props={
    "unique_name_in_owner": "true", "script": tether, "player_path": 'NodePath("../Player")',
    "anchor_path": 'NodePath("../Mirror/Anchor")', "max_length": "300.0", "reel_speed": "4.0"})
node("Director", "Node3D", parent=W, props={
    "unique_name_in_owner": "true", "script": director, "player_path": 'NodePath("../Player")',
    "start_count": "0", "spawn_interval": "45.0", "max_watchers": "37"})

# Sound.
node("Screech", "AudioStreamPlayer", props={"unique_name_in_owner": "true", "stream": screech,
                                             "volume_db": "-4.0"})
node("Wind", "AudioStreamPlayer", props={"unique_name_in_owner": "true", "stream": wind,
                                          "volume_db": "-6.0", "autoplay": "true"})
node("Hum", "AudioStreamPlayer", props={"unique_name_in_owner": "true", "stream": hum,
                                         "volume_db": "-80.0", "autoplay": "true"})
node("HUD", instance=hud)

# --- Write -----------------------------------------------------------------------
out = ["[gd_scene format=3]\n"]
for i, (k, p) in enumerate(ext):
    out.append(f'[ext_resource type="{k}" path="{p}" id="{i + 1}"]')
out.append("")
out.extend(subs)
out.extend(nodes)
text = "\n".join(out[:1]) + "\n" + "\n".join(out[1:])
with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    f.write(text)
print(f"wrote {os.path.normpath(OUT)}: {len(nodes)} nodes")
