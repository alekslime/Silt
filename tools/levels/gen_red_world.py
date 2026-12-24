"""Generates scenes/red/red_world.tscn: the Red world's layout, the finale.

Run:  python tools/levels/gen_red_world.py

Godot coordinates (metres). The mirror stands at the origin in a machine
room (x -5..5, z 3..-8); a corridor of machines and pipes (x -2.5..2.5)
runs to z -52, where it opens into the chamber: a stone cylinder of radius
40 centred on (0, 0, -92), 120 m tall and open into the dark above. The
pillar (radius 5) stands in the middle and turns. The terminal is at
(0, 0, -85), facing the doorway. The rings of the Unclean are placed by
red_world.gd. Hand edits to the .tscn are overwritten.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from tscn import Scene, tr  # noqa: E402

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "scenes", "red", "red_world.tscn")
CX, CZ = 0.0, -92.0
R = 40.0

s = Scene()
W = "View/SubViewport/World"

script = s.ext("Script", "res://scenes/red/red_world.gd")
post = s.ext("Shader", "res://shaders/ps1_post.gdshader")
stone = s.ext("Material", "res://materials/red_stone.tres")
floor_m = s.ext("Material", "res://materials/red_floor.tres")
metal = s.ext("Material", "res://materials/red_metal.tres")
mirror = s.ext("PackedScene", "res://scenes/mirror/mirror.tscn")
player = s.ext("PackedScene", "res://scenes/player/player.tscn")
tether = s.ext("Script", "res://scenes/tether/tether.gd")
hud = s.ext("PackedScene", "res://scenes/ui/hud.tscn")
director = s.ext("Script", "res://scenes/unclean/unclean_director.gd")
crowd = s.ext("PackedScene", "res://scenes/unclean/crowd.tscn")
relay = s.ext("Script", "res://scripts/interact/relay.gd")
gate_script = s.ext("Script", "res://scenes/red/gate.gd")
agent_script = s.ext("Script", "res://scenes/red/agent_body.gd")
disc_wall = s.ext("Script", "res://scenes/red/disc_wall.gd")
pillar = s.ext("PackedScene", "res://assets/models/gate_pillar.glb")
console = s.ext("PackedScene", "res://assets/models/gate_console.glb")
machine = s.ext("PackedScene", "res://assets/models/machine_block.glb")
pipes = s.ext("PackedScene", "res://assets/models/pipe_run.glb")
desk = s.ext("PackedScene", "res://assets/models/office_desk.glb")
watcher_model = s.ext("PackedScene", "res://assets/models/watcher.glb")
figure_skin = s.ext("Material", "res://materials/figure_skin.tres")
report = s.ext("PackedScene", "res://scenes/red/agent_report_document.tscn")
flicker = s.ext("Script", "res://scripts/fx/flicker.gd")
grind = s.ext("AudioStream", "res://assets/audio/pillar_grind.wav")
drone = s.ext("AudioStream", "res://assets/audio/gate_drone.wav")
beep = s.ext("AudioStream", "res://assets/audio/terminal_beep.wav")
boom = s.ext("AudioStream", "res://assets/audio/seal_boom.wav")
sigh = s.ext("AudioStream", "res://assets/audio/sigh.wav")
hum = s.ext("AudioStream", "res://assets/audio/hum_loop.wav")

s.sub("ShaderMaterial", "post", {
    "shader": post,
    "shader_parameter/color_levels": "32.0",
    "shader_parameter/dither_strength": "1.0",
    "shader_parameter/vignette": "0.6",
    "shader_parameter/grain": "0.07",
    "shader_parameter/chroma_split": "0.003",
    "shader_parameter/tint": "Vector3(1.15, 0.82, 0.78)",
    "shader_parameter/signal_loss": "0.0",
})
s.sub("Environment", "env", {
    "background_mode": "1",
    "background_color": "Color(0.02, 0.0, 0.0, 1)",
    "ambient_light_source": "2",
    "ambient_light_color": "Color(0.6, 0.22, 0.16, 1)",
    "ambient_light_energy": "0.3",
    "tonemap_mode": "2",
    "fog_enabled": "true",
    "fog_light_color": "Color(0.18, 0.03, 0.02, 1)",
    "fog_density": "0.014",
    "fog_height": "30.0",
    "fog_height_density": "0.02",
})
s.sub("NavigationMesh", "navmesh", {"cell_size": "0.25"})
s.sub("CylinderShape3D", "pillar_col", {"radius": "5.05", "height": "160.0"})
s.sub("CapsuleShape3D", "agent_col", {"radius": "0.32", "height": "1.9"})
s.sub("BoxShape3D", "socket", {"size": "Vector3(0.4, 0.4, 0.3)"})
s.sub("CylinderMesh", "socket_mesh", {"top_radius": "0.12", "bottom_radius": "0.12", "height": "0.04",
                                     "radial_segments": "12", "rings": "1"})
s.sub("StandardMaterial3D", "socket_mat", {"albedo_color": "Color(0.03, 0.0, 0.0, 1)", "roughness": "0.4"})
s.sub("BoxShape3D", "screen", {"size": "Vector3(0.44, 0.34, 0.08)"})
s.sub("BoxShape3D", "key", {"size": "Vector3(0.18, 0.1, 0.16)"})

s.node("RedWorld", "Node", parent=None, props={
    "script": script, "bake_navigation": "false", "view_distance": "220.0",
    "intro_prompt": '"WASD move · SHIFT sprint · F light · E use · Q switch weapon · hold R to reel in"'})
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


def csg_box(parent, name, pos, size, op=0, mat=None):
    props = {"transform": tr(*pos), "size": f"Vector3({size[0]}, {size[1]}, {size[2]})"}
    if op:
        props["operation"] = str(op)
    if mat:
        props["material"] = mat
    s.node(name, "CSGBox3D", parent=parent, props=props)


# --- The machine room and the corridor --------------------------------------------------------
M = W + "/MachineRoom"
s.node("MachineRoom", "CSGCombiner3D", parent=W, props={"use_collision": "true"})
csg_box(M, "Solid", (0, 2.75, -24.0), (12, 6.5, 56.0), mat=metal)
csg_box(M, "Room", (0, 2.5, -2.5), (10, 5, 11), op=2, mat=metal)
csg_box(M, "Corridor", (0, 2.25, -30.5), (5, 4.5, 45.0), op=2, mat=metal)
csg_box(M, "Floor", (0, 0.01, -24.5), (11.8, 0.02, 55), mat=floor_m)

for i, (x, z, yaw) in enumerate(((-3.9, 1.5, 90), (3.9, 1.5, -90), (-3.9, -5.0, 90), (3.9, -5.0, -90),
                                 (-1.95, -13, 90), (1.95, -18, -90), (-1.95, -23, 90), (1.95, -36, -90),
                                 (-1.95, -41, 90), (1.95, -46, -90))):
    s.node(f"Machine{i + 1}", parent=W, instance=machine, props={"transform": tr(x, 0, z, yaw=yaw)})
s.node("ReportDesk", parent=W, instance=desk, props={"transform": tr(1.7, 0, -29.5, yaw=-90)})
s.node("AgentReport", parent=W, instance=report, props={"transform": tr(1.6, 0.76, -29.6, yaw=-80)})
for i, z in enumerate(range(-10, -54, -8)):
    for side, x in (("L", -1.4), ("R", 1.4)):
        s.node(f"Pipes{side}{i + 1}", parent=W, instance=pipes, props={"transform": tr(x, 4.05, z, yaw=90)})
for i, z in enumerate((-1.0, -10.0, -19.0, -28.0, -37.0, -46.0)):
    props = {"transform": tr(0, 3.6 if z < -8 else 4.2, z), "light_color": "Color(1, 0.3, 0.15, 1)",
             "light_energy": "0.9", "omni_range": "8.0"}
    if i in (2, 4):
        props.update({"script": flicker, "base_energy": "0.9", "dropout_chance": "0.03"})
    s.node(f"CorridorLight{i + 1}", "OmniLight3D", parent=W, props=props)
s.node("MachineHum", "AudioStreamPlayer3D", parent=W, props={
    "transform": tr(0, 2, -20), "stream": hum, "volume_db": "-6.0", "autoplay": "true", "max_distance": "40.0"})

# --- The chamber ----------------------------------------------------------------------------------
C = W + "/Chamber"
s.node("Chamber", "CSGCombiner3D", parent=W, props={"use_collision": "true", "transform": tr(CX, 0, CZ)})

s.node("Wall", "CSGCylinder3D", parent=C, props={
    "transform": tr(0, 60, 0), "radius": f"{R + 0.6}", "height": "120.0", "sides": "48", "material": stone})
s.node("Hollow", "CSGCylinder3D", parent=C, props={
    "transform": tr(0, 60, 0), "radius": f"{R}", "height": "122.0", "sides": "48", "operation": "2",
    "material": stone})
s.node("ChamberFloor", "CSGCylinder3D", parent=W, props={
    "transform": tr(CX, -0.5, CZ), "radius": f"{R + 1}", "height": "1.0", "sides": "48", "material": floor_m,
    "use_collision": "true"})
csg_box(C, "Doorway", (0, 2.25, R), (5, 4.5, 3.0), op=2, mat=stone)
s.node("DiscWall", "MultiMeshInstance3D", parent=W, props={
    "transform": tr(CX, 0, CZ), "script": disc_wall, "radius": f"{R - 0.15}", "gap_angle": "0.11",
    "gap_height": "6.5"})

# The gate.
G = W + "/Gate"
s.node("Gate", "Node3D", parent=W, props={
    "unique_name_in_owner": "true", "transform": tr(CX, 0, CZ), "script": gate_script, "skin": figure_skin})
s.node("Spin", "Node3D", parent=G)
s.node("Pillar", parent=G + "/Spin", instance=pillar)
s.node("Agent", "Node3D", parent=G + "/Spin", props={"transform": tr(0, 0, 5.1, yaw=180)})
s.node("Model", parent=G + "/Spin/Agent", instance=watcher_model)
s.node("Sigh", "AudioStreamPlayer3D", parent=G + "/Spin/Agent", props={
    "transform": tr(0, 1.6, 0), "stream": sigh, "volume_db": "4.0"})
s.node("AgentBody", "StaticBody3D", parent=G + "/Spin", props={
    "unique_name_in_owner": "true", "transform": tr(0, 0.95, 5.12), "collision_layer": "4",
    "collision_mask": "0", "script": agent_script})
s.node("Shape", "CollisionShape3D", parent=G + "/Spin/AgentBody", props={"shape": 'SubResource("agent_col")'})
s.node("Socket", "StaticBody3D", parent=G + "/Spin", props={
    "transform": tr(0, 1.35, 5.38), "collision_layer": "16", "collision_mask": "0", "script": relay,
    "action": '&"socket"'})
s.node("Shape", "CollisionShape3D", parent=G + "/Spin/Socket", props={"shape": 'SubResource("socket")'})
s.node("Hollow", "MeshInstance3D", parent=G + "/Spin", props={
    "transform": tr(0, 1.35, 5.33, pitch=90), "mesh": 'SubResource("socket_mesh")',
    "material_override": 'SubResource("socket_mat")'})
s.node("Collision", "StaticBody3D", parent=G)
s.node("Shape", "CollisionShape3D", parent=G + "/Collision", props={
    "transform": tr(0, 80, 0), "shape": 'SubResource("pillar_col")'})
s.node("Grind", "AudioStreamPlayer3D", parent=G, props={
    "transform": tr(0, 3, 0), "stream": grind, "autoplay": "true", "unit_size": "18.0", "max_distance": "140.0"})
s.node("Boom", "AudioStreamPlayer3D", parent=G, props={
    "transform": tr(0, 3, 5), "stream": boom, "volume_db": "6.0", "unit_size": "30.0", "max_distance": "200.0"})

# The terminal.
T = W + "/Console"
s.node("Console", "Node3D", parent=W, props={"transform": tr(CX, 0, CZ + 7.0)})
s.node("Model", parent=T, instance=console)
s.node("Screen", "Label3D", parent=T, props={
    "unique_name_in_owner": "true", "transform": tr(0, 1.42, 0.118), "pixel_size": "0.0011",
    "font_size": "40", "outline_size": "0", "modulate": "Color(1, 0.42, 0.25, 1)",
    "text": '"FAITHFUL OS"'})
s.node("ScreenRelay", "StaticBody3D", parent=T, props={
    "transform": tr(0, 1.42, 0.12), "collision_layer": "16", "collision_mask": "0", "script": relay,
    "action": '&"screen"'})
s.node("Shape", "CollisionShape3D", parent=T + "/ScreenRelay", props={"shape": 'SubResource("screen")'})
for x, action, label in ((-0.25, "seal", "SEAL"), (0.0, "return", "RETURN"), (0.25, "release", "RELEASE")):
    name = "Key" + label.capitalize()
    s.node(name, "StaticBody3D", parent=T, props={
        "transform": tr(x, 1.13, 0.22), "collision_layer": "16", "collision_mask": "0", "script": relay,
        "action": f'&"{action}"'})
    s.node("Shape", "CollisionShape3D", parent=f"{T}/{name}", props={"shape": 'SubResource("key")'})
    s.node("Label", "Label3D", parent=f"{T}/{name}", props={
        "transform": tr(0, 0.04, 0.0, pitch=-78), "text": f'"{label}"', "pixel_size": "0.0009",
        "font_size": "36", "outline_size": "0", "modulate": "Color(0.2, 0.06, 0.04, 1)"})
s.node("Beep", "AudioStreamPlayer3D", parent=T, props={
    "unique_name_in_owner": "true", "transform": tr(0, 1.4, 0), "stream": beep})
s.node("ConsoleLight", "OmniLight3D", parent=W, props={
    "transform": tr(CX, 3.2, CZ + 8.5), "light_color": "Color(1, 0.45, 0.3, 1)", "light_energy": "0.9",
    "omni_range": "7.0"})

# Light: a few great red lamps high on the wall, and the pillar's foot lit from below.
for k in range(6):
    a = 2 * math.pi * k / 6 + 0.5
    s.node(f"ChamberLight{k + 1}", "OmniLight3D", parent=W, props={
        "transform": tr(CX + math.sin(a) * 30, 16, CZ + math.cos(a) * 30), "light_color": "Color(1, 0.22, 0.12, 1)",
        "light_energy": "2.2", "omni_range": "42.0", "omni_attenuation": "0.7"})
for k in range(4):
    a = 2 * math.pi * k / 4 + math.pi / 4
    s.node(f"PillarLight{k + 1}", "OmniLight3D", parent=W, props={
        "transform": tr(CX + math.sin(a) * 7.5, 0.6, CZ + math.cos(a) * 7.5), "light_color": "Color(1, 0.3, 0.15, 1)",
        "light_energy": "1.4", "omni_range": "9.0"})

# The rings. red_world.gd fills them.
for i in range(11):
    s.node(f"Ring{i + 1}", parent=W, instance=crowd, props={
        "unique_name_in_owner": "true", "capacity": "200", "los_checks_per_frame": "4",
        "sight_distance": "40.0", "face_point": f"Vector3({CX}, 0, {CZ})"})

s.node("Mirror", parent=W, instance=mirror)
s.node("Player", parent=W, instance=player, props={"unique_name_in_owner": "true", "transform": tr(0, 0, -2.5)})
s.node("Tether", "Node3D", parent=W, props={
    "unique_name_in_owner": "true", "script": tether, "player_path": 'NodePath("../Player")',
    "anchor_path": 'NodePath("../Mirror/Anchor")'})
s.node("Director", "Node3D", parent=W, props={
    "unique_name_in_owner": "true", "script": director, "player_path": 'NodePath("../Player")',
    "enabled": "false", "start_count": "0"})
s.node("Drone", "AudioStreamPlayer", props={"stream": drone, "volume_db": "-14.0", "autoplay": "true"})
s.node("HUD", instance=hud)

n = s.write(OUT)
print(f"wrote {os.path.normpath(OUT)}: {n} nodes")
