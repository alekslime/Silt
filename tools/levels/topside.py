"""The topside every descent shares: the sinkhole, the fence round it, the
winch, the catwalk out over the hole, floodlights, the camp, and the dark
town behind. Used by the descent generators (gen_throat.py, ...).

The hole is centred on the origin; its throat (radius 2.2 m) starts at y -9.
The winch pulley hangs at (0, 5.9, 0): the rope's anchor. The catwalk runs
out from the gate at z 11 to its end at z 1.2 (deck at y 0.5); stepping off
the end drops into the shaft. The subject starts by the truck.
"""
import math
import random

from tscn import tr

PULLEY = (0, 5.9, 0)
CATWALK_Y = 0.5
FENCE_R = 11.0
START = (6.0, 0.0, 24.0, 14.0)  # x, y, z, yaw: by the truck, facing the hole


def add_topside(s, W, shaft_depth):
    """Adds the topside to scene `s` under node path `W`. `shaft_depth`: the
    shaft zone runs from the catwalk down to this (negative) y."""
    rng = random.Random(1983)
    sinkhole = s.ext("PackedScene", "res://assets/models/sinkhole.glb")
    fence = s.ext("PackedScene", "res://assets/models/fence_panel.glb")
    flood = s.ext("PackedScene", "res://assets/models/floodlight.glb")
    rig = s.ext("PackedScene", "res://assets/models/winch_rig.glb")
    pickup = s.ext("PackedScene", "res://assets/models/pickup.glb")
    table = s.ext("PackedScene", "res://assets/models/camp_table.glb")
    board = s.ext("PackedScene", "res://assets/models/photo_board.glb")
    headframe = s.ext("PackedScene", "res://assets/models/headframe.glb")
    cottage = s.ext("PackedScene", "res://assets/models/cottage.glb")
    timber = s.ext("Material", "res://materials/timber.tres")
    relay = s.ext("Script", "res://scripts/interact/relay.gd")
    shaft_zone = s.ext("Script", "res://scenes/shaft/shaft_zone.gd")
    generator = s.ext("AudioStream", "res://assets/audio/generator_loop.wav")
    wind = s.ext("AudioStream", "res://assets/audio/wind_loop.wav")
    winch = s.ext("AudioStream", "res://assets/audio/winch_loop.wav")
    creak = s.ext("AudioStream", "res://assets/audio/rope_creak.wav")
    clip = s.ext("AudioStream", "res://assets/audio/harness_clip.wav")
    team = s.ext("PackedScene", "res://scenes/descent/team_board_document.tscn")
    flare_box = s.ext("PackedScene", "res://scenes/pickups/flare_box_pickup.tscn")
    knife = s.ext("PackedScene", "res://scenes/pickups/line_knife_pickup.tscn")

    s.sub("BoxShape3D", "clip_box", {"size": "Vector3(1.5, 1.3, 1.2)"})
    s.sub("BoxShape3D", "gate_box", {"size": "Vector3(3.6, 2.2, 0.3)"})
    s.sub("BoxShape3D", "shaft_box", {"size": f"Vector3(3.6, {abs(shaft_depth) + 6}, 3.6)"})

    s.node("Sinkhole", parent=W, instance=sinkhole)

    # The fence: a ring of panels, the gate where the catwalk crosses it (+Z).
    n = 20
    for k in range(n):
        a = 2 * math.pi * k / n
        if k == 5:
            continue  # The gate (a = 90 degrees from +X is +Z).
        x, z = math.cos(a) * FENCE_R, math.sin(a) * FENCE_R
        yaw = -math.degrees(a) + 90 + rng.uniform(-3, 3)
        s.node(f"Fence{k + 1}", parent=W, instance=fence, props={"transform": tr(x, 0.1, z, yaw=yaw, roll=rng.uniform(-2, 2))})
    a = 2 * math.pi * 5 / n
    gx, gz = math.cos(a) * FENCE_R, math.sin(a) * FENCE_R
    # The gate swings on a hinge at its left end.
    s.node("Gate", "Node3D", parent=W, props={"unique_name_in_owner": "true", "transform": tr(gx - 1.75, 0.1, gz)})
    s.node("Panel", parent=W + "/Gate", instance=fence, props={"transform": tr(1.75, 0, 0)})
    s.node("GateBody", "StaticBody3D", parent=W)
    s.node("GateBlock", "CollisionShape3D", parent=W + "/GateBody", props={
        "unique_name_in_owner": "true", "transform": tr(gx, 1.1, gz), "shape": 'SubResource("gate_box")'})

    # The winch rig: tripod over the hole, drum on its skid outside the fence.
    s.node("WinchRig", parent=W, instance=rig)
    s.node("Pulley", "Marker3D", parent=W, props={"transform": tr(*PULLEY)})
    s.node("ClipIn", "StaticBody3D", parent=W, props={
        "transform": tr(2.6, 0.65, 13.0), "collision_layer": "16", "collision_mask": "0", "script": relay,
        "action": '&"clip"'})
    s.node("Shape", "CollisionShape3D", parent=W + "/ClipIn", props={"shape": 'SubResource("clip_box")'})
    s.node("WinchSound", "AudioStreamPlayer3D", parent=W, props={
        "unique_name_in_owner": "true", "transform": tr(2.6, 0.6, 13.0), "stream": winch, "unit_size": "6.0",
        "max_distance": "120.0", "volume_db": "-2.0"})
    s.node("ClipSound", "AudioStreamPlayer3D", parent=W, props={
        "unique_name_in_owner": "true", "transform": tr(2.6, 1.0, 13.0), "stream": clip})
    s.node("Creak", "AudioStreamPlayer3D", parent=W, props={
        "unique_name_in_owner": "true", "stream": creak, "volume_db": "-4.0"})

    # The catwalk: a ramp up through the gate, then planks out over the hole.
    C = W + "/Catwalk"
    s.node("Catwalk", "CSGCombiner3D", parent=W, props={"use_collision": "true"})
    s.node("Deck", "CSGBox3D", parent=C, props={
        "transform": tr(0, CATWALK_Y - 0.1, 6.6), "size": "Vector3(1.4, 0.2, 10.8)", "material": timber})
    s.node("Ramp", "CSGBox3D", parent=C, props={
        "transform": tr(0, 0.07, 13.6, pitch=math.degrees(math.atan2(0.62, 3.2))), "size": "Vector3(1.4, 0.2, 3.3)",
        "material": timber})
    for i, z in enumerate((1.6, 4.0, 7.0, 10.0)):
        for x in (-0.68, 0.68):
            s.node(f"Post{i}{'L' if x < 0 else 'R'}", "CSGBox3D", parent=C, props={
                "transform": tr(x, CATWALK_Y + 0.5, z), "size": "Vector3(0.08, 1.0, 0.08)", "material": timber})
    for x in (-0.68, 0.68):
        s.node(f"Rail{'L' if x < 0 else 'R'}", "CSGBox3D", parent=C, props={
            "transform": tr(x, CATWALK_Y + 0.98, 5.8), "size": "Vector3(0.06, 0.06, 8.6)", "material": timber})
    # Struts down into the funnel.
    for z in (3.0, 6.5):
        s.node(f"Strut{z}", "CSGBox3D", parent=C, props={
            "transform": tr(0, -3.0, z), "size": "Vector3(0.15, 6.8, 0.15)", "material": timber})

    # The shaft: hang on the rope inside this; climbing out steps onto the catwalk end.
    s.node("ShaftZone", "Area3D", parent=W, props={
        "transform": tr(0, (CATWALK_Y + 3 + shaft_depth) / 2, 0), "script": shaft_zone, "top_y": f"{CATWALK_Y}"})
    s.node("Collision", "CollisionShape3D", parent=W + "/ShaftZone", props={"shape": 'SubResource("shaft_box")'})
    s.node("Exit", "Marker3D", parent=W + "/ShaftZone", props={
        "transform": tr(0, CATWALK_Y - (CATWALK_Y + 3 + shaft_depth) / 2 + 0.05, 1.9)})
    s.node("Landing", "Marker3D", parent=W, props={"unique_name_in_owner": "true", "transform": tr(0, CATWALK_Y, 1.9)})

    # Floodlights on three sides, aimed at the hole.
    for i, a in enumerate((35, 155, 275)):
        x, z = math.cos(math.radians(a)) * 15, math.sin(math.radians(a)) * 15
        yaw = math.degrees(math.atan2(-x, -z))
        s.node(f"Flood{i + 1}", parent=W, instance=flood, props={"transform": tr(x, 0, z, yaw=yaw)})
        s.node(f"FloodLight{i + 1}", "SpotLight3D", parent=W, props={
            "transform": tr(x * 0.97, 6.0, z * 0.97, yaw=yaw + 180, pitch=-24), "light_color": "Color(1, 0.96, 0.86, 1)",
            "light_energy": "6.0", "spot_range": "40.0", "spot_angle": "38.0", "spot_attenuation": "0.8",
            "shadow_enabled": "true"})
    s.node("Generator", "AudioStreamPlayer3D", parent=W, props={
        "transform": tr(math.cos(math.radians(35)) * 15, 0.6, math.sin(math.radians(35)) * 15), "stream": generator,
        "autoplay": "true", "unit_size": "5.0", "max_distance": "60.0"})

    # The camp: the truck, a table, the team's board.
    # Parked nose to the hole, headlights on it.
    ty = 28.0
    s.node("Pickup", parent=W, instance=pickup, props={"transform": tr(10.5, 0, 22.0, yaw=ty)})
    for i, dx in enumerate((-0.65, 0.65)):
        c, sn = math.cos(math.radians(ty)), math.sin(math.radians(ty))
        lx, lz = dx, -2.7  # local, in front of the bumper
        s.node(f"Headlight{i + 1}", "SpotLight3D", parent=W, props={
            "transform": tr(10.5 + lx * c + lz * sn, 0.9, 22.0 - lx * sn + lz * c, yaw=ty, pitch=-6),
            "light_color": "Color(1, 0.93, 0.75, 1)", "light_energy": "3.0", "spot_range": "30.0", "spot_angle": "30.0"})
    s.node("CampTable", parent=W, instance=table, props={"transform": tr(-3.5, 0, 17.0, yaw=10)})
    # The kit, laid out on the table.
    s.node("FlareBox", parent=W, instance=flare_box, props={"transform": tr(-3.85, 0.76, 17.33, yaw=100)})
    s.node("LineKnife", parent=W, instance=knife, props={"transform": tr(-3.25, 0.76, 17.26, yaw=40)})
    s.node("CampLamp", "OmniLight3D", parent=W, props={
        "transform": tr(-3.5, 1.6, 17.0), "light_color": "Color(1, 0.8, 0.55, 1)", "light_energy": "0.8",
        "omni_range": "5.0"})
    s.node("PhotoBoard", parent=W, instance=board, props={"transform": tr(-6.2, 0, 15.4, yaw=40)})
    s.node("TeamBoard", parent=W, instance=team, props={"transform": tr(-6.2, 0, 15.4, yaw=40)})

    # Halloway, dark behind the camp: the old headframe and a few cottages.
    s.node("Headframe", parent=W, instance=headframe, props={"transform": tr(-38, 0, -55, yaw=25)})
    for i in range(9):
        a = math.radians(rng.uniform(-60, 240))
        r = rng.uniform(42, 75)
        x, z = math.cos(a) * r, math.sin(a) * r
        s.node(f"Cottage{i + 1}", parent=W, instance=cottage, props={
            "transform": tr(x, 0, z, yaw=math.degrees(math.atan2(-x, -z)) + rng.uniform(-30, 30))})
    s.node("Wind", "AudioStreamPlayer", parent=W, props={"stream": wind, "volume_db": "-14.0", "autoplay": "true"})
