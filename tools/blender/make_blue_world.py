"""Builds the Blue world's models and exports one .glb each.

Run:
  blender --background --python tools/blender/make_blue_world.py -- <out_dir> [<blend_dir>]

  blue_plain.glb   the plain: 404 x 400 m of low, uneven ground with a 4 x 4 m
                   hole at Godot (0, 0, -50) and scattered rocks. The object is
                   named "Plain-col" so Godot generates trimesh collision.
  crawler.glb      the huge crawling being on the horizon (~22 m long)
  door.glb         tunnel door: "Frame" and "Panel"; the panel's origin is
                   on its hinge so Godot can swing it
  cot.glb, cereal_box.glb, water_bottle.glb, clipping.glb   room 3 props

Coordinates: Blender (x, y, z) becomes Godot (x, z, -y). Godot -Z is
forward; build "forward" things along Blender +Y.
"""
import math
import os
import random
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector, noise

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT_DIR = argv[0] if argv else "."
BLEND_DIR = argv[1] if len(argv) > 1 else None
rng = random.Random(93)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, metallic=0.0, rough=0.85):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    return m


def box(bm, center, size):
    ret = bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.transform(bm, matrix=Matrix.Translation(center) @ Matrix.Diagonal((*size, 1)), verts=ret["verts"])
    return ret["verts"]


def cyl(bm, a, b, r1, r2=None, segs=6):
    a, b = Vector(a), Vector(b)
    d = b - a
    ret = bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r1,
                                radius2=r1 if r2 is None else r2, depth=d.length)
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation((a + b) / 2) @ rot, verts=ret["verts"])
    return ret["verts"]


def make_object(name, bm, mat, location=(0, 0, 0), smooth=False):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = smooth
    mesh.materials.append(mat)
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


# --- The plain ------------------------------------------------------------
# Grid lines are placed so the hole's edges fall exactly on them:
# x from -202 in 4 m steps (lines at -2, 2), Blender y from -200 (lines at 48, 52).
reset()
ground = material("BluePlain", (0.36, 0.4, 0.48), rough=1.0)
bm = bmesh.new()
STEP = 4.0
NX, NY = 102, 101
X0, Y0 = -202.0, -200.0
HOLE = (-2.0, 2.0, 48.0, 52.0)  # x0, x1, y0, y1 in Blender coordinates


def height(x, y):
    # Flat near the mirror (origin) and the hole; gentle swells elsewhere.
    d_mirror = math.hypot(x, y)
    d_hole = math.hypot(x, y - 50.0)
    flat = min(1.0, max(0.0, (min(d_mirror, d_hole) - 8.0) / 25.0))
    h = noise.noise(Vector((x * 0.012, y * 0.012, 0.3))) * 3.0
    h += noise.noise(Vector((x * 0.05, y * 0.05, 1.7))) * 0.6
    return h * flat


verts = [[bm.verts.new((X0 + i * STEP, Y0 + j * STEP, height(X0 + i * STEP, Y0 + j * STEP)))
          for j in range(NY)] for i in range(NX)]
for i in range(NX - 1):
    for j in range(NY - 1):
        cx = X0 + (i + 0.5) * STEP
        cy = Y0 + (j + 0.5) * STEP
        if HOLE[0] < cx < HOLE[1] and HOLE[2] < cy < HOLE[3]:
            continue  # The hole.
        bm.faces.new((verts[i][j], verts[i + 1][j], verts[i + 1][j + 1], verts[i][j + 1]))

# Rocks: low-poly lumps, some near the path so the cable can catch on them.
rock_spots = [(rng.uniform(-150, 150), rng.uniform(-150, 190)) for _ in range(70)]
rock_spots += [(6, 18), (-7, 30), (5, 41), (-12, 12), (9, 62), (-5, 70)]
for (x, y) in rock_spots:
    if math.hypot(x, y) < 5 or math.hypot(x, y - 50) < 5:
        continue
    s = rng.uniform(0.5, 2.6)
    ret = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=s)
    for v in ret["verts"]:
        v.co.x *= rng.uniform(0.7, 1.4)
        v.co.y *= rng.uniform(0.7, 1.4)
        v.co.z *= rng.uniform(0.45, 0.9)
        v.co += Vector((rng.uniform(-0.15, 0.15) * s, rng.uniform(-0.15, 0.15) * s, 0))
    bmesh.ops.translate(bm, vec=Vector((x, y, height(x, y) + s * 0.25)), verts=ret["verts"])
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
make_object("Plain-col", bm, ground)
export("blue_plain")

# --- The crawler ----------------------------------------------------------
# A long featureless mass dragging itself on too many arms. Faces Blender +Y.
reset()
flesh = material("CrawlerFlesh", (0.38, 0.4, 0.45), rough=0.95)
bm = bmesh.new()
ret = bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=8, radius=1.0)
for v in ret["verts"]:
    v.co.x *= 4.0
    v.co.y *= 11.0
    v.co.z *= 3.4
    lump = noise.noise(v.co * 0.35) * 1.1
    v.co += v.co.normalized() * lump
