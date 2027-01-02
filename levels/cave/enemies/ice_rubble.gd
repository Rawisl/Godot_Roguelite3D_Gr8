extends Node3D
## Broken rock: chunks that fly, fall, bounce once or twice, lie a moment and shrink away. Also the
## boulder mesh and stone the ice golem throws.

const STONE := Color("5f7888")
const GRAVITY := 22.0
const SECONDS := 1.5
const SHRINK := 0.4

static var _boulder: ArrayMesh
static var _stone: StandardMaterial3D

var _chunks: Array[Dictionary] = []
var _left := SECONDS


## A faceted lump of radius 1.
static func boulder() -> ArrayMesh:
	if _boulder != null:
		return _boulder
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 8
	sphere.rings = 4
	var arrays := sphere.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		var point := points[index]
		# By where the point is, so the seam's twin points move together.
		var lump := 0.72 + 0.45 * absf(sin(snappedf(point.x, 0.01) * 12.9 + snappedf(point.y, 0.01) * 78.2
				+ snappedf(point.z, 0.01) * 37.7))
		tool.add_vertex(point * lump)
	tool.generate_normals()
	_boulder = tool.commit()
	return _boulder


static func stone() -> StandardMaterial3D:
	if _stone == null:
		_stone = StandardMaterial3D.new()
		_stone.albedo_color = STONE
		_stone.roughness = 0.95
	return _stone


## Throws count chunks of about size out of the floor at, at speed, plus a drift they all share.
static func burst(holder: Node, at: Vector3, count: int, speed: float, size: float, drift: Vector3 = Vector3.ZERO) -> void:
	CoopMode.echo(&"ice_rubble", &"burst", [holder, at, count, speed, size, drift])
	var rubble: Node3D = (load("res://levels/cave/enemies/ice_rubble.gd") as GDScript).new()
	holder.add_child(rubble)
	rubble.global_position = at
	rubble.call(&"_scatter", count, speed, size, drift)


func _scatter(count: int, speed: float, size: float, drift: Vector3) -> void:
	for i in count:
		var chunk := MeshInstance3D.new()
		chunk.mesh = boulder()
		chunk.material_override = stone()
		var scale_to := size * randf_range(0.6, 1.3)
		chunk.scale = Vector3.ONE * scale_to
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + randf()) / count)
		chunk.position = out * randf_range(0.1, 0.5) + Vector3.UP * scale_to
		add_child(chunk)
		_chunks.append({
			"node": chunk, "size": scale_to,
			"velocity": out * speed * randf_range(0.4, 1.0) + Vector3.UP * speed * randf_range(0.7, 1.3) + drift,
			"axis": Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized(), "spin": randf_range(5.0, 12.0),
		})


func _physics_process(delta: float) -> void:
	var scaled := delta * TimeManager.arena_scale
	_left -= scaled
	if _left <= 0.0:
		queue_free()
		return
	for chunk in _chunks:
		var node: MeshInstance3D = chunk.node
		var velocity: Vector3 = chunk.velocity
		velocity.y -= GRAVITY * scaled
		var at := node.position + velocity * scaled
		var floor_height: float = chunk.size * 0.6
		if at.y <= floor_height and velocity.y < 0.0:
			at.y = floor_height
			velocity = Vector3(velocity.x * 0.45, -velocity.y * 0.3, velocity.z * 0.45)
			chunk.spin *= 0.4
			if velocity.y < 1.0:
				velocity = Vector3.ZERO
				chunk.spin = 0.0
		var turned := Basis(chunk.axis, chunk.spin * scaled) * node.basis.orthonormalized()
		var shrunk: float = chunk.size * clampf(_left / SHRINK, 0.0, 1.0)
		node.basis = turned.scaled(Vector3.ONE * maxf(shrunk, 0.001))
		node.position = at
		chunk.velocity = velocity
