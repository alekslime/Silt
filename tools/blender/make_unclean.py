"""Builds watcher.glb, the Unclean, from the Mixamo mannequin (Ch36_nonPBR.fbx).

Run:
  blender --background --python tools/blender/make_unclean.py -- <Ch36_nonPBR.fbx> <out.glb> [<out.blend>] [<triangles>]

The source is a rigged, faceless mannequin in a T-pose. This script:
  1. poses it standing and staring: arms hanging, shoulders slumped, the head
     tipped a little forward;
  2. bakes the pose into the mesh and drops the rig (the Unclean never move
     while watched, so they need no animation; a figure that has moved is
     simply somewhere else);
  3. cuts it to a PS1 budget (default 1100 triangles: the Red world draws
     about 900 of them at once);
  4. turns it to face Blender +Y (Godot -Z, the way look_at() points), puts
     its feet at the origin and scales it to 1.9 m, a little too tall.
Every use overrides the material (unclean_skin, figure_skin), so the
textures are dropped; the UVs are kept.
"""
import math
import sys

import bpy
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT_GLB = argv[0], argv[1]
OUT_BLEND = argv[2] if len(argv) > 2 and argv[2] else None
TARGET_TRIS = int(argv[3]) if len(argv) > 3 else 1100
HEIGHT = 1.9

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=SRC)
arm = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
mesh = next(o for o in bpy.context.scene.objects if o.type == "MESH")
for a in list(bpy.data.actions):
    bpy.data.actions.remove(a)
if arm.animation_data:
    arm.animation_data_clear()

# --- 1. Pose ---------------------------------------------------------------------------------
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="POSE")
for pb in arm.pose.bones:
    pb.rotation_mode = "QUATERNION"
    pb.matrix_basis = Matrix.Identity(4)
bpy.context.view_layer.update()


def bone(suffix):
    return next(pb for pb in arm.pose.bones if pb.name.endswith(":" + suffix))


def turn(suffix, axis, degrees):
    """Rotates a bone about an armature-space axis through its head."""
    pb = bone(suffix)
    head = pb.matrix.to_translation()
    r = Matrix.Translation(head) @ Matrix.Rotation(math.radians(degrees), 4, axis) @ Matrix.Translation(-head)
    pb.matrix = r @ pb.matrix
    bpy.context.view_layer.update()


# The armature's own axes: the rig is imported with a 90-degree X rotation, so
# work in world space and convert.
to_arm = arm.matrix_world.inverted().to_3x3()


def waxis(v):
    return (to_arm @ Vector(v)).normalized()


# Arms down to the sides (left arm points +X: rotating about +Y swings it down).
turn("LeftShoulder", waxis((0, 1, 0)), 8)
turn("RightShoulder", waxis((0, 1, 0)), -8)
turn("LeftArm", waxis((0, 1, 0)), 66)
turn("RightArm", waxis((0, 1, 0)), -66)
# Elbows barely bent, hands hanging forward a little; arms a touch too long already.
turn("LeftForeArm", waxis((1, 0, 0)), 8)
turn("RightForeArm", waxis((1, 0, 0)), 8)
turn("LeftHand", waxis((1, 0, 0)), 6)
turn("RightHand", waxis((1, 0, 0)), 6)
# A slight stoop and the head tipped forward (the face is toward -Y).
turn("Spine2", waxis((1, 0, 0)), 4)
turn("Neck", waxis((1, 0, 0)), 7)
turn("Head", waxis((1, 0, 0)), 9)
bpy.ops.object.mode_set(mode="OBJECT")

# --- 2. Bake the pose, drop the rig ------------------------------------------------------------
bpy.context.view_layer.objects.active = mesh
for o in bpy.context.selected_objects:
    o.select_set(False)
mesh.select_set(True)
for m in list(mesh.modifiers):
    if m.type == "ARMATURE":
        bpy.ops.object.modifier_apply(modifier=m.name)
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
bpy.data.objects.remove(arm)
mesh.vertex_groups.clear()
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# --- 3. PS1 budget -------------------------------------------------------------------------------
tris = sum(len(p.vertices) - 2 for p in mesh.data.polygons)
dec = mesh.modifiers.new("Decimate", "DECIMATE")
dec.decimate_type = "COLLAPSE"
dec.ratio = min(1.0, TARGET_TRIS / tris)
dec.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier=dec.name)

# --- 4. Face Godot -Z, feet at the origin, 1.9 m -------------------------------------------------
mesh.rotation_euler = (0, 0, math.pi)
bpy.ops.object.transform_apply(rotation=True)
lo = Vector((min(v.co.x for v in mesh.data.vertices), min(v.co.y for v in mesh.data.vertices),
             min(v.co.z for v in mesh.data.vertices)))
hi = Vector((max(v.co.x for v in mesh.data.vertices), max(v.co.y for v in mesh.data.vertices),
             max(v.co.z for v in mesh.data.vertices)))
s = HEIGHT / (hi.z - lo.z)
centre = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
for v in mesh.data.vertices:
    v.co = (v.co - centre) * s
for p in mesh.data.polygons:
    p.use_smooth = False

# One plain material in place of the textured one.
mesh.data.materials.clear()
mat = bpy.data.materials.new("Unclean")
mat.use_nodes = True
mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.55, 0.55, 0.53, 1)
mat.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.9
mesh.data.materials.append(mat)
for im in list(bpy.data.images):
    bpy.data.images.remove(im)
mesh.name = mesh.data.name = "Watcher"

out_tris = sum(len(p.vertices) - 2 for p in mesh.data.polygons)
dims = tuple(round(d, 3) for d in mesh.dimensions)
bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", export_yup=True, export_apply=True)
if OUT_BLEND:
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
print(f"watcher: {tris} -> {out_tris} triangles, {dims} m -> {OUT_GLB}")
