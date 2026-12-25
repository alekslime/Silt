"""Builds the rescuer's kit for Tether.

Run:
  blender --background --python tools/blender/make_kit.py -- <out_dir> [<blend_dir>]

  flare.glb        a road flare, 30 cm, red with a black striker cap, lying
                   along Godot -Z, the burning end at -Z (origin at its middle)
  flare_box.glb    an open cardboard box with three flares, 24 x 12 cm
  line_knife.glb   a rescue knife: yellow handle and a hooked blade for cutting
                   rope, lying flat, blade toward Godot +Z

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
rng = random.Random(1983)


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







# --- Flare -------------------------------------------------------------------------------------
reset()
red = material("FlareRed", (0.75, 0.08, 0.05), rough=0.6)
cap = material("FlareCap", (0.08, 0.08, 0.08), rough=0.8)
tip = material("FlareTip", (0.9, 0.85, 0.75), rough=0.9)
bm = bmesh.new()
cyl(bm, (0, -0.13, 0), (0, 0.15, 0), 0.016, segs=8, mat=0)
cyl(bm, (0, 0.15, 0), (0, 0.155, 0), 0.0165, segs=8, mat=1)
cyl(bm, (0, -0.15, 0), (0, -0.13, 0), 0.0175, segs=8, mat=1)
cyl(bm, (0, 0.155, 0), (0, 0.16, 0), 0.01, segs=8, mat=2)
make_object("Flare", bm, [red, cap, tip])
export("flare")

# --- Flare box ---------------------------------------------------------------------------------
reset()
card = material("Cardboard", (0.55, 0.4, 0.24), rough=1.0)
label = material("BoxLabel", (0.8, 0.15, 0.08), rough=0.9)
red = material("FlareRed", (0.75, 0.08, 0.05), rough=0.6)
cap = material("FlareCap", (0.08, 0.08, 0.08), rough=0.8)
bm = bmesh.new()
box(bm, (0, 0, 0.003), (0.12, 0.34, 0.006), mat=0)
for x in (-0.058, 0.058):
    box(bm, (x, 0, 0.035), (0.004, 0.34, 0.07), mat=0)
for y in (-0.168, 0.168):
    box(bm, (0, y, 0.035), (0.12, 0.004, 0.07), mat=0)
box(bm, (0.0605, 0, 0.035), (0.002, 0.2, 0.04), mat=1)
box(bm, (0, 0.2, 0.073), (0.12, 0.06, 0.004), mat=0)  # The open flap.
for i, x in enumerate((-0.035, 0.0, 0.035)):
    cyl(bm, (x, -0.14, 0.03 + 0.008 * (i == 1)), (x, 0.15, 0.03 + 0.008 * (i == 1)), 0.016, segs=8, mat=2)
    cyl(bm, (x, 0.15, 0.03 + 0.008 * (i == 1)), (x, 0.16, 0.03 + 0.008 * (i == 1)), 0.017, segs=8, mat=3)
make_object("FlareBox", bm, [card, label, red, cap])
export("flare_box")

# --- Line knife --------------------------------------------------------------------------------
reset()
handle = material("KnifeHandle", (0.85, 0.7, 0.05), rough=0.5)
steel = material("KnifeSteel", (0.8, 0.8, 0.82), metallic=0.3, rough=0.4)
bm = bmesh.new()
box(bm, (0, 0.06, 0.01), (0.03, 0.12, 0.02), mat=0)
cyl(bm, (0, 0.125, 0.01), (0, 0.135, 0.01), 0.009, segs=6, mat=1)  # Lanyard ring.
# The blade: straight back, then a hook curling round to an inward edge.
pts = [(-0.012, 0.0), (0.012, 0.0), (0.014, -0.05), (0.004, -0.085), (-0.016, -0.09),
       (-0.022, -0.075), (-0.008, -0.07), (0.0, -0.05), (-0.012, -0.03)]
top = [bm.verts.new((x, y, 0.014)) for x, y in pts]
bot = [bm.verts.new((x, y, 0.006)) for x, y in pts]
f = bm.faces.new(top)
f.material_index = 1
f = bm.faces.new(list(reversed(bot)))
f.material_index = 1
for k in range(len(pts)):
    k2 = (k + 1) % len(pts)
    f = bm.faces.new((bot[k], bot[k2], top[k2], top[k]))
    f.material_index = 1
make_object("LineKnife", bm, [handle, steel])
export("line_knife")