bmesh.ops.translate(bm, vec=Vector((0, 0, 5.2)), verts=ret["verts"])
# A heavy, hanging front end.
ret = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=2.6)
bmesh.ops.translate(bm, vec=Vector((0, 10.5, 4.2)), verts=ret["verts"])
# Arms along both sides, reaching forward and down to the ground.
for k in range(9):
    yy = 8.0 - k * 2.0
    for side in (-1, 1):
        shoulder = Vector((side * 3.2, yy, 4.5))
        elbow = Vector((side * (5.5 + rng.uniform(-0.5, 0.8)), yy + 1.5, 2.6))
        hand = Vector((side * (4.8 + rng.uniform(-0.5, 0.5)), yy + 3.2, 0.0))
        cyl(bm, shoulder, elbow, 0.45, 0.35)
        cyl(bm, elbow, hand, 0.35, 0.18)
make_object("Crawler", bm, flesh)
export("crawler")

# --- Door -----------------------------------------------------------------
# Opening 1.0 x 2.1 m. Frame centred on the origin in the wall plane; the
# panel's object origin is its hinge at the frame's left edge (Blender -X).
reset()
steel = material("DoorSteel", (0.22, 0.23, 0.22), metallic=0.6, rough=0.7)
rust = material("DoorFrame", (0.17, 0.15, 0.13), metallic=0.4, rough=0.9)
bm = bmesh.new()
box(bm, (-0.56, 0, 1.1), (0.12, 0.24, 2.2))
box(bm, (0.56, 0, 1.1), (0.12, 0.24, 2.2))
box(bm, (0, 0, 2.16), (1.24, 0.24, 0.12))
make_object("Frame", bm, rust)
bm = bmesh.new()
box(bm, (0.5, 0, 1.05), (1.0, 0.05, 2.08))          # panel, hinge at x = 0
box(bm, (0.88, 0.05, 1.0), (0.05, 0.05, 0.14))      # handle (front)
box(bm, (0.88, -0.05, 1.0), (0.05, 0.05, 0.14))     # handle (back)
box(bm, (0.5, 0.03, 1.55), (0.3, 0.01, 0.18))       # number plate
make_object("Panel", bm, steel, location=(-0.5, 0, 0))
export("door")

# --- Room 3 props ---------------------------------------------------------
reset()
metal = material("CotFrame", (0.25, 0.27, 0.24), metallic=0.5, rough=0.7)
canvas = material("CotCanvas", (0.33, 0.35, 0.27), rough=1.0)
bm = bmesh.new()
for x in (-0.38, 0.38):
    cyl(bm, (x, -0.95, 0.42), (x, 0.95, 0.42), 0.02)
for y in (-0.95, 0.95):
    cyl(bm, (-0.38, y, 0.42), (0.38, y, 0.42), 0.02)
for x in (-0.36, 0.36):
    for y in (-0.8, 0.8):
        cyl(bm, (x, y, 0.0), (x * 0.6, y, 0.42), 0.015)
make_object("CotFrame", bm, metal)
bm = bmesh.new()
box(bm, (0, 0, 0.45), (0.76, 1.85, 0.06))
v = box(bm, (0, 0.7, 0.52), (0.5, 0.3, 0.08))       # a flat pillow
make_object("CotCanvas", bm, canvas)
export("cot")

reset()
card = material("CerealCard", (0.75, 0.55, 0.12), rough=0.9)
print_mat = material("CerealPrint", (0.55, 0.12, 0.08), rough=0.9)
bm = bmesh.new()
box(bm, (0, 0, 0.15), (0.2, 0.07, 0.3))
make_object("Box", bm, card)
bm = bmesh.new()
box(bm, (0, 0.036, 0.17), (0.14, 0.002, 0.12))      # front panel
make_object("Print", bm, print_mat)
export("cereal_box")

reset()
plastic = material("BottlePlastic", (0.55, 0.65, 0.75), rough=0.3)
cap = material("BottleCap", (0.1, 0.25, 0.6), rough=0.6)
bm = bmesh.new()
cyl(bm, (0, 0, 0.0), (0, 0, 0.2), 0.035, segs=8)
cyl(bm, (0, 0, 0.2), (0, 0, 0.235), 0.035, 0.013, segs=8)
make_object("Bottle", bm, plastic)
bm = bmesh.new()
cyl(bm, (0, 0, 0.235), (0, 0, 0.255), 0.015, segs=6)
make_object("Cap", bm, cap)
export("water_bottle")

reset()
paper = material("Newsprint", (0.72, 0.68, 0.58), rough=1.0)
ink = material("Ink", (0.12, 0.11, 0.1), rough=1.0)
bm = bmesh.new()
box(bm, (0, 0, 0.002), (0.24, 0.32, 0.004))
make_object("Paper", bm, paper)
bm = bmesh.new()
box(bm, (0, 0.12, 0.0045), (0.2, 0.035, 0.001))     # headline
for k in range(7):
    box(bm, (-0.055, 0.07 - k * 0.028, 0.0045), (0.09, 0.012, 0.001))
    box(bm, (0.055, 0.07 - k * 0.028, 0.0045), (0.09, 0.012, 0.001))
make_object("Ink", bm, ink)
export("clipping")
