"""Builds the topside models for Tether: the sinkhole and the camp round it.

Run:
  blender --background --python tools/blender/make_topside.py -- <out_dir> [<blend_dir>]

  sinkhole.glb       160 m of muddy ground round a ragged hole about 12 m
                     across, funnelling down to a throat 4.4 m across at
                     Godot y = -9 (centre at the origin). With collision.
  fence_panel.glb    a 3.5 m construction fence panel on two feet, along
                     Godot X. Collision box.
  floodlight.glb     a generator with a 6 m mast and four lamps facing Godot +Z
  winch_rig.glb      a tripod over the origin (legs 8 m out) with a pulley at
                     Godot y 5.9, and the winch drum on a skid at Godot
                     (2.6, 0, 13), the rope running from the drum up over the pulley
  pickup.glb         a pickup truck facing Godot -Z, headlights lit. Collision.
  camp_table.glb     a folding table: thermos, radio, a coil of rope, a helmet
  photo_board.glb    a board on an easel: six photographs and a map, facing Godot +Z
  headframe.glb      the old mine's headframe, 24 m of steel lattice and a wheel
  cottage.glb        a small mining cottage, one window lit, facing Godot +Z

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





def noise1(a, seed, octaves=3):
    v = 0.0
    for o in range(octaves):
        f = 2 ** o
        v += math.sin(a * f * 3 + seed * 1.7 + o) * math.cos(a * f * 2.1 + seed) / f
    return v


# --- The sinkhole ------------------------------------------------------------------------------
reset()
mud = material("Mud", (0.22, 0.18, 0.13), rough=1.0)
rock = material("HoleRock", (0.2, 0.19, 0.17), rough=1.0)
grass = material("DeadGrass", (0.25, 0.25, 0.16), rough=1.0)
N = 48
rim = [6.0 + 1.3 * noise1(2 * math.pi * k / N, 3) for k in range(N)]
bm = bmesh.new()
rings = []
# Ground rings outward from the rim, then funnel rings down to the throat.
radii = [0.0, 0.3, 0.8, 1.6, 3.0, 5.0, 8.0, 12.0, 18.0, 26.0, 38.0, 55.0, 80.0]
for j, extra in enumerate(radii):
    ring = []
    for k in range(N):
        a = 2 * math.pi * k / N
        r = rim[k] + extra
        h = 0.0
        if extra > 0.0:
            h = 0.25 * noise1(a * 2 + extra * 0.2, 7) + 0.004 * extra * extra * 0.05
            if extra < 2.0:
                h += 0.35 * (1 - extra / 2.0)       # a lip of thrown-up earth
        ring.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r, h)))
    rings.append(ring)
funnel = []
for j, (t, depth) in enumerate(((0.35, -1.6), (0.65, -4.0), (0.85, -6.5), (1.0, -9.0))):
    ring = []
    for k in range(N):
        a = 2 * math.pi * k / N
        r = rim[k] + (2.2 - rim[k]) * t + 0.25 * noise1(a * 5 + j, 11)
        ring.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r, depth + 0.3 * noise1(a * 3, j))))
    funnel.append(ring)


def band(inner, outer, mat):
    for k in range(N):
        k2 = (k + 1) % N
        f = bm.faces.new((outer[k], outer[k2], inner[k2], inner[k]))
        f.material_index = mat


for j in range(len(rings) - 1):
    band(rings[j], rings[j + 1], 0 if j < 6 else 2)
seq = [rings[0]] + funnel
for j in range(len(seq) - 1):
    band(seq[j + 1], seq[j], 1)
obj = make_object("Sinkhole-col", bm, [mud, rock, grass])
export("sinkhole")

# --- Fence panel -------------------------------------------------------------------------------
reset()
steel = material("FenceSteel", (0.5, 0.5, 0.48), metallic=0.6, rough=0.5)
foot = material("FenceFoot", (0.35, 0.33, 0.3), rough=1.0)
sign = material("FenceSign", (0.85, 0.65, 0.1), rough=0.8)
bm = bmesh.new()
for x in (-1.75, 1.75):
    cyl(bm, (x, 0, 0.12), (x, 0, 2.0), 0.022, segs=6, mat=0)
    box(bm, (x, 0, 0.07), (0.6, 0.2, 0.14), mat=1)
for z in (0.15, 1.98):
    cyl(bm, (-1.75, 0, z), (1.75, 0, z), 0.02, segs=6, mat=0)
x = -1.55
while x < 1.6:
    box(bm, (x, 0, 1.06), (0.008, 0.008, 1.8), mat=0)
    x += 0.2
z = 0.35
while z < 1.9:
    box(bm, (0, 0, z), (3.5, 0.008, 0.008), mat=0)
    z += 0.2
if True:
    box(bm, (0.6, -0.02, 1.3), (0.6, 0.01, 0.4), mat=2)
make_object("FencePanel", bm, [steel, foot, sign])
colonly_box("FencePanelCol", (0, 0, 1.0), (3.6, 0.12, 2.0))
export("fence_panel")

# --- Floodlight tower ------------------------------------------------------------------------
reset()
yellow = material("GenYellow", (0.7, 0.55, 0.1), rough=0.6)
steel = material("MastSteel", (0.4, 0.4, 0.38), metallic=0.6, rough=0.5)
lamp = emissive("FloodLamp", (1.0, 0.97, 0.88), 4.0)
dark = material("LampBack", (0.1, 0.1, 0.1), rough=0.6)
bm = bmesh.new()
box(bm, (0, 0, 0.55), (1.4, 0.9, 1.0), mat=0)
for x in (-0.5, 0.5):
    cyl(bm, (x, -0.45, 0.25), (x, -0.6, 0.25), 0.25, segs=8, mat=3)
cyl(bm, (0, 0.2, 1.0), (0, 0.2, 6.2), 0.07, segs=6, mat=1)
box(bm, (0, 0.2, 6.2), (1.6, 0.08, 0.08), mat=1)
for x in (-0.6, -0.2, 0.2, 0.6):
    box(bm, (x, 0.12, 6.0), (0.34, 0.2, 0.28), mat=3)
    poly(bm, [(x - 0.15, 0.015, 5.88), (x + 0.15, 0.015, 5.88), (x + 0.15, 0.015, 6.12), (x - 0.15, 0.015, 6.12)], 2)
make_object("Floodlight", bm, [yellow, steel, lamp, dark])
colonly_box("FloodlightCol", (0, 0, 0.55), (1.4, 0.9, 1.1))
export("floodlight")

# --- Winch rig --------------------------------------------------------------------------------
reset()
steel = material("RigSteel", (0.55, 0.3, 0.08), metallic=0.5, rough=0.6)
drum_m = material("DrumSteel", (0.3, 0.3, 0.3), metallic=0.7, rough=0.4)
rope_m = material("RigRope", (0.75, 0.35, 0.12), rough=0.9)
box_m = material("WinchBox", (0.65, 0.5, 0.1), rough=0.6)
bm = bmesh.new()
top = Vector((0, 0, 6.2))
for k in range(3):
    a = 2 * math.pi * k / 3 + math.pi / 2
    cyl(bm, (math.cos(a) * 8.0, math.sin(a) * 8.0, 0), top, 0.09, segs=6, mat=0)
cyl(bm, (-0.12, 0, 5.9), (0.12, 0, 5.9), 0.3, segs=12, mat=1)            # pulley
box(bm, (0, 0, 6.15), (0.3, 0.14, 0.3), mat=0)
# Winch skid at Blender (2.6, -13): Godot (2.6, 0, 13), outside the fence.
SX, SY = 2.6, -13.0
box(bm, (SX, SY, 0.08), (1.4, 1.0, 0.16), mat=0)
box(bm, (SX - 0.5, SY, 0.5), (0.4, 0.6, 0.7), mat=3)
cyl(bm, (SX - 0.25, SY, 0.55), (SX + 0.55, SY, 0.55), 0.3, segs=12, mat=1)
cyl(bm, (SX - 0.2, SY, 0.55), (SX + 0.5, SY, 0.55), 0.34, segs=12, mat=2)   # rope on the drum
for x in (-0.3, 0.6):
    box(bm, (SX + x, SY, 0.45), (0.06, 0.8, 0.7), mat=0)
cyl(bm, (SX + 0.15, SY + 0.2, 0.85), (0.0, -0.12, 5.75), 0.022, segs=4, mat=2)   # up to the pulley
make_object("WinchRig", bm, [steel, drum_m, rope_m, box_m])
colonly_box("WinchSkidCol", (2.6, -13.0, 0.5), (1.4, 1.0, 1.0))
export("winch_rig")

# --- Pickup truck ----------------------------------------------------------------------------
reset()
paint = material("TruckPaint", (0.32, 0.12, 0.08), metallic=0.3, rough=0.5)
tyre = material("Tyre", (0.05, 0.05, 0.05), rough=0.9)
glass = material("TruckGlass", (0.08, 0.1, 0.12), metallic=0.2, rough=0.1)
head = emissive("Headlight", (1.0, 0.95, 0.8), 3.0)
bm = bmesh.new()
box(bm, (0, 0.0, 0.75), (1.9, 5.2, 0.6), mat=0)                       # body (long along Y)
box(bm, (0, 0.6, 1.4), (1.8, 1.7, 0.75), mat=0)                       # cab
poly(bm, [(-0.82, 1.455, 1.15), (0.82, 1.455, 1.15), (0.78, 1.455, 1.7), (-0.78, 1.455, 1.7)], 2)
for x in (-0.91, 0.91):
    poly(bm, [(x, 0.0, 1.2), (x, 1.3, 1.2), (x, 1.3, 1.65), (x, 0.0, 1.65)], 2)
for x in (-0.95, 0.95):
    for y in (-1.6, 1.7):
        cyl(bm, (x - 0.15 * (x > 0) + 0.0, y, 0.38), (x + 0.15 * (x < 0), y, 0.38), 0.38, segs=10, mat=1)
for x in (-0.65, 0.65):
    poly(bm, [(x - 0.18, 2.605, 0.8), (x + 0.18, 2.605, 0.8), (x + 0.18, 2.605, 0.95), (x - 0.18, 2.605, 0.95)], 3)
make_object("Pickup", bm, [paint, tyre, glass, head])
colonly_box("PickupCol", (0, 0, 0.9), (2.0, 5.3, 1.6))
export("pickup")

# --- Camp table ------------------------------------------------------------------------------
reset()
top_m = material("TableTop", (0.6, 0.58, 0.52), rough=0.8)
leg = material("TableLeg", (0.3, 0.3, 0.3), metallic=0.6, rough=0.5)
green = material("Thermos", (0.15, 0.3, 0.2), metallic=0.4, rough=0.5)
radio = material("RadioBody", (0.12, 0.12, 0.12), rough=0.6)
rope_m = material("CoilRope", (0.75, 0.35, 0.12), rough=0.9)
helmet = material("Helmet", (0.85, 0.75, 0.1), rough=0.5)
bm = bmesh.new()
box(bm, (0, 0, 0.74), (1.8, 0.8, 0.04), mat=0)
for x in (-0.8, 0.8):
    for y in (-0.33, 0.33):
        cyl(bm, (x, y, 0), (x, y, 0.72), 0.02, segs=4, mat=1)
cyl(bm, (-0.6, 0.1, 0.76), (-0.6, 0.1, 1.06), 0.05, segs=8, mat=2)
box(bm, (-0.25, -0.1, 0.84), (0.1, 0.06, 0.18), mat=3)
cyl(bm, (-0.22, -0.1, 0.93), (-0.22, -0.1, 1.15), 0.006, segs=4, mat=3)
for k in range(12):
    a = 2 * math.pi * k / 12
    a2 = 2 * math.pi * (k + 1) / 12
    cyl(bm, (0.35 + math.cos(a) * 0.2, 0.05 + math.sin(a) * 0.2, 0.79),
        (0.35 + math.cos(a2) * 0.2, 0.05 + math.sin(a2) * 0.2, 0.79), 0.03, segs=4, mat=4)
cyl(bm, (0.72, -0.15, 0.76), (0.72, -0.15, 0.9), 0.15, 0.12, segs=10, mat=5)
make_object("CampTable", bm, [top_m, leg, green, radio, rope_m, helmet])
colonly_box("CampTableCol", (0, 0, 0.4), (1.8, 0.8, 0.8))
export("camp_table")

# --- Photo board --------------------------------------------------------------------------------
reset()
cork = material("Cork", (0.5, 0.36, 0.22), rough=1.0)
wood = material("EaselWood", (0.35, 0.24, 0.14), rough=0.9)
paper = material("PhotoPaper", (0.85, 0.83, 0.78), rough=0.7)
photo = material("PhotoDark", (0.22, 0.2, 0.18), rough=0.5)
mapm = material("MapPaper", (0.7, 0.68, 0.55), rough=0.8)
bm = bmesh.new()
box(bm, (0, 0, 1.45), (1.3, 0.04, 0.95), mat=0)
for x in (-0.5, 0.5):
    cyl(bm, (x, -0.1, 0), (x * 0.8, 0.02, 1.95), 0.025, segs=4, mat=1)
cyl(bm, (0, 0.5, 0), (0, 0.03, 1.8), 0.025, segs=4, mat=1)
for i in range(6):
    cx = -0.42 + (i % 3) * 0.3
    cz = 1.68 - (i // 3) * 0.38
    box(bm, (cx, -0.025, cz), (0.22, 0.008, 0.28), mat=2)
    box(bm, (cx, -0.03, cz + 0.02), (0.18, 0.006, 0.2), mat=3)
box(bm, (0.45, -0.025, 1.45), (0.3, 0.008, 0.7), mat=4)
make_object("PhotoBoard", bm, [cork, wood, paper, photo, mapm])
export("photo_board")

# --- Headframe ---------------------------------------------------------------------------------
reset()
rust = material("HeadframeRust", (0.25, 0.14, 0.09), metallic=0.5, rough=0.8)
bm = bmesh.new()
H = 24.0
legs = [(-3, -3), (3, -3), (3, 3), (-3, 3)]
for x, y in legs:
    cyl(bm, (x, y, 0), (x * 0.4, y * 0.4, H), 0.18, segs=6, mat=0)
z = 3.0
while z < H:
    s = 1 - 0.6 * z / H
    for k in range(4):
        (x1, y1), (x2, y2) = legs[k], legs[(k + 1) % 4]
        cyl(bm, (x1 * s, y1 * s, z), (x2 * s, y2 * s, z), 0.08, segs=4, mat=0)
        s2 = 1 - 0.6 * (z + 3) / H
        cyl(bm, (x1 * s, y1 * s, z), (x2 * s2, y2 * s2, min(z + 3, H)), 0.06, segs=4, mat=0)
    z += 3.0
cyl(bm, (-0.3, 0, H + 1.6), (0.3, 0, H + 1.6), 2.2, segs=16, mat=0)
cyl(bm, (0, 4, 0), (0, 0.5, H - 2), 0.25, segs=6, mat=0)
make_object("Headframe", bm, [rust])
export("headframe")

# --- Cottage -----------------------------------------------------------------------------------
reset()
boards = material("CottageBoards", (0.3, 0.28, 0.25), rough=1.0)
roof = material("CottageRoof", (0.15, 0.14, 0.14), rough=0.9)
window = emissive("CottageWindow", (1.0, 0.75, 0.4), 1.2)
dark = material("CottageDark", (0.03, 0.03, 0.04), rough=0.4)
bm = bmesh.new()
box(bm, (0, 0, 1.5), (6, 5, 3), mat=0)
v = box(bm, (0, 0, 3.0), (6.4, 5.4, 0.1), mat=1)
for sgn in (-1, 1):
    poly(bm, [(-3.2, sgn * 2.7, 3.0), (3.2, sgn * 2.7, 3.0), (3.2, 0, 4.8), (-3.2, 0, 4.8)], 1)
for sgn in (-1, 1):
    poly(bm, [(sgn * 3.0, -2.5, 3.0), (sgn * 3.0, 2.5, 3.0), (sgn * 3.0, 0, 4.6)], 0)
poly(bm, [(-1.8, -2.51, 1.0), (-0.8, -2.51, 1.0), (-0.8, -2.51, 2.0), (-1.8, -2.51, 2.0)], 2)
poly(bm, [(0.8, -2.51, 1.0), (1.8, -2.51, 1.0), (1.8, -2.51, 2.0), (0.8, -2.51, 2.0)], 3)
poly(bm, [(-0.4, -2.51, 0.0), (0.4, -2.51, 0.0), (0.4, -2.51, 2.0), (-0.4, -2.51, 2.0)], 3)
cyl(bm, (2, 1, 3.5), (2, 1, 5.4), 0.3, segs=4, mat=0)
make_object("Cottage", bm, [boards, roof, window, dark])
colonly_box("CottageCol", (0, 0, 1.5), (6, 5, 3))
export("cottage")
