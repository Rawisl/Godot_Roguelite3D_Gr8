class_name NecroCloud
extends NecroSpell

## A poison cloud: a few layered clumps of toon puffs floating height metres up, a skull in its
## belly and rain under it. For gather_time it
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
var _drip_mesh: Mesh
var _material: ShaderMaterial
var _skull: MeshInstance3D
var _rain: CPUParticles3D


func setup(p_target: Node3D, p_speed: float, p_lifetime: float, p_spacing: float, p_height: float, p_drip_time: float,
		radius: float, ring_radius: float, cloud_material: Material, drip_material: Material) -> void:
	CoopMode.repeat(self, &"setup", [p_target, p_speed, p_lifetime, p_spacing, p_height, p_drip_time, radius, ring_radius, cloud_material, drip_material])
	target = p_target
	speed = p_speed
	lifetime = p_lifetime
	spacing = p_spacing
	height = p_height
	drip_time = p_drip_time
	add_to_group(&"necro_hitzone")
	_material = cloud_material.duplicate() as ShaderMaterial if cloud_material is ShaderMaterial else null
	for i in LAYERS:
		var sheet := NecroFx.mesh_node(NecroFx.clump(radius * (1.0 - 0.2 * float(i)), 11 + i),
				_material if _material != null else cloud_material)
		sheet.position = Vector3(0.0, height + 0.25 * float(i), 0.0)
		add_child(sheet)
		_sheets.append(sheet)
	_skull = NecroFx.mesh_node(NecroFx.skull(), NecroFx.solid(&"bone"))
	_skull.scale = Vector3.ONE * radius * 0.6 / maxf(0.01, _skull.mesh.get_aabb().get_longest_axis_size())
	_skull.position.y = height - radius * 0.45
	add_child(_skull)
	_rain = NecroFx.particles(NecroFx.shard(), NecroFx.solid(&"crystal"), 22, 0.55, 0.22 * size)
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(radius * 0.6, 0.2, radius * 0.6)
	_rain.direction = Vector3.DOWN
	_rain.spread = 4.0
	_rain.gravity = Vector3.DOWN * 22.0
	_rain.initial_velocity_min = 4.0
	_rain.initial_velocity_max = 7.0
	_rain.angle_min = 0.0
	_rain.angle_max = 0.0
	_rain.position.y = height - radius * 0.3
	_rain.emitting = false
	add_child(_rain)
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
	_drip_mesh = NecroFx.shard()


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
		_skull.visible = k > 0.6
		_fade_to(k)
		_ring.visible = false
		_drift_sheets()
		return true
	_ring.visible = true
	_rain.emitting = true
	_skull.visible = true
	_t += delta
	_tick_drips(delta)
	_drift_sheets()
	if _ended:
		var k := clampf(1.0 - (_t - lifetime) / maxf(0.01, drip_time), 0.0, 1.0)
		_fade_to(k)
		_skull.visible = k > 0.5
		_rain.emitting = false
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


## Dithered, so what stands under the cloud still shows through it.
func _fade_to(k: float) -> void:
	if _material != null:
		_material.set_shader_parameter(&"fade", 0.82 * k)


## The clumps turn slowly against each other and bob a little, so the cloud looks alive.
func _drift_sheets() -> void:
	for i in _sheets.size():
		var sheet := _sheets[i]
		sheet.rotation = Vector3(0.0, _t * (0.4 + 0.25 * float(i)) * (1.0 if i % 2 == 0 else -1.0), 0.0)
		sheet.position.y = height + 0.25 * float(i) + sin(_t * 2.0 + float(i)) * 0.08
	_skull.rotation.y = sin(_t * 1.4) * 0.6


func pending_drips() -> int:
	return _drips.size()


func _start_drip() -> void:
	var spot := global_position
	var drop := MeshInstance3D.new()
	drop.mesh = _drip_mesh
	drop.material_override = NecroFx.solid(&"crystal")
	drop.scale = Vector3(0.45, 0.6, 0.45) * size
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
