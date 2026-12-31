class_name UmbraSpikes
extends MultiMeshInstance3D
## Spikes of shadow that come up out of the ground one after the other from where a blow begins to its edge, stand a moment and
## are eaten away. Dark at the foot, light in their cracks, smoke where they broke the ground. Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/shadow_dragon_spike.tres")
const RISE_TIME := 0.09
const SINK_TIME := 0.4
const SMOKE_LOOK := preload("res://art/vfx/demon/looks/shadow.tres")
## Spikes for each square metre, the fewest and the most of them.
const DENSITY := 0.85
const FEWEST := 5
const MOST := 30

var _spots: Array[Transform3D] = []
var _starts: Array[float] = []
var _hold := 0.2
var _last := 0.0
var _age := 0.0


## Over the ground of a blow. height is metres of the tallest, spread the seconds from the first to the last.
static func rise(parent: Node, area: DemonArea, height: float = 1.3, spread: float = 0.22, hold: float = 0.2, share: float = 1.0) -> UmbraSpikes:
	CoopMode.echo(&"umbra_spikes", &"rise", [parent, area, height, spread, hold, share])
	var ground := area.reach * area.width
	if area.shape == DemonArea.Shape.CIRCLE:
		ground = PI * area.reach * area.reach
	elif area.shape == DemonArea.Shape.CONE:
		ground = PI * area.reach * area.reach * area.arc_deg / 360.0
	var count := clampi(roundi(ground * DENSITY * share), FEWEST, MOST)
	var spikes := UmbraSpikes.new()
	spikes.name = "Spikes"
	for i in count:
		var far := (i + randf()) / count
		var spot := area.point_at(far, randf_range(-1.0, 1.0))
		# Bent away from where the blow came from, taller toward the edge.
		var out := (spot - area.origin) * Vector3(1.0, 0.0, 1.0)
		var facing := Basis(Vector3.UP, atan2(out.x, out.z) + randf_range(-0.5, 0.5)) * Basis(Vector3.RIGHT, randf_range(0.05, 0.4))
		var tall := height * randf_range(0.55, 1.0) * lerpf(0.75, 1.15, far)
		spikes._spots.append(Transform3D(facing.scaled(Vector3(tall * 0.8, tall, tall * 0.8)), spot))
		spikes._starts.append(spread * sqrt(far))
	spikes._hold = hold
	spikes._last = spread
	parent.add_child(spikes)
	spikes._begin()
	if share >= 0.3:
		spikes._smoke(area, height, spread)
	CoopMode.track(spikes)
	return spikes


func _smoke(area: DemonArea, height: float, spread: float) -> void:
	var middle := area.origin if area.shape == DemonArea.Shape.CIRCLE else area.origin + area.way * area.reach * 0.55
	var wide := area.reach * (0.8 if area.shape == DemonArea.Shape.CIRCLE else 0.42)
	UmbraSmoke.puff(get_parent(), middle, clampi(_spots.size() / 2, 4, 11), wide, 0.9 + height * 0.45, SMOKE_LOOK, Vector3.UP * 0.8, 0.7 + spread, 0.6)


func _begin() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = LOOK
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = UmbraShapes.spike()
	multimesh.instance_count = _spots.size()
	custom_aabb = AABB(_spots[0].origin - Vector3.ONE * 24.0, Vector3.ONE * 48.0)
	_show()


func paint(material: Material) -> UmbraSpikes:
	CoopMode.refine(self, &"paint", [material])
	material_override = material
	return self


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _last + RISE_TIME + _hold + SINK_TIME:
		queue_free()
		return
	_show()


func _show() -> void:
	ShaderParams.set_param(self, &"gone", clampf((_age - _last - RISE_TIME - _hold) / SINK_TIME, 0.0, 1.0))
	for i in _spots.size():
		var spot := _spots[i]
		var up := _height_at(_age - _starts[i])
		spot.origin -= spot.basis.y * 1.15 * (1.0 - up)
		multimesh.set_instance_transform(i, spot)


## How far up a spike is, 0 to 1 and a little over as it shoots out, that many seconds after its own start.
func _height_at(age: float) -> float:
	if age <= 0.0:
		return 0.0
	if age < RISE_TIME:
		return 1.12 * sin(age / RISE_TIME * PI * 0.5)
	return lerpf(1.12, 1.0, minf((age - RISE_TIME) / 0.08, 1.0))
