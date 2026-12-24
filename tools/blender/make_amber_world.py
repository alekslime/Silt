"""Builds the Amber world's models and exports one .glb each.

Run:
  blender --background --python tools/blender/make_amber_world.py -- <out_dir> [<blend_dir>]

  amber_dunes.glb  1.6 x 1.6 km of dunes ("Dunes-col"), flattened to height 0
                   around the mirror (origin) and the steeple, plus the
                   landmarks that give cover, each with trimesh collision:
                   "Steeple-col"  the half-sunk bell tower at Godot (35, 0, -230)
                   "Ruins-col"    broken columns around it
                   "Ribs-col"     two half-buried ribcages of dead giants
                   "Skull-col"    a dead giant's head, lying on its side
  giant.glb        the Unburied, as separate parts posed by code:
                   Torso, Head, UpperArmL/R, ForearmL/R, HandL/R
  tears_round.glb  a single revolver round in a glass vial

Coordinates: Blender (x, y, z) becomes Godot (x, z, -y).
Giant parts are built in their own frames: each limb's origin is its joint
and it extends along Blender +Y (Godot -Z), so Godot can aim it with look_at.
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
rng = random.Random(1093)

STEEPLE = (35.0, 230.0)  # Blender x, y (Godot z = -230)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, metallic=0.0, rough=0.9, emission=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    if emission:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1)
        bsdf.inputs["Emission Strength"].default_value = 2.0
    return m


def box(bm, center, size, rot=None):
    ret = bmesh.ops.create_cube(bm, size=1.0)
    m = Matrix.Translation(center)
    if rot is not None:
        m = m @ rot
    bmesh.ops.transform(bm, matrix=m @ Matrix.Diagonal((*size, 1)), verts=ret["verts"])
    return ret["verts"]


def cyl(bm, a, b, r1, r2=None, segs=8):
    a, b = Vector(a), Vector(b)
    d = b - a
    ret = bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r1,
                                radius2=r1 if r2 is None else r2, depth=d.length)
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation((a + b) / 2) @ rot, verts=ret["verts"])
    return ret["verts"]


def ball(bm, center, radii, u=10, v=7):
    ret = bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=1.0)
    for vert in ret["verts"]:
        vert.co = Vector((vert.co.x * radii[0], vert.co.y * radii[1], vert.co.z * radii[2])) + Vector(center)
    return ret["verts"]


def lumpy(verts, scale, amount, seed=0.0):
    for v in verts:
        n = noise.noise(v.co * scale + Vector((seed, seed * 0.7, seed * 1.3)))
        v.co += v.co.normalized() * n * amount if v.co.length > 0.001 else Vector()


def make_object(name, bm, mats, location=(0, 0, 0)):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = False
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


def smoothstep(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def height(x, y):
    """Dune height at Blender (x, y). Ridges run across the way from the
    mirror to the steeple (along x), so the walk crosses them."""
    warp = noise.noise(Vector((x * 0.004, y * 0.004, 3.1))) * 40.0
    u = (y + warp) * 0.068 + 1.2
    ridge = (0.5 + 0.5 * math.sin(u)) ** 3
    big = ridge * (10.0 + 6.0 * noise.noise(Vector((x * 0.003, y * 0.003, 7.7))))
    small = noise.noise(Vector((x * 0.02, y * 0.02, 1.3))) * 1.4
    h = big + small
    flat = min(smoothstep(12, 40, math.hypot(x, y)),
               smoothstep(16, 45, math.hypot(x - STEEPLE[0], y - STEEPLE[1])))
    return h * flat


# --- Dunes and landmarks ------------------------------------------------------
reset()
sand = material("Sand", (0.78, 0.6, 0.36), rough=1.0)
stone = material("Stone", (0.62, 0.55, 0.45), rough=1.0)
bone = material("Bone", (0.82, 0.74, 0.6), rough=0.9)
bronze = material("Bronze", (0.35, 0.25, 0.12), metallic=0.7, rough=0.6)

bm = bmesh.new()
STEP = 10.0
X0, Y0, N = -800.0, -600.0, 161
grid = [[bm.verts.new((X0 + i * STEP, Y0 + j * STEP, height(X0 + i * STEP, Y0 + j * STEP)))
         for j in range(N)] for i in range(N)]
for i in range(N - 1):
    for j in range(N - 1):
        bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
make_object("Dunes-col", bm, [sand])

# The steeple: a belfry standing in the sand with an opening on each side,
# a stone roof and a tall spire. The tower below is buried.
sx, sy = STEEPLE
bm = bmesh.new()
OUT, WALL, OPEN, TOP = 8.0, 0.8, 2.4, 6.5
for side in range(4):
    rot = Matrix.Rotation(side * math.pi / 2, 4, "Z")
    pier_w = (OUT - OPEN) / 2
    for s in (-1, 1):
        c = Vector((s * (OPEN / 2 + pier_w / 2), OUT / 2 - WALL / 2, (TOP - 3.0) / 2))
        box(bm, rot @ c + Vector((sx, sy, 0)), (pier_w, WALL, TOP + 3.0), rot)
    c = Vector((0, OUT / 2 - WALL / 2, (3.6 + TOP) / 2))
    box(bm, rot @ c + Vector((sx, sy, 0)), (OPEN, WALL, TOP - 3.6), rot)
box(bm, (sx, sy, TOP + 0.35), (OUT + 0.4, OUT + 0.4, 0.7))
spire = bmesh.ops.create_cone(bm, cap_ends=True, segments=4, radius1=OUT * 0.68, radius2=0.2, depth=23.0)
lean = Matrix.Translation((sx, sy, TOP + 0.7 + 11.5)) @ Matrix.Rotation(math.radians(5), 4, "X") \
    @ Matrix.Rotation(math.pi / 4, 4, "Z")
bmesh.ops.transform(bm, matrix=lean, verts=spire["verts"])
# Pedestal inside, where the round is kept.
box(bm, (sx, sy, 0.5), (0.9, 0.9, 1.0))
make_object("Steeple-col", bm, [stone])

# The bell, fallen and half sunk beside the pedestal (no collision needed).
bm = bmesh.new()
bell = bmesh.ops.create_cone(bm, cap_ends=False, segments=10, radius1=1.5, radius2=0.8, depth=2.2)
bmesh.ops.transform(bm, matrix=Matrix.Translation((sx - 2.2, sy + 1.6, 0.4))
                    @ Matrix.Rotation(math.radians(70), 4, "Y"), verts=bell["verts"])
make_object("Bell", bm, [bronze])

# Broken columns of the basilica that once stood here, and one fallen.
bm = bmesh.new()
for k in range(9):
    a = k / 9 * math.tau + 0.3
    r = 24 + rng.uniform(-3, 3)
    x, y = sx + math.cos(a) * r, sy + math.sin(a) * r
    h = rng.uniform(2.5, 13.0)
    cyl(bm, (x, y, -2), (x, y, h), 1.3, 1.15, segs=8)
    box(bm, (x, y, h + 0.3), (3.0, 3.0, 0.6))  # capital or broken top
cyl(bm, (sx - 30, sy - 8, 1.0), (sx - 18, sy - 20, 1.0), 1.3, segs=8)
make_object("Ruins-col", bm, [stone])


def ribcage(bm, cx, cy, heading, length, radius, sink):
    """A spine half sunk in the sand with ribs arching over it."""
    d = Vector((math.cos(heading), math.sin(heading), 0))
    side = Vector((-d.y, d.x, 0))
    a = Vector((cx, cy, height(cx, cy) - 1.0)) - d * length / 2
    b = a + d * length
    cyl(bm, a, b, 2.2, 1.6, segs=8)
    n_ribs = 7
    for k in range(n_ribs):
        t = (k + 0.5) / n_ribs
        c = a.lerp(b, t)
        c.z = height(c.x, c.y) - sink
        r = radius * (1.0 - 0.5 * abs(t - 0.35))
        segs = 9
        prev = None
        for s in range(segs + 1):
            ang = math.radians(15 + 150 * s / segs)
            p = c + side * math.cos(ang) * r + Vector((0, 0, math.sin(ang) * r * 1.15)) + d * math.sin(ang) * 3
            if prev is not None:
                cyl(bm, prev, p, 1.6, 1.4, segs=6)
            prev = p


bm = bmesh.new()
ribcage(bm, -28, 105, math.radians(70), 52, 17, 6)
ribcage(bm, 95, 330, math.radians(-20), 70, 24, 8)
make_object("Ribs-col", bm, [bone])

bm = bmesh.new()
skx, sky = 38, 150
verts = ball(bm, (0, 0, 0), (10, 13, 9), u=12, v=8)
lumpy(verts, 0.15, 1.2, 4.0)
bmesh.ops.transform(bm, matrix=Matrix.Translation((skx, sky, height(skx, sky) + 2.0))
                    @ Matrix.Rotation(math.radians(80), 4, "Y") @ Matrix.Rotation(math.radians(30), 4, "Z"),
                    verts=verts)
make_object("Skull-col", bm, [bone])
export("amber_dunes")

# --- The Unburied ---------------------------------------------------------------
reset()
skin = material("GiantSkin", (0.8, 0.66, 0.45), rough=0.8)
rot_mat = material("GiantRot", (0.16, 0.11, 0.07), rough=1.0)


def rot_faces(bm, chance_fn):
    for f in bm.faces:
        if chance_fn(f.calc_center_median()):
            f.material_index = 1


# Torso: chest and shoulders rising out of the sand, front toward +Y.
bm = bmesh.new()
v = ball(bm, (0, 0, 32), (30, 16, 34), u=14, v=9)
lumpy(v, 0.06, 2.5, 1.0)
for s in (-1, 1):
    v = ball(bm, (s * 30, 2, 54), (14, 12, 12))
    lumpy(v, 0.1, 1.5, 2.0 + s)
cyl(bm, (0, 3, 60), (0, 6, 72), 9, 7.5, segs=10)
# The ragged skirt where the body goes into the sand, dripping.
skirt = bmesh.ops.create_cone(bm, cap_ends=False, segments=16, radius1=34, radius2=26, depth=18)
bmesh.ops.translate(bm, vec=Vector((0, 0, -2)), verts=skirt["verts"])
lumpy(skirt["verts"], 0.12, 4.0, 5.0)
rot_faces(bm, lambda c: c.z < 14 or (c.y > 10 and noise.noise(c * 0.08) > 0.15))
make_object("Torso", bm, [skin, rot_mat])

# Head: a smooth egg with no face, stained and running where a face would be.
bm = bmesh.new()
v = ball(bm, (0, 3, 10), (8.5, 9.5, 11), u=14, v=10)
for vert in v:
    t = (vert.co.z - 10) / 11  # -1 chin .. 1 crown
    k = 1.0 - 0.22 * max(0.0, -t)
    vert.co.x *= k
    vert.co.y = 3 + (vert.co.y - 3) * k
lumpy(v, 0.12, 0.5, 9.0)
rot_faces(bm, lambda c: c.y > 6 and c.z < 12 and noise.noise(c * 0.25) > -0.1)
make_object("Head", bm, [skin, rot_mat])


def arm_part(name, length, r0, r1, joint_r, bulge):
    bm = bmesh.new()
    ball(bm, (0, 0, 0), (joint_r, joint_r, joint_r), u=10, v=7)
    n = 5
    prev = Vector((0, 0, 0))
    for k in range(1, n + 1):
        t = k / n
        p = Vector((0, length * t, 0))
        ra = r0 + (r1 - r0) * (t - 1 / n) + bulge * math.sin(math.pi * (t - 0.5 / n))
        rb = r0 + (r1 - r0) * t + bulge * math.sin(math.pi * t)
        verts = cyl(bm, prev, p, ra, rb, segs=10)
        lumpy(verts, 0.1, 0.6, k * 1.7)
        prev = p
    rot_faces(bm, lambda c: noise.noise(c * 0.09 + Vector((3, 1, 2))) > 0.35)
    make_object(name, bm, [skin, rot_mat])


for side in ("L", "R"):
    arm_part("UpperArm" + side, 55.0, 7.5, 5.5, 8.0, 1.2)
    arm_part("Forearm" + side, 50.0, 5.5, 4.0, 6.0, 0.8)


def hand(name, mirror):
    s = -1 if mirror else 1
    bm = bmesh.new()
    v = ball(bm, (0, 7, 0), (6.5, 7.5, 2.4), u=10, v=6)
    lumpy(v, 0.2, 0.4, 2.0)
    for k, fx in enumerate((-4.6, -1.6, 1.4, 4.2)):
        splay = math.radians((k - 1.5) * 9)
        d = Vector((math.sin(splay), math.cos(splay), 0))
        base = Vector((fx, 13.0, 0))
        L = (9.0, 10.5, 10.0, 8.0)[k]
        p1 = base + d * L * 0.55 + Vector((0, 0, -1.2))
        p2 = p1 + d * L * 0.45 + Vector((0, 0, -2.6))
        cyl(bm, base, p1, 1.45, 1.3, segs=6)
        cyl(bm, p1, p2, 1.3, 0.9, segs=6)
        ball(bm, p2, (0.95, 0.95, 0.95), u=6, v=4)
    t0 = Vector((5.8, 4.5, -0.3))
    t1 = t0 + Vector((3.8, 4.0, -1.0))
    t2 = t1 + Vector((1.0, 4.5, -1.8))
    cyl(bm, t0, t1, 1.7, 1.5, segs=6)
    cyl(bm, t1, t2, 1.5, 1.0, segs=6)
    if mirror:
        for vert in bm.verts:
            vert.co.x = -vert.co.x
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    rot_faces(bm, lambda c: noise.noise(c * 0.3) > 0.4)
    make_object(name, bm, [skin, rot_mat])


hand("HandL", False)  # On the -X side: thumb toward the body (+X).
hand("HandR", True)
export("giant")

# --- A Tears round in a glass vial -------------------------------------------
reset()
brass = material("Brass", (0.75, 0.55, 0.2), metallic=0.8, rough=0.4)
tear = material("Tear", (0.75, 0.85, 1.0), rough=0.1, emission=(0.5, 0.7, 1.0))
glass = material("Glass", (0.7, 0.8, 0.85), rough=0.05)
bm = bmesh.new()
cyl(bm, (0, 0, 0.01), (0, 0, 0.04), 0.0065, segs=8)
make_object("Case", bm, [brass])
bm = bmesh.new()
cyl(bm, (0, 0, 0.04), (0, 0, 0.052), 0.0058, 0.002, segs=8)
make_object("Bullet", bm, [tear])
bm = bmesh.new()
cyl(bm, (0, 0, 0), (0, 0, 0.07), 0.016, segs=8)
make_object("Vial", bm, [glass])
export("tears_round")
