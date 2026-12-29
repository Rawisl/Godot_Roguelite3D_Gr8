class_name DragonFlame
extends MultiMeshInstance3D
## A burst or a pillar of the Black Dragon's fire: soft sheets of flame that shoot up round a middle, tear and go out,
## with light in the air over them. Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/dragon_flame.tres")
const SHEETS := 13

static var _sheet: Mesh

var _seconds := 0.6
var _age := 0.0


## One quad from the root of a flame (UV.y 0) to its tip. The shader turns it to the camera.
static func sheet() -> Mesh:
	if _sheet == null:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 4:
			for corner: Array in [[0.0, i], [1.0, i], [1.0, i + 1], [0.0, i], [1.0, i + 1], [0.0, i + 1]]:
				tool.set_uv(Vector2(corner[0], corner[1] / 4.0))
				tool.add_vertex(Vector3(corner[0] - 0.5, corner[1] / 4.0, 0.0))
		_sheet = tool.commit()
	return _sheet


static func fill(flames: MultiMeshInstance3D, count: int, look: Material) -> void:
	if flames.multimesh == null:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = sheet()
		flames.multimesh = many
		flames.material_override = look
		flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flames.extra_cull_margin = 6.0
	if flames.multimesh.instance_count != count:
		flames.multimesh.instance_count = count


## A flame from a point along up, tall and wide in metres. orange: 0 violet all through to 1 hot in its heart. place: when
## in the round it begins. pace: rounds a second for one that burns on.
static func put(flames: MultiMeshInstance3D, index: int, at: Vector3, up: Vector3, tall: float, wide: float, orange: float, place: float, pace: float = 1.0) -> void:
	var right := up.cross(Vector3.BACK if absf(up.normalized().z) < 0.9 else Vector3.RIGHT).normalized()
	flames.multimesh.set_instance_transform(index, Transform3D(Basis(right * wide, up.normalized() * tall, right.cross(up.normalized()) * wide), at))
	flames.multimesh.set_instance_custom_data(index, Color(randf(), orange, place, pace))


## height and radius in metres; it lives for seconds.
static func burst(parent: Node, at: Vector3, height: float, radius: float, look: DemonFxLook, seconds: float = 0.6) -> DragonFlame:
	CoopMode.echo(&"dragon_flame", &"burst", [parent, at, height, radius, look, seconds])
	var flame := AbyssPool.take(parent, DragonFlame) as DragonFlame
	flame.name = "Flame"
	fill(flame, SHEETS, LOOK)
	flame.global_position = at
	flame._seconds = maxf(seconds * 1.25, 0.1)
	flame._age = 0.0
	for i in SHEETS:
		var share := (i + 0.5) / SHEETS
		var out := Vector3.BACK.rotated(Vector3.UP, i * 2.4)
		var tall := height * lerpf(1.1, 0.5, share) * randf_range(0.8, 1.15)
		put(flame, i, out * radius * sqrt(share) * 0.8, (Vector3.UP + out * 0.5 * share).normalized(), tall,
				maxf(height * 0.42, radius) * randf_range(0.9, 1.3), 1.0 if i < 4 else 0.0, share)
	look.paint(flame)
	flame._show()
	DragonHalo.flash(parent, at + Vector3.UP * height * 0.35, height * 1.7, look, seconds, 0.6)
	return flame


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds:
		AbyssPool.give_back(self)
		return
	_show()


func _show() -> void:
	ShaderParams.set_param(self, &"share", _age / _seconds)
	ShaderParams.set_param(self, &"clock", _age)
	ShaderParams.set_param(self, &"power", 1.0)
