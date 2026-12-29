extends Node3D
## The lava silk between two cinder spiders: a few twisted strands that sag, with drops of fire running
## along them and dripping off. It hangs dull while they spin it, then burns the commander who walks
## through it; a dodge goes through clean.

const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const SILK := preload("res://levels/inferno/enemies/fx/silk.gdshader")
const GLOW := preload("res://levels/inferno/enemies/fx/silk_glow.gdshader")
const HEIGHT := 0.6
## It parts when they are further apart than this.
const SNAP := 13.0
const TOUCH := 0.5
const TICK := 0.55
const DAMAGE := 0.8
## [place round the twist, looseness, thickness] of each strand.
const STRANDS: Array[Vector3] = [Vector3(0.0, 0.0, 0.028), Vector3(2.1, 0.0, 0.024), Vector3(4.2, 0.0, 0.02),
		Vector3(1.0, 1.0, 0.011), Vector3(3.6, 0.7, 0.009)]
const SEGMENTS := 28
const SIDES := 4

var from: Node3D
var to: Node3D
var arming := 0.9

var _silk := ShaderMaterial.new()
var _glow := ShaderMaterial.new()
var _drips: CPUParticles3D
var _line: Node3D
var _age := 0.0
var _burn := 0.0

static var _mesh: ArrayMesh
static var _core: ArrayMesh


func _ready() -> void:
	if _mesh == null:
		_mesh = _strands(STRANDS)
		_core = _strands(STRANDS.slice(0, 3))
	_silk.shader = SILK
	_glow.shader = GLOW
	_line = Node3D.new()
	add_child(_line)
	_drips = Fx.rising(0.1, 14, Fx.FIRE, 0.45, 0.11)
	_drips.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_drips.direction = Vector3.DOWN
	_drips.initial_velocity_min = 0.0
	_drips.initial_velocity_max = 0.2
	_drips.gravity = Vector3.DOWN * 4.0
	_drips.local_coords = false
	_drips.emitting = false
	add_child(_drips)
	_hang()
	_stretch()


## Hangs the silk on _line.
func _hang() -> void:
	for layer: Array in [[_mesh, _silk], [_core, _glow]]:
		var strand := MeshInstance3D.new()
		strand.mesh = layer[0]
		strand.material_override = layer[1]
		strand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The vertex shader moves it well outside the straight tube the mesh is.
		strand.extra_cull_margin = 2.0
		_line.add_child(strand)


## One tube a strand, straight along x from -0.5 to 0.5; the shader shapes them.
static func _strands(strands: Array, segments := SEGMENTS) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for strand: Vector3 in strands:
		for i in segments:
			for k in SIDES:
				for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1),
						Vector2i(0, 1)]:
					var around := TAU * (k + corner.y) / SIDES
					tool.set_uv2(Vector2(strand.x, strand.y))
					tool.add_vertex(Vector3(float(i + corner.x) / segments - 0.5, sin(around) * strand.z,
							cos(around) * strand.z))
	return tool.commit()


func _physics_process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	if not _holds():
		_part()
		return
	_age += delta
	var hot := clampf((_age - arming * 0.8) / (arming * 0.2), 0.0, 1.0)
	for material in [_silk, _glow]:
		material.set_shader_parameter(&"heat", hot)
		material.set_shader_parameter(&"grow", clampf(_age / (arming * 0.8), 0.0, 1.0))
	_drips.emitting = hot >= 1.0
	_stretch()
	if _age < arming:
		return
	_burn -= delta
	var hero: Node3D = from.hero()
	if hero == null or _burn > 0.0 or hero.get(&"is_dodging") == true:
		return
	if _touches(hero.global_position) and from.hurt_hero(DAMAGE):
		_burn = TICK
		from.sfx(&"inf_burn", hero.global_position)


## False once it has come apart.
func _holds() -> bool:
	return is_instance_valid(from) and is_instance_valid(to) and not from.is_dead and not to.is_dead \
			and from.mate == to and from.global_position.distance_to(to.global_position) <= SNAP


func _touches(point: Vector3) -> bool:
	var a := Vector2(from.global_position.x, from.global_position.z)
	var b := Vector2(to.global_position.x, to.global_position.z)
	var at := Vector2(point.x, point.z)
	return at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b)) <= TOUCH


func _stretch() -> void:
	var a := from.global_position + Vector3.UP * HEIGHT
	var b := to.global_position + Vector3.UP * HEIGHT
	var way := b - a
	var length := maxf(way.length(), 0.05)
	var along := way / length if way.length() > 0.05 else Vector3.RIGHT
	var side := along.cross(Vector3.UP).normalized()
	var upright := Basis(along, side.cross(along).normalized(), side)
	global_position = (a + b) * 0.5
	_line.global_transform.basis = upright.scaled_local(Vector3(length, 1, 1))
	_silk.set_shader_parameter(&"span", length)
	_glow.set_shader_parameter(&"span", length)
	_drips.global_transform.basis = upright
	_drips.position.y = -0.2
	_drips.emission_box_extents = Vector3(length * 0.45, 0.02, 0.05)


func _part() -> void:
	set_physics_process(false)
	for i in 5:
		Fx.embers(get_parent(), global_position + _line.global_transform.basis.x * (i - 2) * 0.2, 6, 2.5)
	queue_free()
