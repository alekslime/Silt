"""Builds the Green world's models and exports one .glb each.

Run:
  blender --background --python tools/blender/make_green_world.py -- <out_dir> [<blend_dir>]

  farmhouse.glb     1950s farmhouse, 10 x 8 m, front (porch) toward Blender -Y
                    (Godot +Z). Doorways front and back, windows, a kitchen
                    partition, a fireplace with a mantel. "House-col".
  barn.glb          12 x 16 m barn, big doorway at the front, hayloft over
                    the back half with a ladder up to it. "Barn-col".
  cellar_doors.glb  storm shelter doors standing open over a stairwell
  scarecrow.glb, corn.glb (one stalk), fence.glb (4 m segment),
  windmill.glb ("Tower" and "Rotor"; the rotor turns about its local Y in
  Godot), truck.glb ("Truck-col"), hay_bale.glb, photo_frame.glb, diary.glb,
  crate.glb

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
rng = random.Random(1950)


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


def gable_roof(bm, x0, x1, y0, y1, eave, ridge, over=0.4, thick=0.15, mat=0, ridge_along_x=True):
    """Two roof slabs meeting at a ridge, plus triangular end walls."""
    if ridge_along_x:
        ym = (y0 + y1) / 2
        for ya, yb in ((y0 - over, ym), (y1 + over, ym)):
            za = eave - over * (ridge - eave) / ((y1 - y0) / 2)
            poly(bm, [(x0 - over, ya, za), (x1 + over, ya, za), (x1 + over, yb, ridge), (x0 - over, yb, ridge)], mat)
            poly(bm, [(x0 - over, yb, ridge), (x1 + over, yb, ridge), (x1 + over, ya, za), (x0 - over, ya, za)], mat)
        for x in (x0, x1):
            poly(bm, [(x, y0, eave), (x, y1, eave), (x, ym, ridge)], 1)
            poly(bm, [(x, ym, ridge), (x, y1, eave), (x, y0, eave)], 1)


# --- Farmhouse ------------------------------------------------------------------
reset()
siding = material("Siding", (0.72, 0.7, 0.62), rough=0.95)
trim = material("Trim", (0.55, 0.5, 0.42))
roof = material("Shingle", (0.22, 0.22, 0.2))
brick = material("Brick", (0.45, 0.25, 0.18))
floor_m = material("Boards", (0.38, 0.28, 0.18))
bm = bmesh.new()
H, T = 2.8, 0.2
X0, X1, Y0, Y1 = -5.0, 5.0, -4.0, 4.0
DOOR = (1.1, 0.0, 2.15)
WIN = (1.0, 0.9, 1.9)
wall(bm, (X0, Y0), (X1, Y0), H, T, [(5.0, *DOOR), (2.2, *WIN), (7.8, *WIN)], 1)  # front, door centred
wall(bm, (X1, Y1), (X0, Y1), H, T, [(3.0, *DOOR), (7.0, *WIN)], 1)               # back
wall(bm, (X0, Y1), (X0, Y0), H, T, [(4.0, *WIN)], 1)                             # left (fireplace inside)
wall(bm, (X1, Y0), (X1, Y1), H, T, [(4.0, *WIN)], 1)                             # right (kitchen)
wall(bm, (1.6, Y0 + 0.1), (1.6, Y1 - 0.1), H, 0.12, [(5.2, 1.0, 0.0, 2.1)], 1)  # kitchen partition
box(bm, (0, 0, 0.03), (10, 8, 0.06), mat=4)                                      # floor
box(bm, (0, 0, H + 0.05), (10.2, 8.2, 0.1), mat=0)                               # ceiling
gable_roof(bm, X0, X1, Y0, Y1, H + 0.1, 5.2, mat=2)
# Fireplace and mantel on the left wall, chimney above.
box(bm, (X0 + 0.45, 0.6, 0.65), (0.7, 1.8, 1.3), mat=3)
box(bm, (X0 + 0.5, 0.6, 1.36), (0.9, 2.1, 0.12), mat=0)
box(bm, (X0 - 0.3, 0.6, 4.2), (0.8, 1.0, 3.2), mat=3)
# Porch: roof on four posts over the front.
for x in (-4.6, -1.6, 1.6, 4.6):
    cyl(bm, (x, Y0 - 2.2, 0), (x, Y0 - 2.2, 2.5), 0.08, mat=0)
poly(bm, [(X0 - 0.2, Y0 - 2.5, 2.5), (X1 + 0.2, Y0 - 2.5, 2.5), (X1 + 0.2, Y0, 2.9), (X0 - 0.2, Y0, 2.9)], 2)
poly(bm, [(X0 - 0.2, Y0, 2.9), (X1 + 0.2, Y0, 2.9), (X1 + 0.2, Y0 - 2.5, 2.5), (X0 - 0.2, Y0 - 2.5, 2.5)], 2)
# A table and two chairs in the main room, a counter in the kitchen.
box(bm, (-1.5, 0.5, 0.74), (1.4, 0.9, 0.06), mat=4)
for (x, y) in ((-2.1, 0.15), (-0.9, 0.15), (-2.1, 0.85), (-0.9, 0.85)):
    box(bm, (x, y, 0.36), (0.06, 0.06, 0.72), mat=4)
box(bm, (3.3, Y1 - 0.4, 0.45), (3.0, 0.6, 0.9), mat=0)
make_object("House-col", bm, [trim, siding, roof, brick, floor_m])
export("farmhouse")

# --- Barn ---------------------------------------------------------------------------
reset()
red = material("BarnRed", (0.42, 0.14, 0.1), rough=1.0)
wood = material("BarnWood", (0.4, 0.32, 0.22))
tin = material("Tin", (0.35, 0.36, 0.36), metallic=0.5, rough=0.6)
bm = bmesh.new()
BH = 5.0
wall(bm, (-6, -8), (6, -8), BH, 0.2, [(6.0, 4.0, 0.0, 4.2)], 0)
wall(bm, (6, 8), (-6, 8), BH, 0.2, [(6.0, 1.2, 0.0, 2.2)], 0)
wall(bm, (-6, 8), (-6, -8), BH, 0.2, [(8.0, 1.0, 2.0, 3.0)], 0)
wall(bm, (6, -8), (6, 8), BH, 0.2, [(8.0, 1.0, 2.0, 3.0)], 0)
# Gable ends run along Y here: the ridge goes front to back.
for y, s in ((-8, 1), (8, -1)):
    poly(bm, [(-6, y, BH), (6, y, BH), (0, y, 8.5)], 0)
    poly(bm, [(0, y, 8.5), (6, y, BH), (-6, y, BH)], 0)
for xa in (-6.5, 6.5):
    poly(bm, [(xa, -8.4, BH - 0.3), (xa, 8.4, BH - 0.3), (0, 8.4, 8.6), (0, -8.4, 8.6)], 2)
    poly(bm, [(0, -8.4, 8.6), (0, 8.4, 8.6), (xa, 8.4, BH - 0.3), (xa, -8.4, BH - 0.3)], 2)
box(bm, (0, 3.5, 3.6), (11.8, 9.0, 0.15), mat=1)          # hayloft over the back half
for x in (-3, 3):
    cyl(bm, (x, -0.9, 0), (x, -0.9, 3.6), 0.12, mat=1)     # posts at the loft edge
# Ladder up to the loft edge.
for x in (-0.3, 0.3):
    cyl(bm, (x, -1.35, 0), (x, -1.0, 3.9), 0.035, mat=1)
for k in range(10):
    z = 0.35 + k * 0.36
    yy = -1.35 + (z / 3.9) * 0.35
    cyl(bm, (-0.3, yy, z), (0.3, yy, z), 0.025, mat=1)
make_object("Barn-col", bm, [red, wood, tin])
export("barn")

# --- Storm shelter doors -------------------------------------------------------------
reset()
plank = material("Plank", (0.35, 0.3, 0.22))
concrete = material("ShelterConcrete", (0.45, 0.45, 0.42))
bm = bmesh.new()
# Concrete lip around a 1.6 x 3.2 m opening (stairs run toward +Y, down).
for (c, s) in (((-0.95, 0, 0.15), (0.3, 3.8, 0.3)), ((0.95, 0, 0.15), (0.3, 3.8, 0.3)),
               ((0, -1.75, 0.15), (2.2, 0.3, 0.3))):
    box(bm, c, s, mat=1)
make_object("Lip", bm, [plank, concrete])
for side in (-1, 1):
    bm = bmesh.new()
    box(bm, (side * 0.4, 0, 0.03), (0.8, 3.2, 0.05), mat=0)
    for k in range(4):
        box(bm, (side * 0.4, -1.2 + k * 0.8, 0.07), (0.78, 0.1, 0.04), mat=0)
    o = make_object("Door" + ("L" if side < 0 else "R"), bm, [plank, concrete])
    # Hinged on the outer edge, swung up and over to lie open.
    o.location = (side * 0.8, 0, 0.3)
    o.rotation_euler = (0, math.radians(-115 * side), 0)
    for v in o.data.vertices:
        v.co.x -= side * 0.8
export("cellar_doors")

# --- Scarecrow -----------------------------------------------------------------------
reset()
burlap = material("Burlap", (0.55, 0.46, 0.3))
coat = material("Coat", (0.2, 0.18, 0.16))
pole = material("Pole", (0.3, 0.24, 0.16))
bm = bmesh.new()
cyl(bm, (0, 0, 0), (0, 0, 2.3), 0.05, mat=2)
cyl(bm, (-0.9, 0, 1.75), (0.9, 0, 1.75), 0.04, mat=2)
box(bm, (0, 0, 1.45), (0.62, 0.3, 0.75), mat=1)                    # coat body
for s in (-1, 1):
    cyl(bm, (s * 0.25, 0, 1.75), (s * 0.95, 0, 1.68), 0.1, 0.07, mat=1)  # sleeves
    cyl(bm, (s * 0.2, 0, 1.1), (s * 0.26, 0, 0.75), 0.09, 0.05, mat=1)  # hanging coat tails
h = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=6, radius=0.2)
bmesh.ops.transform(bm, matrix=Matrix.Translation((0, 0, 2.05)) @ Matrix.Diagonal((1, 0.95, 1.15, 1)), verts=h["verts"])
cyl(bm, (0, 0, 2.2), (0, 0, 2.24), 0.36, mat=1)                      # hat brim
cyl(bm, (0, 0, 2.24), (0, 0, 2.45), 0.17, 0.15, mat=1)               # crown
make_object("Scarecrow", bm, [burlap, coat, pole])
export("scarecrow")

# --- Corn ----------------------------------------------------------------------------
reset()
stalk_m = material("Corn", (0.42, 0.46, 0.22))
bm = bmesh.new()
cyl(bm, (0, 0, 0), (0, 0, 2.3), 0.025, 0.015, segs=4)
for k in range(5):
    z = 0.5 + k * 0.38
    a = k * 2.3
    d = Vector((math.cos(a), math.sin(a), 0))
    s = Vector((-d.y, d.x, 0)) * 0.06
    tip = d * 0.7 + Vector((0, 0, z - 0.15))
    base = Vector((0, 0, z))
    poly(bm, [base - s, base + s, tip])
    poly(bm, [tip, base + s, base - s])
make_object("Corn", bm, [stalk_m])
export("corn")

# --- Fence ------------------------------------------------------------------------------
reset()
fwood = material("FenceWood", (0.38, 0.33, 0.25))
bm = bmesh.new()
for x in (0.0, 4.0):
    box(bm, (x, 0, 0.6), (0.12, 0.12, 1.2))
for z in (0.45, 0.95):
    box(bm, (2.0, 0, z), (4.1, 0.05, 0.12), rot=Matrix.Rotation(math.radians(rng.uniform(-2, 2)), 4, "Y"))
make_object("Fence", bm, [fwood])
export("fence")

# --- Windmill ---------------------------------------------------------------------------
reset()
steel = material("WindmillSteel", (0.32, 0.33, 0.33), metallic=0.6, rough=0.6)
blade = material("Blade", (0.5, 0.5, 0.48), metallic=0.4, rough=0.6)
bm = bmesh.new()
for (x, y) in ((-1.3, -1.3), (1.3, -1.3), (1.3, 1.3), (-1.3, 1.3)):
    cyl(bm, (x, y, 0), (x * 0.15, y * 0.15, 11.0), 0.06, segs=4)
for z in (2.5, 5.0, 7.5):
    k = 1.0 - z / 11.0 * 0.85
    for (a, b) in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
        cyl(bm, (a[0] * 1.3 * k, a[1] * 1.3 * k, z), (b[0] * 1.3 * k, b[1] * 1.3 * k, z), 0.035, segs=4)
box(bm, (0, 0.2, 11.2), (0.4, 1.0, 0.4))
box(bm, (0, 1.6, 11.2), (0.05, 1.8, 0.9))                               # tail vane
make_object("Tower", bm, [steel])
bm = bmesh.new()
for k in range(12):
    a = k / 12 * math.tau
    d = Vector((math.cos(a), 0, math.sin(a)))
    s = Vector((-d.z, 0, d.x))
    poly(bm, [d * 0.3 - s * 0.08, d * 2.0 - s * 0.22, d * 2.0 + s * 0.22, d * 0.3 + s * 0.08])
    poly(bm, [d * 0.3 + s * 0.08, d * 2.0 + s * 0.22, d * 2.0 - s * 0.22, d * 0.3 - s * 0.08])
o = make_object("Rotor", bm, [blade])
o.location = (0, -0.4, 11.2)
export("windmill")

# --- Truck --------------------------------------------------------------------------------
reset()
paint = material("TruckPaint", (0.25, 0.32, 0.28), metallic=0.3, rough=0.8)
rust = material("Rust", (0.33, 0.18, 0.1))
tyre = material("Tyre", (0.08, 0.08, 0.08))
glass = material("TruckGlass", (0.1, 0.12, 0.12), rough=0.2)
bm = bmesh.new()
box(bm, (0, 1.6, 0.85), (1.8, 1.6, 0.7), mat=0)        # hood
box(bm, (0, 0.3, 1.2), (1.8, 1.2, 1.4), mat=0)         # cab
box(bm, (0, 0.92, 1.55), (1.6, 0.02, 0.6), mat=3)      # windscreen
box(bm, (0, -1.6, 0.75), (1.9, 2.6, 0.12), mat=1)      # bed floor
for x in (-0.92, 0.92):
    box(bm, (x, -1.6, 1.0), (0.08, 2.6, 0.5), mat=1)
box(bm, (0, -2.9, 1.0), (1.9, 0.08, 0.5), mat=1)
for (x, y) in ((-0.95, 1.6), (0.95, 1.6), (-0.95, -1.9), (0.95, -1.9)):
    cyl(bm, (x - 0.12, y, 0.38), (x + 0.12, y, 0.38), 0.38, segs=8, mat=2)
make_object("Truck-col", bm, [paint, rust, tyre, glass])
export("truck")

# --- Small things ------------------------------------------------------------------------
reset()
hay = material("Hay", (0.65, 0.55, 0.3))
bm = bmesh.new()
box(bm, (0, 0, 0.25), (1.0, 0.5, 0.5))
make_object("HayBale-col", bm, [hay])
export("hay_bale")

reset()
frame = material("Frame", (0.3, 0.2, 0.12))
photo = material("Photo", (0.32, 0.3, 0.27), rough=0.4)
bm = bmesh.new()
box(bm, (0, 0, 0.13), (0.24, 0.02, 0.26), mat=0)
box(bm, (0, -0.012, 0.13), (0.19, 0.005, 0.21), mat=1)
box(bm, (0, 0.06, 0.08), (0.03, 0.12, 0.16), rot=Matrix.Rotation(math.radians(-25), 4, "X"), mat=0)  # stand
make_object("PhotoFrame", bm, [frame, photo])
export("photo_frame")

reset()
cover = material("DiaryCover", (0.2, 0.12, 0.08))
pages = material("Pages", (0.75, 0.7, 0.6))
bm = bmesh.new()
box(bm, (0, 0, 0.012), (0.16, 0.22, 0.024), mat=0)
box(bm, (0.005, 0, 0.012), (0.15, 0.21, 0.018), mat=1)
make_object("Diary", bm, [cover, pages])
export("diary")

reset()
cwood = material("CrateWood", (0.42, 0.33, 0.2))
bm = bmesh.new()
box(bm, (0, 0, 0.35), (0.7, 0.7, 0.7))
make_object("Crate-col", bm, [cwood])
export("crate")
