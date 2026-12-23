extends MultiMeshInstance3D
## Low flames that stand along the outer edge of the lord's ring of fire, from one side of the way out round to the
## other: the way itself stays clear. One MultiMesh, over the pool that burns for the same time.

const LOOK := preload("res://art/materials/demon_lord_flame.tres")
const RISE_TIME := 0.25
const SINK_TIME := 0.4
## Metres from one flame to the next, and the most of them.
const PACE := 1.1
const MOST := 40
## Metres kept from the way out, and in from the edge.
const CLEAR := 0.7
const INSIDE := 0.35

var _left := 0.0
var _age := 0.0
var _clock := 0.0


## In the tree already. area is a cone.
func light(area: DemonArea, seconds: float, look: DemonFxLook) -> void:
	name = "Flames"
	global_position = Vector3(area.origin.x, 0.05, area.origin.z)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = LOOK
	extra_cull_margin = 3.0
	_left = seconds
	var radius := maxf(area.reach - INSIDE, 0.5)
	var half := maxf(deg_to_rad(area.arc_deg) * 0.5 - CLEAR / radius, 0.0)
	var count := clampi(roundi(half * 2.0 * radius / PACE), 2, MOST)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = count
	for i in count:
		var way := area.way.rotated(Vector3.UP, lerpf(-half, half, float(i) / (count - 1)))
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * randf_range(1.0, 1.6)), way * radius))
	look.paint(self)
	_show()


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	_clock += delta
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	_show()


func _show() -> void:
	ShaderParams.set_param(self, &"rise", minf(_age / RISE_TIME, 1.0) * clampf(_left / SINK_TIME, 0.0, 1.0))
	ShaderParams.set_param(self, &"clock", _clock)
