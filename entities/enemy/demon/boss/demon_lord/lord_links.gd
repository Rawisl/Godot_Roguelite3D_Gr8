class_name LordLinks
extends MultiMeshInstance3D
## A chain drawn between two points, link by link.

@export var link_mesh: Mesh
@export var link_length: float = 0.42

var _left := -1.0


func _init() -> void:
	top_level = true


func span(from: Vector3, to: Vector3) -> void:
	var way := to - from
	var count := maxi(1, ceili(way.length() / link_length))
	if multimesh == null:
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = link_mesh
	if multimesh.instance_count != count:
		multimesh.instance_count = count
	var along := way.normalized() if way.length_squared() > 0.0001 else Vector3.FORWARD
	var side := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
	var flat := Basis(side, along.cross(side), along)
	for i in count:
		# Every other link is turned on its edge.
		var turn := flat * Basis(Vector3.BACK, PI * 0.5 * (i % 2))
		multimesh.set_instance_transform(i, Transform3D(turn, from + way * (i + 0.5) / count))
	global_transform = Transform3D.IDENTITY


## Gone after so many game seconds.
func stay(seconds: float) -> void:
	_left = seconds


func _physics_process(delta: float) -> void:
	if _left < 0.0:
		return
	_left -= delta * TimeManager.arena_scale_for(self)
	if _left <= 0.0:
		queue_free()
