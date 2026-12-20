class_name FogNear
extends Node3D
## Fog in the world for the third-person view, in two layers that follow the camera like the near
## rain and sand, with the particles in world space:
## - large soft puffs drifting slowly in a box in front of the camera;
## - flat mist lying on the ground around and in front of the camera.
## Both thin out inside a clear circle around the commander (set_clear_circle) but keep a light
## layer there, so enemies near the commander stay visible and the fog still reads up close.

## Metres in front of the camera where the box of puffs is centred, and its half size.
@export var box_ahead := 20.0
@export var box_extents := Vector3(18.0, 1.2, 17.0)
## Height of the box centre above the ground.
@export var box_height := 2.2
## Metres in front of the camera where the ground mist is centred, and its half size.
@export var ground_ahead := 11.0
@export var ground_extents := Vector3(12.0, 0.12, 10.0)
## Height of the ground mist above the ground.
@export var ground_height := 0.3
## Direction and speed the fog drifts at.
@export var drift := Vector3(1.0, 0.0, 0.4)
@export var drift_speed := Vector2(0.4, 1.0)
## Puffs and ground mist at full fog, as a share of the Graphics tab's particle limit.
@export var puff_share := 0.047
@export var ground_share := 0.02
@export var color := Color(0.79, 0.81, 0.82, 0.75)
@export var ground_color := Color(0.82, 0.84, 0.86, 0.45)
## Share of the fog kept inside the clear circle, for the puffs and the ground mist.
@export_range(0.0, 1.0) var clear_keep := 0.22
@export_range(0.0, 1.0) var ground_clear_keep := 0.6

const PUFF_SHADER := preload("res://art/weather/fog_puff.gdshader")

## CPU particles: GPU ones compiled a process shader of about two seconds while the web build
## loaded. They have no amount ratio, so a lighter fog fades its puffs instead of thinning them.
var _puffs: CPUParticles3D
var _ground: CPUParticles3D
var _materials: Array[ShaderMaterial] = []
## Full-fog colour of each material, by index in _materials.
var _tints: Array[Color] = []
var _strength := 0.0


func _ready() -> void:
	# Keeps following the camera while the game is paused: the defeat and victory views move the
	# camera over a paused arena, and a fog held still there shows as a flat sheet.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var puff_mesh := QuadMesh.new()
	puff_mesh.size = Vector2(9.0, 5.0)
	puff_mesh.material = _make_material(color, clear_keep, true, 1.6, 1.2)
	_puffs = _make_layer("Puffs", box_extents, puff_mesh, 7.0, 0.8, 1.4)
	var ground_mesh := QuadMesh.new()
	ground_mesh.size = Vector2(10.0, 10.0)
	ground_mesh.orientation = PlaneMesh.FACE_Y
	ground_mesh.material = _make_material(ground_color, ground_clear_keep, false, 0.0, 0.25)
	_ground = _make_layer("GroundMist", ground_extents, ground_mesh, 9.0, 0.7, 1.3)
	add_child(_puffs)
	add_child(_ground)
	set_strength(0.0)


## 0 stops the fog (puffs already out fade on their own), 1 is full fog.
func set_strength(value: float) -> void:
	_strength = clampf(value, 0.0, 1.0)
	var on := _strength > 0.02
	for layer in [_puffs, _ground]:
		layer.emitting = on
	# Also at 0: CPU particles left over after the switch to the top-down view would otherwise
	# stay on screen at full strength until their lifetime ran out.
	for i in _materials.size():
		var tint := _tints[i]
		_materials[i].set_shader_parameter(&"color", Color(tint, tint.a * _strength))


## Removes every particle at once, for a change of view where a slow fade would look wrong.
func clear_now() -> void:
	for layer: CPUParticles3D in [_puffs, _ground]:
		layer.restart()
		layer.emitting = _strength > 0.02


## Sets the particle counts from the Graphics tab's particle limit.
func set_budget(limit: int) -> void:
	_puffs.amount = maxi(int(limit * puff_share), 12)
	_ground.amount = maxi(int(limit * ground_share), 8)


## The fog thins out within radius of centre; a radius of 0 turns the clear circle off.
func set_clear_circle(centre: Vector3, radius: float) -> void:
	for material in _materials:
		material.set_shader_parameter(&"clear_centre", centre)
		material.set_shader_parameter(&"clear_radius", radius)


func _process(_delta: float) -> void:
	if _strength <= 0.02:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var forward := -camera.global_basis.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD
	var eye := camera.global_position
	var centre := eye + forward * box_ahead
	_puffs.global_position = Vector3(centre.x, box_height, centre.z)
	var ground := eye + forward * ground_ahead
	_ground.global_position = Vector3(ground.x, ground_height, ground.z)


func _make_material(tint: Color, keep: float, billboard: bool, ground_fade: float,
		soft_depth: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = PUFF_SHADER
	material.set_shader_parameter(&"color", tint)
	material.set_shader_parameter(&"clear_keep", keep)
	material.set_shader_parameter(&"billboard", billboard)
	material.set_shader_parameter(&"ground_fade", ground_fade)
	material.set_shader_parameter(&"soft_depth", soft_depth)
	_materials.append(material)
	_tints.append(tint)
	return material


func _make_layer(node_name: String, extents: Vector3, mesh: Mesh, lifetime: float,
		scale_min: float, scale_max: float) -> CPUParticles3D:
	var layer := CPUParticles3D.new()
	layer.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	layer.emission_box_extents = extents
	var flat := Vector3(drift.x, 0.0, drift.z)
	layer.direction = flat.normalized() if flat.length() > 0.01 else Vector3.RIGHT
	layer.spread = 20.0
	layer.initial_velocity_min = drift_speed.x
	layer.initial_velocity_max = drift_speed.y
	layer.gravity = Vector3.ZERO
	layer.scale_amount_min = scale_min
	layer.scale_amount_max = scale_max
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	layer.color_ramp = fade
	layer.name = node_name
	layer.mesh = mesh
	layer.lifetime = lifetime
	layer.preprocess = lifetime * 0.5
	layer.amount = 40
	layer.local_coords = false
	layer.visibility_aabb = AABB(Vector3(-40, -8, -40), Vector3(80, 16, 80))
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return layer
