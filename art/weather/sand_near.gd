class_name SandNear
extends Node3D
## Sandstorm in the world for the third-person view: grains and dust puffs blown along one fixed
## wind direction, in a box in front of the camera. Like the near rain, the particles live in world
## space and the box follows the camera, so the wind keeps its direction when the camera turns.

## Direction the wind blows, in world space; only x and z are used.
@export var wind_direction := Vector3(1.0, 0.0, 0.35)
## Metres in front of the camera where the box is centred, and its half size.
@export var box_ahead := 10.0
@export var box_extents := Vector3(13.0, 2.2, 13.0)
## Height of the box centre above the ground.
@export var box_height := 2.0
## Grains and puffs at full storm, as a share of the Graphics tab's particle limit.
@export var grain_share := 0.27
@export var puff_share := 0.04

var _grains: GPUParticles3D
var _puffs: GPUParticles3D
var _strength := 0.0


func _ready() -> void:
	_grains = _make_grains()
	_puffs = _make_puffs()
	add_child(_grains)
	add_child(_puffs)
	set_strength(0.0)


## The wind direction flattened to the ground and normalised.
func wind() -> Vector3:
	var flat := Vector3(wind_direction.x, 0.0, wind_direction.z)
	return flat.normalized() if flat.length() > 0.01 else Vector3.RIGHT


## 0 stops the storm (particles in the air finish their flight), 1 is full storm.
func set_strength(value: float) -> void:
	_strength = clampf(value, 0.0, 1.0)
	var on := _strength > 0.02
	_grains.emitting = on
	_puffs.emitting = on
	if on:
		_grains.amount_ratio = _strength
		_puffs.amount_ratio = _strength


## Removes every particle at once, for a change of view where a slow fade would look wrong.
func clear_now() -> void:
	for layer: GPUParticles3D in [_grains, _puffs]:
		layer.restart()
		layer.emitting = _strength > 0.02


## Sets the particle counts from the Graphics tab's particle limit.
func set_budget(limit: int) -> void:
	_grains.amount = maxi(int(limit * grain_share), 50)
	_puffs.amount = maxi(int(limit * puff_share), 10)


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
	var look := -camera.global_basis.z
	var ahead := eye + forward * box_ahead
	if look.y < -0.4:
		# A camera looking steeply down: centre the box where it looks at the ground.
		ahead = eye + look * (eye.y / -look.y)
	# Emit a little upwind, so the box in view is full when the grains cross it.
	var centre := ahead - wind() * 4.0
	centre.y = box_height
	_grains.global_position = centre
	_puffs.global_position = centre + Vector3.UP * 0.8


func _make_grains() -> GPUParticles3D:
	# Short streaks stretched along their flight, so the wind reads at a glance.
	var process := _flow(13.0, 18.0, 0.0)
	process.particle_flag_align_y = true
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.03, 0.45)
	var material := _soft_material(Color(0.96, 0.84, 0.62, 0.75), 16)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = material
	return _make_emitter("Grains", process, mesh, 1.3)


func _make_puffs() -> GPUParticles3D:
	var process := _flow(6.0, 9.0, 1.5)
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.5))
	grow.add_point(Vector2(1.0, 1.3))
	var scale_curve := CurveTexture.new()
	scale_curve.curve = grow
	process.scale_curve = scale_curve
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var fade_texture := GradientTexture1D.new()
	fade_texture.gradient = fade
	process.color_ramp = fade_texture
	# Puffs keep clear of the ground, where their quads would show a hard edge.
	process.emission_box_extents.y = 0.6
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2.6, 1.6)
	mesh.material = _soft_material(Color(0.82, 0.66, 0.44, 0.3), 64)
	return _make_emitter("Puffs", process, mesh, 2.2)


## Particles pushed along the wind at these speeds, with a little up and down drift.
func _flow(speed_min: float, speed_max: float, drift: float) -> ParticleProcessMaterial:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = box_extents
	process.direction = wind() + Vector3(0.0, -0.04, 0.0)
	process.spread = 4.0
	process.initial_velocity_min = speed_min
	process.initial_velocity_max = speed_max
	process.gravity = Vector3.ZERO
	process.turbulence_enabled = drift > 0.0
	process.turbulence_noise_strength = drift
	process.turbulence_noise_scale = 6.0
	process.turbulence_influence_min = 0.05
	process.turbulence_influence_max = 0.12
	return process


func _make_emitter(node_name: String, process: ParticleProcessMaterial, mesh: Mesh,
		lifetime: float) -> GPUParticles3D:
	var emitter := GPUParticles3D.new()
	emitter.name = node_name
	emitter.process_material = process
	emitter.draw_pass_1 = mesh
	emitter.lifetime = lifetime
	emitter.amount = 300
	emitter.local_coords = false
	emitter.visibility_aabb = AABB(Vector3(-36, -6, -36), Vector3(72, 12, 72))
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return emitter


## Unshaded billboard with a round soft edge.
func _soft_material(color: Color, size: int) -> StandardMaterial3D:
	var dot := Gradient.new()
	dot.set_color(0, Color(1, 1, 1, 1))
	dot.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = dot
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = size
	texture.height = size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_color = color
	material.albedo_texture = texture
	return material
