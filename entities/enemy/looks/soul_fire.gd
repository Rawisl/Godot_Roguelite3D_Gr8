class_name SoulFire
extends Node3D
## The Underlord's soul fire: the flame on the skull of his staff, or a soul that circles him.

const SHADER := preload("res://entities/enemy/looks/soul_fire.gdshader")
const NOISE := preload("res://entities/enemy/looks/soul_noise.png")
## Sizes in the model's metres.
const FLAME := Vector3(0.8, 1.15, 0.8)
const SOUL := Vector3(0.42, 0.95, 0.42)
const ORBIT := 1.12
const ORBIT_HEIGHT := 1.15

static var _box: ArrayMesh
static var _spark: SphereMesh

## 0..1 round the circle, for a soul; below 0 for the flame.
var beat := -1.0
var _time := 0.0
var _material := ShaderMaterial.new()


static func flame() -> SoulFire:
	return _make(-1.0)


static func circling(p_beat: float) -> SoulFire:
	return _make(p_beat)


static func _make(p_beat: float) -> SoulFire:
	var fire := SoulFire.new()
	fire.beat = p_beat
	return fire


func _init() -> void:
	add_to_group(HitReactionManager.NO_FLASH_GROUP)


func _ready() -> void:
	if _box == null:
		_box = _fire_box()
	var lying := beat >= 0.0
	_material.shader = SHADER
	_material.set_shader_parameter(&"noise", NOISE)
	_material.set_shader_parameter(&"seed", maxf(beat, 0.0) * 9.0)
	_material.set_shader_parameter(&"soul", 1.0 if lying else 0.0)
	_material.set_shader_parameter(&"bend", 0.16 if lying else 0.0)
	var node := MeshInstance3D.new()
	node.mesh = _box
	node.material_override = _material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The fire lies along its own Y; a soul's head goes first, so its tail points back.
	node.basis = Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN).scaled_local(SOUL) if lying \
			else Basis.from_scale(FLAME)
	add_child(node)
	add_child(_sparks(lying))
	_place()


func _process(delta: float) -> void:
	_time += delta
	_place()


## The flame stays upright however the staff is held; a soul flies its circle head first.
func _place() -> void:
	if beat < 0.0:
		_stand_up()
		return
	var at := _path(_time)
	transform = Transform3D(Basis.looking_at(_path(_time + 0.05) - at, Vector3.UP), at)


func _stand_up() -> void:
	var staff := get_parent() as Node3D
	# A staff at no size, on a boss whose bones have not grown yet, has no upright to turn to.
	if not is_inside_tree() or staff == null or is_zero_approx(staff.global_basis.determinant()):
		return
	global_basis = Basis().scaled(staff.global_basis.get_scale())


func _path(t: float) -> Vector3:
	var turn := t * 1.1 + beat * TAU
	var out := ORBIT + sin(t * 0.7 + beat * TAU * 2.0) * 0.16
	return Vector3(cos(turn) * out, ORBIT_HEIGHT + sin(t * 1.3 + beat * TAU * 3.0) * 0.33, sin(turn) * out)


## A box a metre each way, standing on the origin.
static func _fire_box() -> ArrayMesh:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var arrays := box.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i].y += 0.5
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Little solid beads thrown off the fire.
func _sparks(lying: bool) -> CPUParticles3D:
	if _spark == null:
		_spark = SphereMesh.new()
		_spark.radius = 0.5
		_spark.height = 1.0
		_spark.radial_segments = 6
		_spark.rings = 3
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.vertex_color_use_as_albedo = true
		_spark.material = glow
	var sparks := CPUParticles3D.new()
	sparks.mesh = _spark
	sparks.amount = 5 if lying else 8
	sparks.lifetime = 0.8
	sparks.local_coords = false
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.1 if lying else 0.16
	sparks.position.y = 0.0 if lying else 0.3
	sparks.direction = Vector3.UP
	sparks.spread = 40.0
	sparks.gravity = Vector3(0, 0.5 if lying else 1.8, 0)
	sparks.initial_velocity_min = 0.05
	sparks.initial_velocity_max = 0.2 if lying else 0.7
	sparks.scale_amount_min = 0.03
	sparks.scale_amount_max = 0.06
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	sparks.scale_amount_curve = shrink
	var cool := Gradient.new()
	cool.colors = PackedColorArray([Color("e6ccff"), Color("6a24d8")])
	sparks.color_ramp = cool
	return sparks
