"""Builds the Violet world's models and exports one .glb each.

Run:
  blender --background --python tools/blender/make_violet_world.py -- <out_dir> [<blend_dir>]

  tower_shell.glb   the X.E.A. Research Partners tower from 6 m to 150 m:
                    40 x 40 m, front toward Blender -Y (Godot +Z), outward
                    faces only so floors built inside see out. "Shell", "Sign"
  block_a/b/c.glb   overgrown city blocks with a "-colonly" box each
  car.glb           the drivable car: forward is Godot -Z, driver on the left
  car_wreck.glb     a dead one, rusted, sunk, overgrown (with collision)
  lift_cab.glb      "Cab", "DoorL", "DoorR"; doorway toward Godot +Z
  lift_doors.glb    landing doors: "Frame", "DoorL", "DoorR" in the wall plane
  recovery_tube.glb "Tube", "Glass", "Fluid" (glass and fluid get see-through
                    materials in the level), collision
  office_desk.glb, partition.glb, reception_desk.glb, terminal.glb,
  breaker_box.glb ("Box", "Lever" pivoting at its base), street_lamp.glb, tree.glb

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
rng = random.Random(1974)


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


def text_object(name, body, size, extrude, location, rot_x=90.0, mat=None):
    """A text object turned into a plain mesh (exports like any other)."""
    curve = bpy.data.curves.new(name, type="FONT")
    curve.body = body
    curve.size = size
    curve.extrude = extrude
    curve.align_x = "CENTER"
    obj = bpy.data.objects.new(name + "_txt", curve)
    bpy.context.scene.collection.objects.link(obj)
    deps = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(deps))
    bpy.data.objects.remove(obj)
    if mat:
        mesh.materials.append(mat)
    out = bpy.data.objects.new(name, mesh)
    out.location = location
    out.rotation_euler = (math.radians(rot_x), 0, 0)
    bpy.context.scene.collection.objects.link(out)
    return out


def colonly_box(name, center, size):
    bm = bmesh.new()
    box(bm, center, size)
    make_object(name + "-colonly", bm, [])


def vine_strips(bm, x0, x1, y, z_top, n, length=(2.0, 6.0), mat=0, facing=-1):
    """Hanging strips down a wall at y (Blender), both sides drawn."""
    for i in range(n):
        x = rng.uniform(x0, x1)
        w = rng.uniform(0.3, 0.9)
        l = rng.uniform(*length)
        yy = y + facing * 0.05
        pts = [(x - w / 2, yy, z_top), (x + w / 2, yy, z_top), (x + w * 0.3, yy, z_top - l), (x - w * 0.3, yy, z_top - l * 0.9)]
        poly(bm, pts, mat)
        poly(bm, list(reversed(pts)), mat)


concrete = lambda: material("Concrete", (0.42, 0.4, 0.42))  # noqa: E731


# --- X.E.A. tower shell ----------------------------------------------------------------
# 40 x 40 m, front toward Blender -Y (Godot +Z). From 6 m up (the lobby below is
# built in the level) to 150 m. Only outward faces: the floors built inside it
# see out through the windows.
reset()
glass_m = material("TowerGlass", (0.08, 0.07, 0.11), metallic=0.5, rough=0.3)
band_m = material("TowerBand", (0.5, 0.48, 0.52))
vine_m = material("Vine", (0.16, 0.26, 0.12))
sign_m = emissive("SignViolet", (0.55, 0.3, 0.75), 0.6)
bm = bmesh.new()
HW, Z0, Z1 = 20.0, 6.0, 150.0


def ring_faces(bm, hw, z0, z1, mat):
    """Four outward wall quads around the footprint (no top or bottom)."""
    c = [(-hw, -hw), (hw, -hw), (hw, hw), (-hw, hw)]
    for i in range(4):
        (ax, ay), (bx, by) = c[i], c[(i + 1) % 4]
        poly(bm, [(ax, ay, z0), (bx, by, z0), (bx, by, z1), (ax, ay, z1)], mat)


ring_faces(bm, HW, Z0, Z1, 0)
z = Z0
while z < Z1 - 1:
    # A spandrel band: a proud ring of four outward quads plus its top and underside lips.
    hw = HW + 0.25
    ring_faces(bm, hw, z, z + 0.9, 1)
    for (a, b) in (((-hw, -hw), (hw, -hw)), ((hw, -hw), (hw, hw)), ((hw, hw), (-hw, hw)), ((-hw, hw), (-hw, -hw))):
        (ax, ay), (bx, by) = a, b
        ia = (ax * HW / hw, ay * HW / hw)
        ib = (bx * HW / hw, by * HW / hw)
        poly(bm, [(ia[0], ia[1], z + 0.9), (ib[0], ib[1], z + 0.9), (bx, by, z + 0.9), (ax, ay, z + 0.9)], 1)
        poly(bm, [(ax, ay, z), (bx, by, z), (ib[0], ib[1], z), (ia[0], ia[1], z)], 1)
    z += 3.2
# Mullions every 4 m.
for k in range(-4, 5):
    for (cx, cy, sx, sy) in ((k * 4.0, -HW - 0.15, 0.3, 0.3), (k * 4.0, HW + 0.15, 0.3, 0.3),
                             (-HW - 0.15, k * 4.0, 0.3, 0.3), (HW + 0.15, k * 4.0, 0.3, 0.3)):
        box(bm, (cx, cy, (Z0 + Z1) / 2), (sx, sy, Z1 - Z0), mat=1)
# Crown: a roof, a setback and a mast.
box(bm, (0, 0, Z1 + 0.3), (40.6, 40.6, 0.6), mat=1)
box(bm, (0, 0, Z1 + 4.0), (24, 24, 7.0), mat=1)
cyl(bm, (0, 0, Z1 + 7.5), (0, 0, Z1 + 30), 0.4, 0.12, segs=6, mat=1)
vine_strips(bm, -HW, HW, -HW - 0.3, 40, 26, (6, 30), mat=2)
vine_strips(bm, -HW, HW, HW + 0.3, 30, 14, (5, 22), mat=2, facing=1)
make_object("Shell", bm, [glass_m, band_m, vine_m])
text_object("Sign", "X.E.A.", 7.0, 0.3, (0, -HW - 0.6, Z1 - 12), mat=sign_m)
export("tower_shell")


# --- City blocks ---------------------------------------------------------------------------
def building(name, w, d, h, seed, vines=12):
    reset()
    r = random.Random(seed)
    wall_m = material("BlockWall", (0.38 + r.uniform(-0.05, 0.05), 0.34, 0.37))
    win_m = material("BlockWindow", (0.05, 0.05, 0.07), metallic=0.4, rough=0.3)
    shop_m = material("Storefront", (0.08, 0.07, 0.08))
    vine_m = material("Vine", (0.17, 0.27, 0.12))
    bm = bmesh.new()
    box(bm, (0, 0, h / 2), (w, d, h), mat=0)
    box(bm, (0, 0, h + 0.5), (w + 0.4, d + 0.4, 1.0), mat=0)  # parapet
    faces = [((-w / 2, -d / 2), (w / 2, -d / 2), (0, -1)), ((w / 2, d / 2), (-w / 2, d / 2), (0, 1)),
             ((w / 2, -d / 2), (w / 2, d / 2), (1, 0)), ((-w / 2, d / 2), (-w / 2, -d / 2), (-1, 0))]
    for (a, b, n) in faces:
        a, b = Vector((*a, 0)), Vector((*b, 0))
        u = (b - a).normalized()
        nv = Vector((*n, 0)) * 0.03
        length = (b - a).length
        # Storefront band at street level.
        p0, p1 = a + u * 0.6 + nv, b - u * 0.6 + nv
        poly(bm, [(p0.x, p0.y, 0.2), (p1.x, p1.y, 0.2), (p1.x, p1.y, 3.4), (p0.x, p0.y, 3.4)], 2)
        cols = max(1, int(length / 2.6))
        zz = 4.6
        while zz + 1.8 < h:
            for c in range(cols):
                if r.random() < 0.06:
                    continue
                s = (c + 0.5) * length / cols
                q0 = a + u * (s - 0.65) + nv
                q1 = a + u * (s + 0.65) + nv
                poly(bm, [(q0.x, q0.y, zz), (q1.x, q1.y, zz), (q1.x, q1.y, zz + 1.6), (q0.x, q0.y, zz + 1.6)], 1)
            zz += 3.2
    for k in range(vines):
        side = r.choice(faces)
        a, b = Vector((*side[0], 0)), Vector((*side[1], 0))
        t = r.uniform(0.05, 0.95)
        p = a + (b - a) * t + Vector((*side[2], 0)) * 0.08
        wv, lv = r.uniform(0.6, 1.6), r.uniform(4, min(h - 2, 18))
        u = (b - a).normalized()
        top = r.uniform(max(lv, h * 0.4), h)
        pts = [(p - u * wv).to_tuple()[:2] + (top,), (p + u * wv).to_tuple()[:2] + (top,),
               (p + u * wv * 0.4).to_tuple()[:2] + (top - lv,), (p - u * wv * 0.3).to_tuple()[:2] + (top - lv * 0.9,)]
        poly(bm, pts, 3)
        poly(bm, list(reversed(pts)), 3)
    make_object(name, bm, [wall_m, win_m, shop_m, vine_m])
    colonly_box(name, (0, 0, h / 2), (w, d, h))
    export(name.lower())


building("Block_A", 18, 18, 34, 1)
building("Block_B", 16, 26, 52, 2, vines=18)
building("Block_C", 24, 14, 22, 3, vines=10)


# --- Car (and a wreck of one) ---------------------------------------------------------
# Forward is Blender +Y (Godot -Z). The driver sits on the left (Godot -X).
def car(name, wreck):
    reset()
    paint = material("CarPaint", (0.38, 0.12, 0.3) if not wreck else (0.3, 0.2, 0.16), metallic=0.3, rough=0.7)
    chrome = material("Chrome", (0.55, 0.55, 0.58), metallic=0.8, rough=0.35)
    tyre = material("Tyre", (0.07, 0.07, 0.07))
    trim = material("Interior", (0.16, 0.12, 0.12))
    lamp = emissive("Headlamp", (0.9, 0.85, 0.6), 0.0 if wreck else 1.5)
    vine = material("Vine", (0.17, 0.27, 0.12))
    bm = bmesh.new()
    sink = 0.15 if wreck else 0.0
    box(bm, (0, 0, 0.62 - sink), (1.8, 4.7, 0.56), mat=0)                 # body
    box(bm, (0, 1.55, 0.93 - sink), (1.76, 1.5, 0.08), mat=0)             # hood top
    box(bm, (0, -1.85, 0.93 - sink), (1.76, 1.0, 0.08), mat=0)            # trunk lid
    for x in (-0.85, 0.85):                                                # pillars
        for (y0, y1) in ((0.75, 0.45), (-0.35, -0.35), (-1.3, -1.05)):
            cyl(bm, (x, y0, 0.95 - sink), (x, y1, 1.42 - sink), 0.04, segs=4, mat=0)
    if wreck:
        poly(bm, [(-0.85, 0.45, 1.3), (0.85, 0.45, 1.42), (0.85, -1.05, 1.36), (-0.85, -1.05, 1.24)], 0)
    else:
        box(bm, (0, -0.3, 1.44), (1.74, 1.5, 0.06), mat=0)                 # roof
    box(bm, (0, 0.62, 1.0 - sink), (1.6, 0.3, 0.2), mat=3)                 # dashboard
    box(bm, (0, -0.15, 0.72 - sink), (1.6, 0.55, 0.16), mat=3)             # front bench
    box(bm, (0, -0.45, 0.98 - sink), (1.6, 0.12, 0.5), mat=3)
    box(bm, (0, -1.15, 0.72 - sink), (1.6, 0.55, 0.16), mat=3)             # back bench
    cyl(bm, (-0.4, 0.42, 1.03 - sink), (-0.4, 0.46, 1.09 - sink), 0.18, segs=10, mat=3)  # wheel
    for y in (2.38, -2.38):                                                # bumpers
        box(bm, (0, y, 0.45 - sink), (1.86, 0.1, 0.14), mat=1)
    for x in (-0.62, 0.62):
        box(bm, (x, 2.36, 0.72 - sink), (0.3, 0.04, 0.16), mat=4)          # headlamps
    r = 0.22 if wreck else 0.33
    for (x, y) in ((-0.92, 1.45), (0.92, 1.45), (-0.92, -1.45), (0.92, -1.45)):
        cyl(bm, (x - 0.11, y, r), (x + 0.11, y, r), r, segs=8, mat=2)
    if wreck:
        vine_strips(bm, -0.9, 0.9, 2.4, 0.95, 4, (0.3, 0.7), mat=5, facing=1)
    make_object(name, bm, [paint, chrome, tyre, trim, lamp, vine])
    if wreck:
        colonly_box(name, (0, 0, 0.7), (1.8, 4.7, 1.3))
    export(name.lower())


car("Car", False)
car("Car_Wreck", True)


# --- Lift cab and landing doors -----------------------------------------------------------
# Cab: 2.2 wide, 2.0 deep, 2.6 high; the doorway faces Blender -Y (Godot +Z).
reset()
steel = material("LiftSteel", (0.45, 0.43, 0.46), metallic=0.6, rough=0.45)
panel_m = material("LiftPanel", (0.22, 0.2, 0.24), metallic=0.4, rough=0.5)
floor_m = material("LiftFloor", (0.18, 0.16, 0.17))
light_m = emissive("LiftLight", (0.95, 0.9, 0.8), 1.2)
bm = bmesh.new()
box(bm, (0, 0, 0.05), (2.2, 2.0, 0.1), mat=2)
box(bm, (0, 0, 2.6), (2.2, 2.0, 0.08), mat=0)
box(bm, (0, 0.98, 1.3), (2.2, 0.06, 2.6), mat=0)
for x in (-1.08, 1.08):
    box(bm, (x, 0, 1.3), (0.06, 2.0, 2.6), mat=0)
for x in (-0.85, 0.85):                                   # front wall either side of the 1.2 m doorway
    box(bm, (x, -0.98, 1.3), (0.5, 0.06, 2.6), mat=0)
box(bm, (0, -0.98, 2.4), (1.2, 0.06, 0.4), mat=0)
box(bm, (0, 0.9, 0.95), (1.9, 0.06, 0.05), mat=1)         # handrail
box(bm, (0.78, -0.93, 1.25), (0.22, 0.03, 0.5), mat=1)    # button panel, right of the door
box(bm, (0, 0, 2.55), (0.9, 0.5, 0.04), mat=3)            # ceiling light
make_object("Cab", bm, [steel, panel_m, floor_m, light_m])
for name, x in (("DoorL", -0.3), ("DoorR", 0.3)):
    bm = bmesh.new()
    box(bm, (0, 0, 1.1), (0.6, 0.04, 2.2), mat=0)
    make_object(name, bm, [steel], location=(x, -1.03, 0))
export("lift_cab")

reset()
steel = material("LiftSteel", (0.45, 0.43, 0.46), metallic=0.6, rough=0.45)
frame_m = material("LiftFrame", (0.3, 0.28, 0.3), metallic=0.5, rough=0.5)
bm = bmesh.new()
for x in (-0.68, 0.68):
    box(bm, (x, -0.04, 1.15), (0.16, 0.12, 2.3), mat=1)
box(bm, (0, -0.04, 2.36), (1.52, 0.12, 0.16), mat=1)
box(bm, (0, -0.04, 2.62), (0.5, 0.06, 0.2), mat=1)        # indicator plate
make_object("Frame", bm, [steel, frame_m])
for name, x in (("DoorL", -0.3), ("DoorR", 0.3)):
    bm = bmesh.new()
    box(bm, (0, 0, 1.1), (0.6, 0.04, 2.2), mat=0)
    make_object(name, bm, [steel], location=(x, 0.0, 0))
export("lift_doors")


# --- Recovery tube ---------------------------------------------------------------------
reset()
metal = material("TubeMetal", (0.3, 0.3, 0.33), metallic=0.6, rough=0.5)
plate = material("TubePlate", (0.6, 0.58, 0.5))
glass = material("TubeGlass", (0.6, 0.5, 0.75))
fluid = material("TubeFluid", (0.35, 0.18, 0.45))
bm = bmesh.new()
cyl(bm, (0, 0, 0), (0, 0, 0.35), 0.75, segs=10, mat=0)
cyl(bm, (0, 0, 2.55), (0, 0, 2.85), 0.75, segs=10, mat=0)
for a in (0.0, 2.1, 4.2):
    cyl(bm, (math.cos(a) * 0.45, math.sin(a) * 0.45, 2.85), (math.cos(a) * 0.45, math.sin(a) * 0.45, 3.6), 0.07, segs=5, mat=0)
box(bm, (0, -0.76, 0.2), (0.3, 0.02, 0.14), mat=1)
make_object("Tube", bm, [metal, plate])
bm = bmesh.new()
cyl(bm, (0, 0, 0.35), (0, 0, 2.55), 0.6, segs=10, mat=0)
make_object("Glass", bm, [glass])
bm = bmesh.new()
cyl(bm, (0, 0, 0.36), (0, 0, 2.1), 0.57, segs=10, mat=0)
make_object("Fluid", bm, [fluid])
bm = bmesh.new()
cyl(bm, (0, 0, 0), (0, 0, 2.85), 0.75, segs=8)
make_object("Tube-colonly", bm, [])
export("recovery_tube")


# --- Office: desk, partition, reception, terminal, breaker -----------------------------------
reset()
wood = material("DeskTop", (0.4, 0.34, 0.28))
metal = material("DeskMetal", (0.3, 0.3, 0.32), metallic=0.5)
beige = material("Beige", (0.62, 0.58, 0.48))
screen = material("Screen", (0.05, 0.07, 0.06), rough=0.2)
bm = bmesh.new()
box(bm, (0, 0, 0.74), (1.6, 0.8, 0.04), mat=0)
for x in (-0.76, 0.76):
    box(bm, (x, 0, 0.37), (0.04, 0.76, 0.74), mat=1)
box(bm, (0, 0.38, 0.45), (1.5, 0.03, 0.5), mat=1)
box(bm, (0.2, 0.15, 0.95), (0.42, 0.4, 0.38), mat=2)       # CRT, screen toward the chair (Blender -Y)
box(bm, (0.2, -0.051, 0.96), (0.32, 0.01, 0.26), mat=3)
box(bm, (0.2, -0.2, 0.77), (0.45, 0.16, 0.03), mat=2)      # keyboard
box(bm, (0, -0.75, 0.46), (0.48, 0.46, 0.06), mat=1)       # chair
box(bm, (0, -0.98, 0.75), (0.46, 0.05, 0.55), mat=1)
cyl(bm, (0, -0.75, 0.05), (0, -0.75, 0.44), 0.03, segs=4, mat=1)
make_object("Desk", bm, [wood, metal, beige, screen])
colonly_box("Desk", (0, 0, 0.4), (1.6, 0.8, 0.8))
export("office_desk")

reset()
fabric = material("Partition", (0.32, 0.33, 0.4))
bm = bmesh.new()
box(bm, (0, 0, 0.78), (2.0, 0.06, 1.5))
make_object("Partition", bm, [fabric])
colonly_box("Partition", (0, 0, 0.78), (2.0, 0.06, 1.5))
export("partition")

reset()
stone = material("Reception", (0.5, 0.48, 0.52))
dark = material("ReceptionTop", (0.12, 0.1, 0.14))
sign_m = emissive("SignViolet", (0.55, 0.3, 0.75), 0.4)
bm = bmesh.new()
box(bm, (0, 0, 0.55), (4.0, 0.9, 1.1), mat=0)
box(bm, (0, 0, 1.12), (4.2, 1.0, 0.05), mat=1)
make_object("Reception", bm, [stone, dark])
colonly_box("Reception", (0, 0, 0.55), (4.0, 0.9, 1.1))
text_object("Logo", "X.E.A.", 0.45, 0.02, (0, -0.47, 0.4), mat=sign_m)
export("reception_desk")

reset()
beige = material("Beige", (0.62, 0.58, 0.48))
screen = emissive("ScreenOn", (0.25, 0.55, 0.35), 0.8)
bm = bmesh.new()
box(bm, (0, 0, 0.2), (0.42, 0.4, 0.38), mat=0)
box(bm, (0, -0.201, 0.21), (0.32, 0.01, 0.26), mat=1)
box(bm, (0, -0.32, 0.02), (0.45, 0.16, 0.03), mat=0)
make_object("Terminal", bm, [beige, screen])
export("terminal")

reset()
grey = material("BreakerGrey", (0.35, 0.37, 0.33), metallic=0.4, rough=0.6)
red = emissive("LED", (1.0, 0.1, 0.05), 3.0)
handle = material("Handle", (0.1, 0.1, 0.1))
bm = bmesh.new()
box(bm, (0, 0.1, 1.4), (0.6, 0.2, 0.8), mat=0)              # back to the wall at +Y
box(bm, (0.2, -0.005, 1.7), (0.04, 0.02, 0.04), mat=1)
make_object("Box", bm, [grey, red])
bm = bmesh.new()
box(bm, (0, -0.06, 0.15), (0.06, 0.06, 0.3), mat=0)          # lever, pivot at its base
box(bm, (0, -0.06, 0.32), (0.2, 0.08, 0.06), mat=0)
make_object("Lever", bm, [handle], location=(0, 0, 1.3))
export("breaker_box")


# --- Street: lamp, tree ---------------------------------------------------------------------
reset()
pole = material("LampPole", (0.22, 0.22, 0.24), metallic=0.5)
bulb = material("LampDead", (0.4, 0.4, 0.36))
bm = bmesh.new()
cyl(bm, (0, 0, 0), (0, 0, 7.0), 0.1, 0.07, segs=6, mat=0)
cyl(bm, (0, 0, 6.9), (1.6, 0, 7.2), 0.05, segs=4, mat=0)
box(bm, (1.7, 0, 7.1), (0.6, 0.25, 0.12), mat=1)
make_object("Lamp", bm, [pole, bulb])
colonly_box("Lamp", (0, 0, 3.5), (0.2, 0.2, 7.0))
export("street_lamp")

reset()
bark = material("Bark", (0.25, 0.2, 0.16))
leaf = material("Leaves", (0.18, 0.3, 0.14))
bm = bmesh.new()
cyl(bm, (0, 0, 0), (0, 0, 3.2), 0.25, 0.15, segs=6, mat=0)
for (x, y, z, r) in ((0, 0, 4.2, 1.9), (0.9, 0.4, 3.6, 1.3), (-0.8, -0.5, 3.8, 1.4)):
    ret = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)
    bmesh.ops.translate(bm, vec=(x, y, z), verts=ret["verts"])
    for f in {f for v in ret["verts"] for f in v.link_faces}:
        f.material_index = 1
make_object("Tree", bm, [bark, leaf])
colonly_box("Tree", (0, 0, 1.6), (0.5, 0.5, 3.2))
export("tree")
