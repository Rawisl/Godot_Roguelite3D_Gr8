extends Node3D
## The Undead's thrown scythe: it flies flat and spinning round a circle that starts at its thrower
## and reaches past where the commander stood. It cuts the commander once on the way out and once on
## the way back, outlives its thrower and frees itself at the end of the circle.

const PATH_MATERIAL := preload("res://art/materials/enemy_scythe_path.tres")
const TRAIL_MATERIAL := preload("res://art/materials/enemy_scythe_trail.tres")

## Height the blade flies at.
@export var flight_height := 1.0
## Turns a second of the flying scythe.
@export var spin_rate := 3.0
@export var path_width := 0.08

var damage := 0
var damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL
var speed := 9.0
var hit_radius := 0.8
var catch_blend := 0.25
## The line on the ground showing the flight; goes when the blade does.
var path_node: Node3D
var done := false

var _source: WeakRef
var _centre := Vector3.ZERO
var _radius := 1.0
var _start_dir := Vector3.FORWARD
var _side := Vector3.RIGHT
var _angle := 0.0
## How far the thrower has moved since the throw, as last seen standing.
var _drift := Vector3.ZERO
var _cut_out := false
var _cut_back := false
## The blade is still in the commander it has just cut: turning at the far end, it does not cut again.
var _in_hero := false
var _spinner: Node3D


## A thin red circle on the ground along the flight from from to to, added to holder.
static func make_path(holder: Node, from: Vector3, to: Vector3) -> Node3D:
	var radius := Vector2(to.x - from.x, to.z - from.z).length() * 0.5
	var line := MeshInstance3D.new()
	line.mesh = _band(radius, 0.08, TAU)
	line.material_override = PATH_MATERIAL
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(line)
	line.global_position = (from + to) * 0.5 + Vector3.UP * 0.06
	line.add_to_group(&"enemy_skill_object")
	return line


func _ready() -> void:
	add_to_group(&"enemy_skill_object")


func launch(source: Node3D, from: Vector3, to: Vector3, scythe: Node3D) -> void:
	_source = weakref(source)
	_centre = (from + to) * 0.5
	var half := from - _centre
	half.y = 0.0
	_radius = maxf(half.length(), 0.1)
	_start_dir = half / _radius
	_side = _start_dir.cross(Vector3.UP)
	_spinner = Node3D.new()
	add_child(_spinner)
	if scythe != null:
		_add_scythe_copy(scythe)
	var trail := MeshInstance3D.new()
	trail.mesh = _band(hit_radius, hit_radius * 0.45, PI * 1.3)
	trail.material_override = TRAIL_MATERIAL
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spinner.add_child(trail)
	global_position = from + Vector3.UP * flight_height


## The scythe off the model, laid flat with its middle on the spin axis.
func _add_scythe_copy(scythe: Node3D) -> void:
	var copy := scythe.duplicate() as Node3D
	copy.visible = true
	var lay := Basis(Vector3.RIGHT, PI * 0.5).scaled(scythe.global_basis.get_scale())
	copy.transform = Transform3D(lay, Vector3.ZERO)
	_spinner.add_child(copy)
	for node in copy.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		mesh.material_overlay = null
	var meshes := copy.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		return
	var blade := meshes[0] as MeshInstance3D
	var middle := _spinner.global_transform.affine_inverse() * (blade.global_transform * blade.get_aabb().get_center())
	copy.position -= middle


## Where the blade is after turning angle radians round the circle: 0 at the thrower, PI at the far end.
func point_at(angle: float) -> Vector3:
	return _centre + (_start_dir * cos(angle) + _side * sin(angle)) * _radius


func _physics_process(delta: float) -> void:
	tick(delta * TimeManager.arena_scale_for(self))


func tick(delta: float) -> void:
	if done or delta <= 0.0:
		return
	_follow_thrower()
	var turn := speed * delta / _radius
	# Short steps, so a long frame cannot carry the blade past the commander.
	var steps := maxi(1, ceili(turn * _radius / maxf(hit_radius * 0.5, 0.1)))
	for i in steps:
		_angle = minf(_angle + turn / steps, TAU)
		var at := point_at(_angle)
		var blend := clampf((_angle / TAU - (1.0 - catch_blend)) / maxf(catch_blend, 0.01), 0.0, 1.0)
		at += _drift * smoothstep(0.0, 1.0, blend)
		global_position = at + Vector3.UP * flight_height
		_cut(at)
		if _angle >= TAU:
			_finish()
			return
	_spinner.rotate_y(TAU * spin_rate * delta)


func _follow_thrower() -> void:
	var source := _source.get_ref() as Node3D if _source != null else null
	if source == null or not source.is_inside_tree() or source.get(&"is_dead") == true \
			or source.get(&"is_reviving") == true:
		return
	_drift = source.global_position - point_at(0.0)
	_drift.y = 0.0


func _cut(at: Vector3) -> void:
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	if hero == null:
		return
	var away := hero.global_position - at
	away.y = 0.0
	if away.length() > hit_radius:
		_in_hero = false
		return
	var back := _angle > PI
	if _in_hero or (_cut_back if back else _cut_out):
		return
	_in_hero = true
	# A dodge through the blade spends this half's cut too.
	if back:
		_cut_back = true
	else:
		_cut_out = true
	var source := _source.get_ref() as Node if _source != null else null
	SkillEnemy.hurt_commander(hero, damage, damage_type, source, 0.0, away)


func _finish() -> void:
	done = true
	queue_free()


func _exit_tree() -> void:
	done = true
	if is_instance_valid(path_node):
		path_node.queue_free()


## A flat arc of the given outer radius and width, sweep radians long.
static func _band(radius: float, width: float, sweep: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var steps := 48
	for i in steps + 1:
		var angle := sweep * i / steps
		var out := Vector3(cos(angle), 0.0, sin(angle))
		tool.add_vertex(out * radius)
		tool.add_vertex(out * maxf(radius - width, 0.0))
	return tool.commit()
