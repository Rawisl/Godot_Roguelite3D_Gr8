class_name IronSpikes
extends MultiMeshInstance3D
## Spikes of iron forced up out of the ground, each at its own second: past their height and back, hot along their edges
## and dark in the body, and down again as they cool. Runs on arena time.

const LOOK := preload("res://art/materials/iron_spike.tres")
const Footing := preload("res://entities/enemy/demon/demon_footing.gd")
const MOST := 40
const RISE := 0.1
const SINK := 0.4

## [resting transform, second it comes up].
var _facts: Array[Array] = []
var _age := 0.0
var _hold := 0.5
var _last := 0.0


## None yet: see stand().
static func field(parent: Node, look: DemonFxLook, hold: float = 0.5) -> IronSpikes:
	CoopMode.echo(&"iron_spikes", &"field", [parent, look, hold])
	var spikes := AbyssPool.take(parent, IronSpikes) as IronSpikes
	spikes._build()
	spikes._facts.clear()
	spikes._age = 0.0
	spikes._last = 0.0
	spikes._hold = hold
	look.paint(spikes)
	return spikes


func _build() -> void:
	if multimesh != null:
		return
	name = "IronSpikes"
	top_level = true
	material_override = LOOK
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 20.0
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = IronShapes.spike()
	multimesh.instance_count = MOST


## One spike at a point, leaning along lean, after so many seconds. None where there is no ground of that height.
func stand(at: Vector3, lean: Vector3, tall: float, after: float) -> IronSpikes:
	if _facts.size() >= MOST or not is_inside_tree():
		return self
	var height := Footing.height_at(get_world_3d(), at, at.y)
	if not absf(height - at.y) < Footing.RAISED:
		return self
	var up := (Vector3.UP + lean + Vector3(randf() - 0.5, 0.0, randf() - 0.5) * 0.25).normalized()
	var right := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var stance := Basis(right, up, right.cross(up)) * Basis(Vector3.UP, randf() * TAU)
	_facts.append([Transform3D(stance.scaled_local(Vector3(maxf(tall, 0.7), tall, maxf(tall, 0.7))), Vector3(at.x, height, at.z)), after])
	_last = maxf(_last, after)
	multimesh.visible_instance_count = _facts.size()
	_show()
	return self


## So many over the ground of a blow, the near ones first, leaning away from where it struck.
func over(area: DemonArea, count: int, tall: float) -> IronSpikes:
	for i in count:
		var share := (i + randf()) / count
		var at := area.point_at(share, randf_range(-1.0, 1.0))
		var out := (at - area.origin) * Vector3(1.0, 0.0, 1.0)
		stand(at, out.normalized() * 0.4, tall * randf_range(0.6, 1.2), 0.04 + 0.16 * share)
	return self


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _last + RISE + _hold + SINK:
		_facts.clear()
		AbyssPool.give_back(self)
		return
	_show()


func _show() -> void:
	global_transform = Transform3D.IDENTITY
	ShaderParams.set_param(self, &"heat", 1.0 - clampf((_age - _last) / (_hold + SINK * 0.5), 0.0, 1.0))
	for i in _facts.size():
		var at: Transform3D = _facts[i][0]
		var age: float = _age - _facts[i][1]
		if age <= 0.0:
			multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), at.origin + Vector3.DOWN))
			continue
		var share := minf(age / RISE, 1.0)
		var up := 1.0 + 2.2 * pow(share - 1.0, 3.0) + 1.2 * pow(share - 1.0, 2.0)
		var sunk := clampf((age - RISE - _hold) / SINK, 0.0, 1.0)
		at.origin += at.basis.y * ((up - 1.0) - sunk * sunk * 1.15)
		multimesh.set_instance_transform(i, at)
