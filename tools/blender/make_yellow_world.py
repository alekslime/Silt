"""Builds the Yellow world's models and exports one .glb each.

Run:
  blender --background --python tools/blender/make_yellow_world.py -- <out_dir> [<blend_dir>]

  revolver.glb        the Tears revolver, a view model like pistol.glb: barrel
                      along Godot -Z, origin at the grip; glass needle rounds,
                      a magnetic rail instead of a barrel
  safe.glb            a wall safe: "Body", "Door" (hinged at its left edge),
                      front toward Godot +Z, with collision
  sink_counter.glb    washroom counter with three basins
  filing_cabinet.glb, ceiling_light.glb (a lit fluorescent panel),
  water_cooler.glb, atrium_wall.glb (100 x 80 m of office windows facing Godot +Z)

Coordinates: Blender (x, y, z) becomes Godot (x, z, -y).
"""
import math
import os
import random
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT_DIR = argv[0] if argv else "."
BLEND_DIR = argv[1] if len(argv) > 1 else None
rng = random.Random(1987)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, metallic=0.0, rough=0.9):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    return m


def box(bm, center, size, rot=None, mat=0):
    ret = bmesh.ops.create_cube(bm, size=1.0)
    m = Matrix.Translation(center)
    if rot is not None:
        m = m @ rot
    bmesh.ops.transform(bm, matrix=m @ Matrix.Diagonal((*size, 1)), verts=ret["verts"])
    for f in {f for v in ret["verts"] for f in v.link_faces}:
        f.material_index = mat
    return ret["verts"]


def cyl(bm, a, b, r1, r2=None, segs=6, mat=0):
    a, b = Vector(a), Vector(b)
    d = b - a
    ret = bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r1,
                                radius2=r1 if r2 is None else r2, depth=d.length)
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation((a + b) / 2) @ rot, verts=ret["verts"])
    for f in {f for v in ret["verts"] for f in v.link_faces}:
        f.material_index = mat
    return ret["verts"]


def poly(bm, pts, mat=0):
    f = bm.faces.new([bm.verts.new(p) for p in pts])
    f.material_index = mat
    return f


def make_object(name, bm, mats, location=(0, 0, 0)):
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = location
    bpy.context.scene.collection.objects.link(obj)
    return obj


def export(name):
    tris = sum(len(p.vertices) - 2 for o in bpy.context.scene.objects if o.type == "MESH"
               for p in o.data.polygons)
    path = os.path.join(OUT_DIR, f"{name}.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True)
    if BLEND_DIR:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(BLEND_DIR, f"{name}.blend"))
    print(f"{name}: {tris} triangles -> {path}")


def wall(bm, a, b, h, t, openings=(), mat=0):
    """A straight wall from a to b (2D, Blender XY), height h, thickness t.
    openings: (offset along the wall from a, width, bottom, top)."""
    a, b = Vector((*a, 0)), Vector((*b, 0))
    d = b - a
    length = d.length
    u = d.normalized()
    ang = math.atan2(u.y, u.x)
    rot = Matrix.Rotation(ang, 4, "Z")

    def seg(s0, s1, z0, z1):
        if s1 - s0 < 0.01 or z1 - z0 < 0.01:
            return
        c = a + u * ((s0 + s1) / 2) + Vector((0, 0, (z0 + z1) / 2))
        box(bm, c, (s1 - s0, t, z1 - z0), rot, mat)

    cuts = sorted(openings)
    s = 0.0
    for (off, w, z0, z1) in cuts:
        seg(s, off - w / 2, 0, h)
        seg(off - w / 2, off + w / 2, 0, z0)
        seg(off - w / 2, off + w / 2, z1, h)
        s = off + w / 2
    seg(s, length, 0, h)




def emissive(name, color, strength=2.0):
    m = material(name, color)
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Emission Color"].default_value = (*color, 1)
    bsdf.inputs["Emission Strength"].default_value = strength
    return m


