class_name NecroCloud
extends NecroSpell

## A poison cloud: a few layered sheets of cloud texture floating height metres up. For gather_time it
## stays put and grows from nothing (the boss's windup); then it drifts after the commander at a set
## speed for its lifetime. A warning ring on the ground follows right under it.
## Every spacing metres of its path (and once where it ends) it lets a drip fall, which lands drip_time
## later: on_drop runs there (the boss adds it to the poison trail). It does no damage itself. Once its
## time is up it stops, fades and stays until its last drip has landed.

const LAYERS := 3
const TELEGRAPH_MATERIAL: ShaderMaterial = preload("res://art/materials/telegraph_ring.tres")
## Values of the telegraph shader's shape uniform (see TelegraphFxManager).
const SHAPE_RING := 0

var target: Node3D
var speed: float = 4.0
var lifetime: float = 3.0
var spacing: float = 1.0
var height: float = 4.0
var drip_time: float = 0.5
var on_drop: Callable
## Seconds it gathers in place, growing, before it starts to move and drip.
var gather_time: float = 0.0

var _gathered: float = 0.0
var _t: float = 0.0
var _since_drop: float = 0.0
var _ended: bool = false
var _drips: Array[Dictionary] = []
var _sheets: Array[MeshInstance3D] = []
var _ring: MeshInstance3D
var _drip_mesh: SphereMesh


func setup(p_target: Node3D, p_speed: float, p_lifetime: float, p_spacing: float, p_height: float, p_drip_time: float,
		radius: float, ring_radius: float, cloud_material: Material, drip_material: Material) -> void:
	target = p_target
	speed = p_speed
	lifetime = p_lifetime
	spacing = p_spacing
	height = p_height
	drip_time = p_drip_time
	add_to_group(&"necro_hitzone")
	for i in LAYERS:
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * radius * 2.0 * (1.0 - 0.18 * float(i))
		var sheet := MeshInstance3D.new()
		sheet.mesh = quad
		sheet.material_override = cloud_material
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sheet.position = Vector3(0.0, height + 0.25 * float(i), 0.0)
		add_child(sheet)
		_sheets.append(sheet)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * (ring_radius + 0.3)
	_ring = MeshInstance3D.new()
	_ring.mesh = plane
	_ring.material_override = TELEGRAPH_MATERIAL
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = 0.05
	add_child(_ring)
	ShaderParams.set_param(_ring, &"shape", SHAPE_RING)
	ShaderParams.set_param(_ring, &"radius", ring_radius)
	ShaderParams.set_param(_ring, &"half_arc", PI)
	ShaderParams.set_param(_ring, &"box_width", 0.0)
	ShaderParams.set_param(_ring, &"progress", 1.0)
	ShaderParams.set_param(_ring, &"fade", 1.0)
	_drip_mesh = SphereMesh.new()
	_drip_mesh.radius = 0.15 * size
	_drip_mesh.height = 0.3 * size
	_drip_mesh.material = drip_material


## The ring under the cloud, for the tests.
func ring() -> MeshInstance3D:
	return _ring


## True while the cloud still gathers in place.
func is_gathering() -> bool:
	return _gathered < gather_time


func tick(delta: float) -> bool:
	if is_gathering():
		_gathered += delta
		var k := clampf(_gathered / maxf(0.01, gather_time), 0.0, 1.0)
		for sheet in _sheets:
			sheet.scale = Vector3.ONE * lerpf(0.05, 1.0, k)
		_ring.visible = false
		_drift_sheets()
		return true
	_ring.visible = true
	_t += delta
	_tick_drips(delta)
	_drift_sheets()
	if _ended:
		var k := clampf(1.0 - (_t - lifetime) / maxf(0.01, drip_time), 0.0, 1.0)
		for sheet in _sheets:
			sheet.transparency = 1.0 - k
		_ring.visible = false
		return not _drips.is_empty()
	if _t >= lifetime:
		_ended = true
		_start_drip()
		return true
	if target != null and is_instance_valid(target):
		var to := target.global_position - global_position
		to.y = 0.0
		var step := minf(speed * delta, to.length())
		if to.length_squared() > 0.0001:
			global_position += to.normalized() * step
			_since_drop += step
	if _since_drop >= spacing:
		_since_drop = 0.0
		_start_drip()
	return true


## The sheets turn slowly against each other and bob a little, so the cloud looks alive.
func _drift_sheets() -> void:
	for i in _sheets.size():
		var sheet := _sheets[i]
		sheet.rotation = Vector3(-PI * 0.5, _t * (0.4 + 0.25 * float(i)) * (1.0 if i % 2 == 0 else -1.0), 0.0)
		sheet.position.y = height + 0.25 * float(i) + sin(_t * 2.0 + float(i)) * 0.08


func pending_drips() -> int:
	return _drips.size()


func _start_drip() -> void:
	var spot := global_position
	var drop := MeshInstance3D.new()
	drop.mesh = _drip_mesh
	drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drop)
	drop.global_position = spot + Vector3.UP * height
	_drips.append({"spot": spot, "left": drip_time, "node": drop})


func _tick_drips(delta: float) -> void:
	var i := 0
	while i < _drips.size():
		var drip := _drips[i]
		drip.left = float(drip.left) - delta
		var node := drip.node as MeshInstance3D
		var k := clampf(1.0 - float(drip.left) / maxf(0.01, drip_time), 0.0, 1.0)
		if is_instance_valid(node):
			node.global_position = (drip.spot as Vector3) + Vector3.UP * height * (1.0 - k * k)
		if float(drip.left) > 0.0:
			i += 1
			continue
		if is_instance_valid(node):
			node.queue_free()
		if on_drop.is_valid():
			on_drop.call(drip.spot)
		_drips.remove_at(i)
