class_name FootDust
extends CPUParticles3D
## A light puff of earth-coloured dust at the commander's feet while it moves. Child of the commander
## (its origin is at the feet); the commander calls set_moving every tick. The puffs stay where they
## are made, rise a little and fade out. CPU particles keep it cheap on the Web build.

## Colour of the puffs: env_dirt (#A88D63) lightened so it shows against the dirt of the arena; the
## alpha is how dense they start.
@export var dust_color: Color = Color(0.925, 0.835, 0.655, 0.8)
@export var puff_size: float = 0.42
## Metres a puff grows to over its life, as a share of its start size.
@export var growth: float = 1.8
## Puffs alive at once; over the 0.55 s life this sets how often a new puff appears (7 is about 13 a second).
@export var puff_count: int = 7


func _ready() -> void:
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	emitting = false
	amount = puff_count
	lifetime = 0.55
	local_coords = false
	randomness = 0.5
	position = Vector3(0.0, 0.06, 0.0)
	emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emission_sphere_radius = 0.2
	direction = Vector3.UP
	spread = 50.0
	initial_velocity_min = 0.1
	initial_velocity_max = 0.4
	gravity = Vector3(0.0, 0.25, 0.0)
	damping_min = 0.3
	damping_max = 0.6
	scale_amount_min = 0.7
	scale_amount_max = 1.0
	var scale_curve_resource := Curve.new()
	scale_curve_resource.add_point(Vector2(0.0, 1.0 / growth))
	scale_curve_resource.add_point(Vector2(1.0, 1.0))
	scale_amount_curve = scale_curve_resource
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(dust_color, 0.0), dust_color, Color(dust_color, 0.0)])
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	color_ramp = ramp
	var puff := GradientTexture2D.new()
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	puff.width = 64
	puff.height = 64
	var soft := Gradient.new()
	soft.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	puff.gradient = soft
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.albedo_texture = puff
	material.no_depth_test = false
	var quad := QuadMesh.new()
	quad.size = Vector2(puff_size, puff_size)
	quad.material = material
	mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func set_moving(moving: bool) -> void:
	if emitting != moving:
		emitting = moving
