extends MultiMeshInstance3D
## Thousands of copies of the disc set into the inside of the chamber's wall,
## row on row up into the dark. Built once, as one MultiMesh.

@export var disc_scene: PackedScene = preload("res://assets/models/disc_relief.glb")
@export var radius := 39.7
@export var spacing := 2.6
@export var rows := 30
@export var row_height := 2.6
@export var first_row := 1.6
@export var gap_angle := 0.0 ## Leave a doorway: no discs this close (radians) to +Z...
@export var gap_height := 11.0 ## ...below this height.


func _ready() -> void:
	var src := disc_scene.instantiate()
	var mesh: Mesh = null
	for mi in src.find_children("*", "MeshInstance3D", true, false):
		mesh = (mi as MeshInstance3D).mesh
		break
	src.free()
	var per_row := int(TAU * radius / spacing)
	var xf: Array[Transform3D] = []
	for r in rows:
		var y := first_row + r * row_height
		for k in per_row:
			var a := TAU * (k + 0.5 * (r % 2)) / per_row
			if y < gap_height and absf(wrapf(a, -PI, PI)) < gap_angle:
				continue
			var p := Vector3(sin(a) * radius, y, cos(a) * radius)
			# The disc faces +Z; turn it to face the middle of the room.
			xf.append(Transform3D(Basis(Vector3.UP, a + PI), p))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	multimesh = mm
