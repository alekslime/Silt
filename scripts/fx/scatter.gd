extends MultiMeshInstance3D
## Plants copies of a mesh in rows over a rectangle (a cornfield, grass),
## with jitter, skipping circles kept clear. Built once at startup.

@export var mesh_scene: PackedScene
@export var area := Rect2(0, 0, 10, 10) ## In world X/Z.
@export var spacing := Vector2(1.4, 0.9) ## Between rows (X), along rows (Z).
@export var jitter := 0.3
@export var scale_range := Vector2(0.85, 1.15)
@export var clear: Array[Vector3] = [] ## x, z = centre, y = radius.
@export var seed_value := 1


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mesh: Mesh = null
	var root := mesh_scene.instantiate()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		mesh = (mi as MeshInstance3D).mesh
		break
	root.free()
	var xforms: Array[Transform3D] = []
	var x := area.position.x
	while x < area.end.x:
		var z := area.position.y
		while z < area.end.y:
			var p := Vector3(x + rng.randf_range(-jitter, jitter), 0, z + rng.randf_range(-jitter, jitter))
			var ok := true
			for c in clear:
				if Vector2(p.x - c.x, p.z - c.z).length() < c.y:
					ok = false
					break
			if ok:
				var s := rng.randf_range(scale_range.x, scale_range.y)
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.1), s))
				b = Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0, 0.08)) * b
				xforms.append(Transform3D(b, p))
			z += spacing.y
		x += spacing.x
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	multimesh = mm
	top_level = true
	global_transform = Transform3D()
