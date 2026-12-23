"""Builds low-poly prop models and exports one .glb per prop.

Run:
  blender --background --python tools/blender/make_props.py -- <out_dir> [<blend_dir>]

Props:
  pistol.glb  generic 9mm service pistol (viewmodel scale, origin at the grip)
  knife.glb   field knife (origin at the handle)
  bottle.glb  glass bottle (origin at its centre)
  can.glb     food can (origin at its centre)
  locker.glb  metal locker to hide in: objects "Body" and "Door" kept separate
              so the door can be hidden while the subject is inside

Everything is built pointing along +Y in Blender, which the glTF exporter
maps to -Z: Godot's forward.
"""
import math
import os
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT_DIR = argv[0] if argv else "."
BLEND_DIR = argv[1] if len(argv) > 1 else None


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def box(bm, center, size, taper_top=None):
    """Axis-aligned box. taper_top scales the +Z face in X/Y (for blades, grips)."""
    ret = bmesh.ops.create_cube(bm, size=1.0)
    verts = ret["verts"]
    bmesh.ops.transform(bm, matrix=Matrix.Diagonal((*size, 1)), verts=verts)
    if taper_top:
        for v in verts:
            if v.co.z > 0:
                v.co.x *= taper_top[0]
                v.co.y *= taper_top[1]
    bmesh.ops.translate(bm, vec=Vector(center), verts=verts)
    return verts


def cyl(bm, a, b, r, segs=6):
    a, b = Vector(a), Vector(b)
    d = b - a
    ret = bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r, radius2=r, depth=d.length)
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation((a + b) / 2) @ rot, verts=ret["verts"])
    return ret["verts"]


def material(name, color, metallic=0.0, rough=0.8):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    return m


def finish(name, parts, join=True, names=None):
    """parts: list of (bmesh, material). Joins them into one object and exports."""
    objs = []
    for i, (bm, mat) in enumerate(parts):
        mesh = bpy.data.meshes.new(f"{name}_{i}")
        bm.to_mesh(mesh)
        bm.free()
        for p in mesh.polygons:
            p.use_smooth = False
        mesh.materials.append(mat)
        obj = bpy.data.objects.new(names[i] if names else f"{name}_{i}", mesh)
        bpy.context.scene.collection.objects.link(obj)
        objs.append(obj)
    if join:
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.join()
        objs[0].name = name
        objs = objs[:1]
    tris = sum(len(p.vertices) - 2 for o in objs for p in o.data.polygons)
    path = os.path.join(OUT_DIR, f"{name}.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True)
    if BLEND_DIR:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(BLEND_DIR, f"{name}.blend"))
    print(f"{name}: {tris} triangles -> {path}")


# --- Pistol ---------------------------------------------------------------
# Units are metres; about 0.2 m long. Origin at the top of the grip, where
# the hand holds it. Barrel points +Y.
reset()
steel = material("Steel", (0.08, 0.08, 0.09), metallic=0.7, rough=0.45)
grip_mat = material("Grip", (0.05, 0.045, 0.04), rough=0.95)

bm = bmesh.new()
box(bm, (0, 0.045, 0.03), (0.03, 0.2, 0.032))             # slide
box(bm, (0, 0.03, 0.006), (0.026, 0.17, 0.018))           # frame / dust cover
cyl(bm, (0, 0.14, 0.032), (0, 0.152, 0.032), 0.007)       # muzzle
box(bm, (0, 0.135, 0.05), (0.004, 0.006, 0.006))          # front sight
box(bm, (0, -0.045, 0.05), (0.018, 0.006, 0.006))         # rear sight
box(bm, (0, 0.025, -0.022), (0.022, 0.004, 0.03))         # trigger guard front
box(bm, (0, 0.0, -0.038), (0.022, 0.05, 0.004))           # trigger guard bottom
box(bm, (0, 0.008, -0.012), (0.006, 0.006, 0.022))        # trigger
slide = bm

bm = bmesh.new()
grip = box(bm, (0, 0, 0), (0.028, 0.034, 0.1), taper_top=(1.0, 1.0))
# Rake the grip back like a real pistol.
bmesh.ops.transform(bm, matrix=Matrix.Rotation(math.radians(-16), 4, "X"), verts=grip)
bmesh.ops.translate(bm, vec=Vector((0, -0.035, -0.05)), verts=grip)
grip_bm = bm

finish("pistol", [(slide, steel), (grip_bm, grip_mat)])

