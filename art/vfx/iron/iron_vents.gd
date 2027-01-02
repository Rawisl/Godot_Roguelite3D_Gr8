class_name IronVents
extends MultiMeshInstance3D
## Fire that shoots up out of cracks as they open: tongues where a crack has just come, one after the other along it, and
## gone. Runs on arena time.

const LOOK := preload("res://art/materials/iron_plume.tres")
const MOST := 48
const LIFE := 0.46

## [where it stands, second it comes up].
var _facts: Array[Array] = []
var _age := 0.0
var _last := 0.0


## places are [point, second the crack is there, way it runs] and more, as AbyssRupture reckons them.
static func out_of(parent: Node, places: Array[Array], count: int, tall: float, height: float, look: DemonFxLook) -> void:
	CoopMode.echo(&"iron_vents", &"out_of", [parent, places, count, tall, height, look])
	if places.is_empty() or count <= 0:
		return
	var vents := AbyssPool.take(parent, IronVents) as IronVents
	vents._build()
	vents._facts.clear()
	vents._age = 0.0
	vents._last = 0.0
	look.paint(vents)
	for i in mini(count, MOST):
		var place: Array = places[(i * 7 + randi() % 3) % places.size()]
		var way := (place[2] as Vector3).normalized()
		var up := (Vector3.UP + way * randf_range(0.1, 0.5) + way.cross(Vector3.UP) * randf_range(-0.3, 0.3)).normalized()
		var right := up.cross(way).normalized()
		if right.length_squared() < 0.5:
			right = Vector3.RIGHT
		var size := tall * randf_range(0.6, 1.35)
		var stance := Basis(right, up, right.cross(up)).scaled_local(Vector3(size * randf_range(0.45, 0.75), size, 1.0))
		var when: float = place[1] + randf() * 0.05
		vents._last = maxf(vents._last, when)
		vents._facts.append([Transform3D(stance, (place[0] as Vector3) + Vector3.UP * height), when])
	vents.multimesh.visible_instance_count = vents._facts.size()
	vents._show()


func _build() -> void:
	if multimesh != null:
		return
	name = "IronVents"
	top_level = true
	material_override = LOOK
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16.0
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = MOST


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _last + LIFE:
		AbyssPool.give_back(self)
		return
	_show()


func _show() -> void:
	global_transform = Transform3D.IDENTITY
	for i in _facts.size():
		var at: Transform3D = _facts[i][0]
		var since: float = _age - _facts[i][1]
		var share := clampf(since / LIFE, 0.0, 1.0)
		# Up at once, a little farther as it burns out.
		var up := maxf(1.0 - pow(1.0 - minf(share * 5.0, 1.0), 2.0), 0.001) * (0.85 + 0.35 * share) if since > 0.0 and share < 1.0 else 0.001
		at.basis = at.basis.scaled_local(Vector3(sqrt(up), up, 1.0))
		multimesh.set_instance_transform(i, at)
		multimesh.set_instance_custom_data(i, Color(share, fmod(i * 0.618, 1.0), 0.5, 0.0))