def colonly_box(name, center, size):
    bm = bmesh.new()
    box(bm, center, size)
    make_object(name + "-colonly", bm, [])


# --- Tears revolver (view model) ----------------------------------------------------
# About 0.27 m long, barrel along +Y (Godot -Z), origin at the top of the grip.
# A cylinder of glass needle rounds and a magnetic rail instead of a barrel.
reset()
steel = material("RevSteel", (0.2, 0.19, 0.17), metallic=0.8, rough=0.35)
brass = material("RevBrass", (0.55, 0.42, 0.2), metallic=0.7, rough=0.4)
grip = material("RevGrip", (0.25, 0.14, 0.08), rough=0.8)
tears = emissive("Tears", (0.55, 0.75, 0.85), 0.8)
bm = bmesh.new()
box(bm, (0, 0.0, 0.025), (0.03, 0.06, 0.05), mat=0)                 # frame
cyl(bm, (0, -0.02, 0.03), (0, 0.035, 0.03), 0.022, segs=8, mat=0)   # cylinder
for k in range(6):
    a = k * math.pi / 3
    cyl(bm, (math.cos(a) * 0.013, -0.024, 0.03 + math.sin(a) * 0.013),
        (math.cos(a) * 0.013, 0.039, 0.03 + math.sin(a) * 0.013), 0.004, segs=4, mat=3)
for x in (-0.009, 0.009):                                            # twin rails
    box(bm, (x, 0.13, 0.04), (0.006, 0.18, 0.012), mat=1)
box(bm, (0, 0.13, 0.03), (0.016, 0.18, 0.006), mat=0)
for y in (0.08, 0.15, 0.21):                                          # coils
    cyl(bm, (0, y, 0.037), (0, y + 0.012, 0.037), 0.016, segs=8, mat=1)
box(bm, (0, 0.215, 0.056), (0.004, 0.006, 0.008), mat=0)            # sight
rot = Matrix.Rotation(math.radians(-18), 4, "X")
box(bm, (0, -0.03, -0.05), (0.028, 0.035, 0.1), rot, mat=2)          # grip
box(bm, (0, 0.012, -0.018), (0.005, 0.006, 0.022), mat=0)            # trigger
box(bm, (0, 0.006, -0.032), (0.022, 0.04, 0.004), mat=0)
make_object("Revolver", bm, [steel, brass, grip, tears])
export("revolver")

# --- Wall safe --------------------------------------------------------------------------
# Front toward Blender -Y (Godot +Z). "Body" and "Door" (hinged at its left edge).
reset()
dark = material("SafeSteel", (0.18, 0.2, 0.19), metallic=0.6, rough=0.5)
dial = material("SafeDial", (0.6, 0.58, 0.5), metallic=0.7, rough=0.3)
bm = bmesh.new()
box(bm, (0, 0.3, 0.45), (0.7, 0.04, 0.7), mat=0)                     # back
for x in (-0.33, 0.33):
    box(bm, (x, 0.0, 0.45), (0.04, 0.6, 0.7), mat=0)
for z in (0.12, 0.78):
    box(bm, (0, 0.0, z), (0.7, 0.6, 0.04), mat=0)
box(bm, (0, 0.0, 0.42), (0.62, 0.56, 0.02), mat=0)                    # shelf
make_object("Body", bm, [dark, dial])
bm = bmesh.new()
box(bm, (0.31, 0, 0), (0.62, 0.05, 0.62), mat=0)
cyl(bm, (0.36, -0.025, 0), (0.36, -0.06, 0), 0.07, segs=10, mat=1)
box(bm, (0.15, -0.04, 0), (0.04, 0.03, 0.18), mat=1)
make_object("Door", bm, [dark, dial], location=(-0.31, -0.32, 0.45))
colonly_box("Safe", (0, 0, 0.45), (0.7, 0.6, 0.7))
export("safe")

