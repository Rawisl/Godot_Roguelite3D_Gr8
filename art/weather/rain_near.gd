class_name RainNear
extends Node3D
## Rain in the world for the third-person view: falling streaks in a box in front of the camera
## and small splashes on the ground close to it. Both emitters follow the camera every frame, so
## drops only exist where the camera looks and only splashes within splash_reach are drawn; the
## screen overlay still draws the far rain. The drops live in world space, so turning the camera
## sweeps through the rain instead of dragging it along.

## Metres in front of the camera where the box of drops is centred, and its half size.
@export var drop_ahead := 11.0
@export var drop_extents := Vector3(11.0, 2.0, 11.0)
## Metres above the camera where drops start.
@export var drop_height := 7.0
## Splashes are drawn only this far in front of the camera, in metres.
@export var splash_reach := 14.0
## Height of the ground the splashes sit on.
@export var ground_y := 0.04
## Drops and splashes at full rain, as a share of the Graphics tab's particle limit.
@export var drop_share := 0.27
@export var splash_share := 0.1

var _drops: GPUParticles3D
var _splashes: GPUParticles3D
var _strength := 0.0


func _ready() -> void:
	_drops = _make_drops()
	_splashes = _make_splashes()
	add_child(_drops)
	add_child(_splashes)
	set_strength(0.0)


## 0 stops the rain (drops already falling finish their fall), 1 is full rain.
func set_strength(value: float) -> void:
	_strength = clampf(value, 0.0, 1.0)
	var on := _strength > 0.02
	_drops.emitting = on
	_splashes.emitting = on
	if on:
		_drops.amount_ratio = _strength
		_splashes.amount_ratio = _strength


## Removes every particle at once, for a change of view where a slow fade would look wrong.
func clear_now() -> void:
	for layer: GPUParticles3D in [_drops, _splashes]:
		layer.restart()
		layer.emitting = _strength > 0.02


## Sets the particle counts from the Graphics tab's particle limit.
func set_budget(limit: int) -> void:
	_drops.amount = maxi(int(limit * drop_share), 50)
	_splashes.amount = maxi(int(limit * splash_share), 20)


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
	_drops.global_position = eye + forward * drop_ahead + Vector3.UP * drop_height
	_drops.global_basis = Basis.looking_at(forward)
	var splash_centre := eye + forward * splash_reach * 0.55
	_splashes.global_position = Vector3(splash_centre.x, ground_y, splash_centre.z)
	_splashes.global_basis = Basis.looking_at(forward)


func _make_drops() -> GPUParticles3D:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = drop_extents
	process.direction = Vector3(0.18, -1.0, 0.05)
	process.spread = 3.0
	process.initial_velocity_min = 20.0
	process.initial_velocity_max = 25.0
	process.gravity = Vector3.ZERO
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.018, 0.75)
	mesh.material = _streak_material(Color(0.78, 0.84, 0.92, 0.35))
	var drops := GPUParticles3D.new()
	drops.name = "Drops"
	drops.process_material = process
	drops.draw_pass_1 = mesh
	drops.lifetime = 0.55
	drops.amount = 600
	drops.local_coords = false
	drops.visibility_aabb = AABB(Vector3(-16, -16, -16), Vector3(32, 24, 32))
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return drops


func _make_splashes() -> GPUParticles3D:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(splash_reach * 0.6, 0.0, splash_reach * 0.5)
	process.direction = Vector3.UP
	process.spread = 35.0
	process.initial_velocity_min = 0.6
	process.initial_velocity_max = 1.4
	process.gravity = Vector3(0, -9.8, 0)
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.3))
	grow.add_point(Vector2(1.0, 1.0))
	var scale_curve := CurveTexture.new()
	scale_curve.curve = grow
	process.scale_curve = scale_curve
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.8))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	var fade_texture := GradientTexture1D.new()
	fade_texture.gradient = fade
	process.color_ramp = fade_texture
	# A flat ring on the ground that grows and fades, like a drop hitting a puddle.
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.35, 0.35)
	mesh.orientation = PlaneMesh.FACE_Y
	mesh.material = _ring_material(Color(0.82, 0.88, 0.95, 0.6))
	var splashes := GPUParticles3D.new()
	splashes.name = "Splashes"
	splashes.process_material = process
	splashes.draw_pass_1 = mesh
	splashes.lifetime = 0.25
	splashes.amount = 220
	splashes.local_coords = false
	splashes.visibility_aabb = AABB(Vector3(-12, -2, -12), Vector3(24, 4, 24))
	splashes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return splashes


func _ring_material(color: Color) -> StandardMaterial3D:
	var ring := Gradient.new()
	ring.offsets = PackedFloat32Array([0.0, 0.55, 0.75, 1.0])
	ring.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = ring
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.albedo_color = color
	material.albedo_texture = texture
	return material


func _streak_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_color = color
	material.no_depth_test = false
	return material
