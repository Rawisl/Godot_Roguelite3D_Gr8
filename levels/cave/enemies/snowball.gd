extends "res://levels/cave/enemies/choppable.gd"
## The snowball an elite troll sends rolling. It goes straight, and the further it rolls the bigger, faster and harder
## it gets. While it is still small the sword breaks it. It bursts on whoever it hits, on a wall or at the end of its way.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const SNOW := Color(0.9, 0.96, 1.0)
const TRAIL_GAP := 0.12
## The world and the structures.
const WALLS := 1 | 8

var _source: Enemy
var _numbers: SnowTrollData
var _way := Vector3.FORWARD
var _damage := 0
## Its radius as it leaves and at its biggest.
var _radius_from := 0.0
var _radius_to := 0.0
var _gone := 0.0
var _trail_left := 0.0
var _ball: MeshInstance3D

static var _material: StandardMaterial3D
static var _mesh: ArrayMesh


## Call before it is added to the tree.
func setup(source: Enemy, numbers: SnowTrollData, way: Vector3, damage: int, size := 1.0) -> void:
	_source = source
	_numbers = numbers
	_way = Vector3(way.x, 0.0, way.z).normalized()
	_damage = damage
	for_ally = BattleSide.is_ally(source)
	_radius_from = numbers.ball_radius_from * size
	_radius_to = numbers.ball_radius_to * size
	radius = _radius_from
	cuts_left = numbers.ball_cuts


func _ready() -> void:
	super()
	_ball = make_ball()
	add_child(_ball)
	_place_ball()


static func make_ball() -> MeshInstance3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.albedo_color = Color(0.5, 0.54, 0.58)
		_material.roughness = 1.0
		_mesh = _lumpy_ball()
	var ball := MeshInstance3D.new()
	ball.mesh = _mesh
	ball.material_override = _material
	return ball


## A ball of radius 1 pressed together by hand: round, with dents that show it turning.
static func _lumpy_ball() -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 20
	sphere.rings = 11
	var arrays := sphere.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		var point := points[index]
		var dent := sin(point.x * 5.0 + 1.0) * sin(point.y * 4.0) * sin(point.z * 5.0 + 2.0)
		tool.add_vertex(point * (0.96 + 0.1 * dent))
	tool.generate_normals()
	return tool.commit()


## How far it has grown, 0 to 1.
func growth() -> float:
	return clampf(_gone / _numbers.ball_reach, 0.0, 1.0)


func _can_be_cut() -> bool:
	return growth() < _numbers.ball_cut_until


func _on_cut() -> void:
	Fx.shards(get_parent(), _ball.global_position, 6, 1.4, 0.2, 0.4)
	Fx.cloud(get_parent(), _ball.global_position, radius, 8, 0.7, SNOW)
	EventBus.sfx_requested.emit(&"guard_break", global_position, -1)


func _on_broken() -> void:
	_burst()


func _physics_process(delta: float) -> void:
	if _done:
		return
	var step := delta * TimeManager.arena_scale_for(self)
	var speed := lerpf(_numbers.ball_speed_from, _numbers.ball_speed_to, growth())
	var before := global_position
	_gone += speed * step
	global_position += _way * speed * step
	radius = lerpf(_radius_from, _radius_to, growth())
	_ball.rotate(_way.cross(Vector3.DOWN).normalized(), speed * step / radius)
	_place_ball()
	_trail_left -= step
	if _trail_left <= 0.0:
		_trail_left = TRAIL_GAP
		Fx.cloud(get_parent(), global_position + Vector3.UP * 0.15, radius * 0.5, 4, radius * 0.7, SNOW)
	for foe in BattleSide.foes(get_tree(), for_ally):
		var away := foe.global_position - global_position
		away.y = 0.0
		if away.length() <= radius + 0.35 and _strike(foe):
			_burst()
			return
	if _gone >= _numbers.ball_reach or _meets_wall(before):
		_burst()


func _place_ball() -> void:
	_ball.scale = Vector3.ONE * radius
	_ball.position.y = radius * 0.95


## False when the foe slipped it: it rolls on.
func _strike(foe: Node3D) -> bool:
	if foe.has_method(&"has_iframe") and foe.has_iframe():
		return false
	var amount := roundi(_damage * lerpf(_numbers.ball_damage_from, _numbers.ball_damage_to, growth()))
	SkillEnemy.hurt_commander(foe, maxi(1, amount), _numbers.damage_type,
			_source if is_instance_valid(_source) else null, _numbers.ball_knockback, _way)
	return true


func _meets_wall(before: Vector3) -> bool:
	var up := Vector3.UP * maxf(0.8, radius)
	var ray := PhysicsRayQueryParameters3D.create(before + up, global_position + _way * radius * 0.6 + up, WALLS)
	for foe in BattleSide.foes(get_tree(), for_ally):
		if foe is CollisionObject3D:
			ray.exclude = ray.exclude + [(foe as CollisionObject3D).get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _burst() -> void:
	_done = true
	var at := global_position + Vector3.UP * radius
	Fx.shards(get_parent(), at, roundi(8.0 + 10.0 * radius), radius * 2.4, 0.3 * radius + 0.15, 0.6)
	Fx.cloud(get_parent(), at, radius * 1.2, 18, radius * 1.3, SNOW)
	Fx.ring(get_parent(), global_position, radius * 2.0, SNOW, 0.35)
	EventBus.sfx_requested.emit(&"ward_break", global_position, -1)
	queue_free()
