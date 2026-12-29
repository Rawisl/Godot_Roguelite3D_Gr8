extends "res://levels/inferno/enemies/spider_thread.gd"
## An elite cinder spider's web: a net of the same silk, burning the same way. With a mate it hangs
## between the two; alone (to is null) a smaller one lies under its feet and goes where it goes.

## Metres across the net of a pair, and each side of the one under a lone spider.
const WIDTH := 3.0
const MAT := 2.6
const MAT_HEIGHT := 0.3
## Threads along the net and across it.
const ALONG := 4
const ACROSS := 6
## Beyond the outer threads, still on the web.
const EDGE := 0.2

## Set once: a mate that is freed later ends the net, it does not make it a lone one.
var _alone := false
var _nets: Array[MultiMesh] = []
var _cross_silk := ShaderMaterial.new()
var _cross_glow := ShaderMaterial.new()

## Lighter than the single thread's: a net has ten of them.
static var _net_mesh: ArrayMesh


func _hang() -> void:
	_alone = to == null
	if _net_mesh == null:
		_net_mesh = _strands(STRANDS.slice(0, 2), 14)
	_cross_silk.shader = SILK
	_cross_glow.shader = GLOW
	for layer: Array in [[ALONG, _silk], [ALONG, _glow], [_cross_count(), _cross_silk], [_cross_count(), _cross_glow]]:
		var net := MultiMesh.new()
		net.transform_format = MultiMesh.TRANSFORM_3D
		net.mesh = _net_mesh
		net.instance_count = layer[0]
		_nets.append(net)
		var threads := MultiMeshInstance3D.new()
		threads.multimesh = net
		threads.material_override = layer[1]
		threads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		threads.extra_cull_margin = 2.0
		_line.add_child(threads)
	_drips.amount = 24


func _physics_process(delta: float) -> void:
	super(delta)
	for name_: StringName in [&"heat", &"grow"]:
		_cross_silk.set_shader_parameter(name_, _silk.get_shader_parameter(name_))
		_cross_glow.set_shader_parameter(name_, _glow.get_shader_parameter(name_))


func _cross_count() -> int:
	return ALONG if _alone else ACROSS


func _holds() -> bool:
	if _alone:
		return is_instance_valid(from) and not from.is_dead and from.mate == null
	return super()


## Its length, its width, and the way its length runs.
func _measure() -> Array:
	if _alone:
		return [MAT, MAT, Vector3.RIGHT]
	var way := to.global_position - from.global_position
	way.y = 0.0
	return [maxf(way.length(), 0.05), WIDTH, way.normalized() if way.length() > 0.05 else Vector3.RIGHT]


func _touches(point: Vector3) -> bool:
	var size := _measure()
	var way: Vector3 = size[2]
	var off := point - global_position
	return absf(off.dot(way)) <= size[0] * 0.5 + EDGE and absf(off.dot(way.cross(Vector3.UP))) <= size[1] * 0.5 + EDGE


func _stretch() -> void:
	var size := _measure()
	var length: float = size[0]
	var width: float = size[1]
	var way: Vector3 = size[2]
	if _alone:
		global_position = from.global_position + Vector3.UP * MAT_HEIGHT
	else:
		global_position = (from.global_position + to.global_position) * 0.5 + Vector3.UP * HEIGHT
	_line.global_basis = Basis(way, Vector3.UP, way.cross(Vector3.UP))
	for net: MultiMesh in _nets.slice(0, 2):
		for i in net.instance_count:
			var place := (float(i) / (net.instance_count - 1) - 0.5) * width
			net.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(length, 1.0, 1.0)), Vector3(0.0, 0.0, place)))
	var turned := Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(width, 1.0, 1.0))
	for net: MultiMesh in _nets.slice(2):
		for i in net.instance_count:
			var place := (float(i) / (net.instance_count - 1) - 0.5) * length
			net.set_instance_transform(i, Transform3D(turned, Vector3(place, 0.0, 0.0)))
	for material in [_silk, _glow]:
		material.set_shader_parameter(&"span", length)
	for material in [_cross_silk, _cross_glow]:
		material.set_shader_parameter(&"span", width)
	_drips.global_basis = _line.global_basis
	_drips.position.y = -0.1
	_drips.emission_box_extents = Vector3(length * 0.45, 0.02, width * 0.45)


func _part() -> void:
	set_physics_process(false)
	for i in 5:
		Fx.embers(get_parent(), global_position + Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)), 6, 2.5)
	queue_free()
