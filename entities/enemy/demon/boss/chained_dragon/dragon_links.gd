class_name DragonLinks
extends MultiMeshInstance3D
## A chain drawn between two points, link by link. With slack it hangs in a bow and rests on the ground.

@export var link_mesh: Mesh
@export var link_length: float = 0.4
## Lowest a hanging link lies.
@export var ground_height: float = 0.06


func _init() -> void:
	top_level = true


## slack is how many metres the middle hangs below the straight line.
func span(from: Vector3, to: Vector3, slack: float = 0.0) -> void:
	global_transform = Transform3D.IDENTITY
	var length := from.distance_to(to) + slack
	var count := maxi(1, ceili(length / link_length))
	if multimesh == null:
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = link_mesh
	if multimesh.instance_count != count:
		multimesh.instance_count = count
	var last := from
	for i in count:
		var next := _point(from, to, slack, (i + 1.0) / count)
		multimesh.set_instance_transform(i, _link(last, next, i))
		last = next


func _point(from: Vector3, to: Vector3, slack: float, share: float) -> Vector3:
	var at := from.lerp(to, share)
	if slack > 0.0:
		at.y = maxf(at.y - slack * 4.0 * share * (1.0 - share), minf(ground_height, at.y))
	return at


## Every other link is turned on its edge.
func _link(from: Vector3, to: Vector3, index: int) -> Transform3D:
	var way := to - from
	var along := way.normalized() if way.length_squared() > 0.0001 else Vector3.FORWARD
	var side := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
	var turn := Basis(side, along.cross(side), along) * Basis(Vector3.BACK, PI * 0.5 * (index % 2))
	return Transform3D(turn, (from + to) * 0.5)
