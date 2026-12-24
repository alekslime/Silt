"""Builds the Red world's models and exports one .glb each.

Run:
  blender --background --python tools/blender/make_red_world.py -- <out_dir> [<blend_dir>]

  gate_pillar.glb     the gate: a stone column 10 m across and 160 m tall, ringed
                      with grooves and bands of symbols, with a shallow niche on
                      its Godot +Z face where the agent is fused into it and an
                      empty, disc-shaped socket where his chest would be
                      (socket centre at Godot (0, 1.35, 5.12)). No collision:
                      the level gives it a cylinder, so the mesh can turn.
  disc_relief.glb     one copy of the disc, 1.6 m across, facing Godot +Z, for
                      the thousands set into the chamber wall
  machine_block.glb   a machine-room cabinet: gauges, a valve wheel, pipes up
  pipe_run.glb        8 m of pipes along a ceiling, along Godot X
  gate_console.glb    a stone lectern with a CRT and three keys, screen facing
                      Godot +Z (screen centre at Godot (0, 1.42, 0.06))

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
rng = random.Random(1972)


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



# --- The gate pillar ------------------------------------------------------------------------
reset()
stone = material("GateStone", (0.32, 0.1, 0.08), rough=0.95)
band = material("GateBand", (0.2, 0.06, 0.05), rough=0.8)
glyph = emissive("GateGlyph", (0.9, 0.2, 0.1), 0.9)
dark = material("GateDark", (0.04, 0.01, 0.01), rough=0.5)
R, H = 5.0, 160.0
bm = bmesh.new()
cyl(bm, (0, 0, 0), (0, 0, H), R, segs=40, mat=0)
z = 4.0
while z < H:
    cyl(bm, (0, 0, z), (0, 0, z + 0.5), R + 0.12, segs=40, mat=1)          # grooves
    z += 6.0 + rng.random() * 3.0
for zb in (3.2, 9.5, 17.0, 26.0, 37.0, 51.0, 68.0):                        # bands of symbols
    n = 64
    for k in range(n):
        a = 2 * math.pi * k / n
        if abs(math.atan2(math.sin(a + math.pi / 2), math.cos(a + math.pi / 2))) < 0.25:
            continue                                                       # leave the niche clear
        w, h = 0.12 + rng.random() * 0.2, 0.25 + rng.random() * 0.4
        c = Vector((math.cos(a) * (R + 0.02), math.sin(a) * (R + 0.02), zb + rng.uniform(-0.3, 0.3)))
        box(bm, c, (w, 0.06, h), Matrix.Rotation(a + math.pi / 2, 4, "Z"), mat=2)
# The niche on the -Y face (Godot +Z): a frame round where he stands.
for x in (-0.75, 0.75):
    box(bm, (x, -R - 0.1, 1.35), (0.18, 0.3, 2.7), mat=1)
box(bm, (0, -R - 0.1, 2.75), (1.68, 0.3, 0.2), mat=1)
# The socket: a dark disc-shaped hollow ringed with symbols, at his chest.
cyl(bm, (0, -R - 0.08, 1.35), (0, -R - 0.13, 1.35), 0.11, segs=12, mat=3)
for k in range(10):
    a = 2 * math.pi * k / 10
    box(bm, (math.cos(a) * 0.15, -R - 0.13, 1.35 + math.sin(a) * 0.15), (0.03, 0.02, 0.03), mat=2)
make_object("GatePillar", bm, [stone, band, glyph, dark])
export("gate_pillar")

# --- A copy of the disc ------------------------------------------------------------------------
reset()
cinnabar = material("Cinnabar", (0.5, 0.08, 0.05), rough=0.6)
cut = emissive("DiscCut", (0.8, 0.15, 0.08), 0.6)
bm = bmesh.new()
cyl(bm, (0, 0, 0), (0, -0.08, 0), 0.8, segs=12, mat=0)
for r, n in ((0.6, 10), (0.32, 6)):
    for k in range(n):
        a = 2 * math.pi * (k + 0.5 * (n == 6)) / n
        box(bm, (math.cos(a) * r, -0.09, math.sin(a) * r), (0.1, 0.02, 0.06),
            Matrix.Rotation(-a, 4, "Y"), mat=1)
make_object("DiscRelief", bm, [cinnabar, cut])
export("disc_relief")

# --- Machine block ------------------------------------------------------------------------------
reset()
iron = material("MachIron", (0.22, 0.08, 0.06), metallic=0.6, rough=0.6)
copper = material("MachCopper", (0.45, 0.2, 0.1), metallic=0.8, rough=0.4)
lamp = emissive("MachLamp", (1.0, 0.25, 0.1), 2.0)
face = material("MachFace", (0.75, 0.68, 0.55), rough=0.6)
bm = bmesh.new()
box(bm, (0, 0, 1.1), (2.0, 1.0, 2.2), mat=0)
box(bm, (0, 0, 2.25), (2.1, 1.1, 0.1), mat=0)
for x in (-0.6, 0.0, 0.6):
    cyl(bm, (x, -0.5, 1.6), (x, -0.56, 1.6), 0.16, segs=10, mat=3)          # gauges
    box(bm, (x + 0.05, -0.57, 1.64), (0.1, 0.01, 0.015), mat=0)
for x in (-0.75, -0.55, 0.55, 0.75):
    box(bm, (x, -0.52, 1.15), (0.08, 0.04, 0.08), mat=2 if rng.random() < 0.6 else 0)
cyl(bm, (0, -0.5, 0.8), (0, -0.7, 0.8), 0.05, segs=6, mat=1)                # valve
for k in range(6):
    a = 2 * math.pi * k / 6
    cyl(bm, (0, -0.7, 0.8), (math.cos(a) * 0.3, -0.7, 0.8 + math.sin(a) * 0.3), 0.02, segs=4, mat=1)
cyl(bm, (0, -0.7, 0.8), (0, -0.72, 0.8), 0.32, 0.3, segs=12, mat=1)
for x in (-0.7, -0.35, 0.4, 0.75):                                          # pipes up
    cyl(bm, (x, 0.2, 2.2), (x, 0.2, 4.0), 0.09, segs=8, mat=1)
make_object("MachineBlock", bm, [iron, copper, lamp, face])
colonly_box("MachineBlockCol", (0, 0, 1.15), (2.1, 1.1, 2.3))
export("machine_block")

# --- Pipe run ------------------------------------------------------------------------------------
reset()
copper = material("PipeCopper", (0.45, 0.2, 0.1), metallic=0.8, rough=0.4)
iron = material("PipeIron", (0.2, 0.07, 0.05), metallic=0.6, rough=0.6)
bm = bmesh.new()
for y, z, r in ((0.0, 0.0, 0.14), (0.35, 0.05, 0.09), (-0.32, -0.08, 0.11), (0.1, -0.3, 0.07)):
    cyl(bm, (-4, y, z), (4, y, z), r, segs=8, mat=0)
for x in (-3.5, -1.0, 1.5, 3.8):
    box(bm, (x, 0, 0.18), (0.06, 1.0, 0.05), mat=1)
    for y, z, r in ((0.0, 0.0, 0.17), (-0.32, -0.08, 0.14)):
        cyl(bm, (x - 0.06, y, z), (x + 0.06, y, z), r, segs=8, mat=1)
make_object("PipeRun", bm, [copper, iron])
export("pipe_run")

# --- Gate console -------------------------------------------------------------------------------
reset()
stone = material("ConsoleStone", (0.3, 0.1, 0.08), rough=0.95)
case = material("ConsoleCase", (0.55, 0.5, 0.42), rough=0.7)
screen = emissive("ConsoleScreen", (0.25, 0.05, 0.03), 0.6)
key = material("ConsoleKey", (0.6, 0.55, 0.45), rough=0.5)
bm = bmesh.new()
box(bm, (0, 0, 0.5), (0.9, 0.6, 1.0), mat=0)                                # pedestal
v = box(bm, (0, 0, 1.05), (1.0, 0.7, 0.1), mat=0)                           # slanted top
bmesh.ops.rotate(bm, verts=v, cent=(0, 0, 1.05), matrix=Matrix.Rotation(math.radians(-12), 3, "X"))
box(bm, (0, 0.12, 1.36), (0.52, 0.46, 0.44), mat=1)                         # CRT body
box(bm, (0, 0.3, 1.33), (0.36, 0.25, 0.3), mat=1)
poly(bm, [(-0.2, -0.111, 1.27), (0.2, -0.111, 1.27), (0.2, -0.111, 1.57), (-0.2, -0.111, 1.57)], 2)
for x in (-0.25, 0.0, 0.25):                                                # three keys
    box(bm, (x, -0.22, 1.11), (0.16, 0.12, 0.05), mat=3)
make_object("GateConsole", bm, [stone, case, screen, key])
colonly_box("GateConsoleCol", (0, 0, 0.5), (0.9, 0.6, 1.0))
export("gate_console")
