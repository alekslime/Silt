"""Builds the low-poly Watcher (Unclean) placeholder model and exports a .glb.

Run:
  blender --background --python tools/blender/make_watcher.py -- <out.glb> <out.blend>

A gaunt, featureless figure about 1.9 m tall: a narrow torso, a long neck,
a smooth faceless head tilted slightly forward, and arms that hang too low.
PS1-scale polycount (a few hundred triangles), flat shaded. Origin at the feet,
built facing -Y, then turned to face +Y in Blender, which the glTF exporter
maps to -Z: Godot's forward, so look_at() points the face at its target.
"""
import math
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT_GLB = argv[0] if len(argv) > 0 else "watcher.glb"
OUT_BLEND = argv[1] if len(argv) > 1 else None

bpy.ops.wm.read_factory_settings(use_empty=True)
bm = bmesh.new()


def limb(a, b, r_a, r_b, segs=6):
    """Tapered cylinder between points a and b."""
    a, b = Vector(a), Vector(b)
    d = b - a
    length = d.length
    ret = bmesh.ops.create_cone(bm, cap_ends=True, segments=segs,
                                radius1=r_a, radius2=r_b, depth=length)
    verts = ret["verts"]
    # create_cone is centred on the origin along Z; align it to a->b.
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    mat = Matrix.Translation((a + b) / 2) @ rot
    bmesh.ops.transform(bm, matrix=mat, verts=verts)
    return verts


def blob(center, radius, scale=(1, 1, 1), segs=7, rings=5, tilt=0.0):
    ret = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=radius)
    verts = ret["verts"]
    mat = (Matrix.Translation(center)
           @ Matrix.Rotation(tilt, 4, "X")
           @ Matrix.Diagonal((*scale, 1)))
    bmesh.ops.transform(bm, matrix=mat, verts=verts)
    return verts


# Legs (thin, slightly knock-kneed).
for s in (-1, 1):
    limb((s * 0.11, 0.0, 0.92), (s * 0.08, 0.02, 0.48), 0.075, 0.055)
    limb((s * 0.08, 0.02, 0.48), (s * 0.1, 0.0, 0.03), 0.055, 0.045)
    limb((s * 0.1, -0.06, 0.03), (s * 0.1, 0.06, 0.03), 0.045, 0.04, segs=5)  # foot

# Pelvis and torso: narrow, ribcage wider than the hips.
limb((0, 0, 0.86), (0, 0, 1.05), 0.13, 0.12, segs=7)
limb((0, 0, 1.05), (0, 0.02, 1.48), 0.12, 0.17, segs=7)
blob((0, 0.02, 1.45), 0.19, scale=(1.1, 0.62, 0.55), segs=8, rings=5)  # shoulders

# Neck, too long, leaning forward.
limb((0, 0.0, 1.5), (0, -0.06, 1.7), 0.045, 0.04, segs=5)

# Faceless head, tilted down.
blob((0, -0.08, 1.8), 0.115, scale=(0.85, 0.95, 1.18), segs=7, rings=6, tilt=math.radians(-18))

# Arms that hang past the knees.
for s in (-1, 1):
    limb((s * 0.2, 0.02, 1.47), (s * 0.25, 0.0, 1.0), 0.045, 0.035)
    limb((s * 0.25, 0.0, 1.0), (s * 0.27, -0.04, 0.5), 0.035, 0.028)
    # Long fingers as one tapered spike per hand.
    limb((s * 0.27, -0.04, 0.5), (s * 0.28, -0.06, 0.3), 0.03, 0.006, segs=4)

mesh = bpy.data.meshes.new("Watcher")
bm.to_mesh(mesh)
bm.free()
mesh.transform(Matrix.Rotation(math.pi, 4, "Z"))
for poly in mesh.polygons:
    poly.use_smooth = False

obj = bpy.data.objects.new("Watcher", mesh)
bpy.context.scene.collection.objects.link(obj)

mat = bpy.data.materials.new("UncleanSkin")
mat.use_nodes = True
bsdf = mat.node_tree.nodes.get("Principled BSDF")
bsdf.inputs["Base Color"].default_value = (0.3, 0.31, 0.34, 1)
bsdf.inputs["Roughness"].default_value = 0.9
mesh.materials.append(mat)

bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", use_selection=False,
                          export_apply=True, export_yup=True)
if OUT_BLEND:
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
print("Watcher triangles:", sum(len(p.vertices) - 2 for p in mesh.polygons))