# --- Washroom: sink counter -------------------------------------------------------------
reset()
tile = material("Counter", (0.75, 0.72, 0.6))
porcelain = material("Porcelain", (0.85, 0.85, 0.8))
chrome = material("Tap", (0.6, 0.6, 0.62), metallic=0.8, rough=0.3)
bm = bmesh.new()
box(bm, (0, 0, 0.42), (3.0, 0.6, 0.84), mat=0)
for x in (-0.9, 0.0, 0.9):
    box(bm, (x, -0.02, 0.85), (0.5, 0.38, 0.04), mat=1)
    cyl(bm, (x, 0.2, 0.86), (x, 0.2, 1.0), 0.015, segs=5, mat=2)
    cyl(bm, (x, 0.2, 1.0), (x, 0.08, 1.0), 0.012, segs=5, mat=2)
make_object("Counter", bm, [tile, porcelain, chrome])
colonly_box("Counter", (0, 0, 0.45), (3.0, 0.6, 0.9))
export("sink_counter")

# --- Filing cabinet, ceiling panel, water cooler -------------------------------------------
reset()
beige = material("Cabinet", (0.55, 0.5, 0.38), metallic=0.3)
handle = material("Handle", (0.3, 0.3, 0.3), metallic=0.7)
bm = bmesh.new()
box(bm, (0, 0, 0.66), (0.46, 0.6, 1.32), mat=0)
for z in (0.25, 0.58, 0.91, 1.22):
    box(bm, (0, -0.305, z), (0.14, 0.02, 0.03), mat=1)
make_object("Cabinet", bm, [beige, handle])
colonly_box("Cabinet", (0, 0, 0.66), (0.46, 0.6, 1.32))
export("filing_cabinet")

reset()
glow = emissive("Fluorescent", (1.0, 0.96, 0.78), 1.6)
frame = material("PanelFrame", (0.7, 0.68, 0.6))
bm = bmesh.new()
box(bm, (0, 0, 0.0), (1.2, 0.6, 0.04), mat=1)
box(bm, (0, 0, -0.022), (1.1, 0.5, 0.01), mat=0)
make_object("Panel", bm, [glow, frame])
export("ceiling_light")

reset()
blue = material("Bottle", (0.35, 0.5, 0.6), rough=0.2)
white = material("Cooler", (0.8, 0.8, 0.74))
bm = bmesh.new()
box(bm, (0, 0, 0.5), (0.34, 0.34, 1.0), mat=1)
cyl(bm, (0, 0, 1.0), (0, 0, 1.45), 0.15, segs=8, mat=0)
make_object("Cooler", bm, [blue, white])
colonly_box("Cooler", (0, 0, 0.5), (0.34, 0.34, 1.0))
export("water_cooler")

# --- Atrium wall ------------------------------------------------------------------------------
# 100 m wide, 80 m tall, facing Blender -Y (Godot +Z): floor after floor of office
# windows, a few of them still lit. The level stands four of these around a void.
reset()
wall_m = material("AtriumWall", (0.42, 0.38, 0.28))
dark_m = material("AtriumDark", (0.06, 0.055, 0.04), rough=0.4)
lit_m = emissive("AtriumLit", (1.0, 0.88, 0.55), 1.4)
bm = bmesh.new()
poly(bm, [(-50, 0, 0), (50, 0, 0), (50, 0, 80), (-50, 0, 80)], 0)
z = 1.0
while z < 79:
    x = -49.0
    while x < 48.5:
        m = 2 if rng.random() < 0.05 else 1
        poly(bm, [(x, -0.03, z), (x + 1.6, -0.03, z), (x + 1.6, -0.03, z + 1.7), (x, -0.03, z + 1.7)], m)
        x += 2.0
    z += 3.2
make_object("AtriumWall", bm, [wall_m, dark_m, lit_m])
export("atrium_wall")