# --- Knife ----------------------------------------------------------------
# About 0.27 m. Origin at the middle of the handle. Blade points +Y,
# edge down (-Z).
reset()
blade_mat = material("Blade", (0.55, 0.56, 0.58), metallic=0.8, rough=0.3)
handle_mat = material("Handle", (0.12, 0.1, 0.07), rough=0.9)

bm = bmesh.new()
blade = box(bm, (0, 0.0, 0.0), (0.004, 0.15, 0.03))
for v in blade:
    if v.co.y > 0:                      # tip: pull the tip up to a point
        v.co.z = 0.012 if v.co.z > 0 else 0.004
        v.co.x *= 0.3
bmesh.ops.translate(bm, vec=Vector((0, 0.135, 0)), verts=blade)
blade_bm = bm

bm = bmesh.new()
box(bm, (0, 0.055, 0.0), (0.03, 0.008, 0.04))            # guard
cyl(bm, (0, -0.05, 0), (0, 0.05, 0), 0.013, segs=6)       # handle
box(bm, (0, -0.056, 0), (0.026, 0.012, 0.03))             # pommel
handle_bm = bm

finish("knife", [(blade_bm, blade_mat), (handle_bm, handle_mat)])

# --- Bottle ---------------------------------------------------------------
# About 0.26 m tall, standing on +Z in Blender (Godot +Y). Origin at centre.
reset()
glass = material("Glass", (0.12, 0.22, 0.14), metallic=0.0, rough=0.15)
label = material("Label", (0.45, 0.4, 0.3), rough=0.9)
bm = bmesh.new()
cyl(bm, (0, 0, -0.13), (0, 0, 0.03), 0.035, segs=8)        # body
ret = bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=0.035, radius2=0.013, depth=0.05)
bmesh.ops.translate(bm, vec=Vector((0, 0, 0.055)), verts=ret["verts"])  # shoulder
cyl(bm, (0, 0, 0.08), (0, 0, 0.13), 0.012, segs=6)         # neck
bottle_bm = bm
bm = bmesh.new()
cyl(bm, (0, 0, -0.09), (0, 0, -0.02), 0.0365, segs=8)      # label band
finish("bottle", [(bottle_bm, glass), (bm, label)])

# --- Can ------------------------------------------------------------------
reset()
tin = material("Tin", (0.5, 0.5, 0.52), metallic=0.8, rough=0.4)
paper = material("CanLabel", (0.5, 0.12, 0.08), rough=0.9)
bm = bmesh.new()
cyl(bm, (0, 0, -0.055), (0, 0, 0.055), 0.04, segs=8)
can_bm = bm
bm = bmesh.new()
cyl(bm, (0, 0, -0.04), (0, 0, 0.04), 0.0405, segs=8)
finish("can", [(can_bm, tin), (bm, paper)])

# --- Locker ---------------------------------------------------------------
# 0.7 x 0.6 x 2.0 m. Origin at the floor, centre. The door is on the side
# that becomes Godot -Z (Blender +Y), so the subject looks out along -Z.
reset()
paint = material("LockerPaint", (0.18, 0.24, 0.22), metallic=0.5, rough=0.6)
slot = material("LockerSlot", (0.01, 0.01, 0.01), rough=1.0)
W, D, H, T = 0.7, 0.6, 2.0, 0.03
bm = bmesh.new()
box(bm, (0, 0, T / 2), (W, D, T))                          # floor
box(bm, (0, 0, H - T / 2), (W, D, T))                      # roof
box(bm, (-W / 2 + T / 2, 0, H / 2), (T, D, H))             # sides
box(bm, (W / 2 - T / 2, 0, H / 2), (T, D, H))
box(bm, (0, -D / 2 + T / 2, H / 2), (W, T, H))             # back
body_bm = bm
bm = bmesh.new()
box(bm, (0, D / 2 - T / 2, H / 2), (W - 0.02, T, H - 0.02))  # door panel
box(bm, (W / 2 - 0.09, D / 2 + 0.01, 1.0), (0.03, 0.03, 0.12))  # handle
door_bm = bm
bm = bmesh.new()
for i in range(6):                                          # vent slats
    box(bm, (0, D / 2 + 0.002, 1.45 + i * 0.05), (0.42, 0.004, 0.018))
slats_bm = bm
finish("locker", [(body_bm, paint), (door_bm, paint), (slats_bm, slot)], join=False,
       names=["Body", "Door", "DoorSlats"])
