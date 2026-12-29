extends Node3D
## A crack of fire run out along the floor: the front of it hits hard, then it burns where it is and
## costs whoever stands on it, and in time closes.

const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const HALF := 0.85
## Seconds for the crack to run its length, and then how long it burns.
const RUN := 0.45
const BURNS := 4.5
const TICK := 0.5
const STEP := 0.85
const FRONT_MULT := 1.4
const BURN_MULT := 0.35

var _thrower: Node
var _damage := 0
var _type: Enums.DamageType = Enums.DamageType.PHYSICAL
var _points: PackedVector3Array = []
var _pieces: Array[Node3D] = []
var _flames: Array[ShaderMaterial] = []
var _opened := 0
var _age := 0.0
var _tick := 0.0
var _wall_blow := 0
## Metres to each side it hurts, and seconds it burns.
var _half := HALF
var _burns := BURNS
## Shared by the branches of one crack, so ground where two meet hurts once: struck, and the frame of the
## last burn.
var _kin := {"struck": false, "burned": -1}


## wall_blow hurts the fortress once if the crack reaches it.
static func open(holder: Node, from: Vector3, way: Vector3, length: float, thrower: Enemy, wall_blow: int,
		half := HALF, burns := BURNS) -> Node3D:
	var crack: Node3D = new()
	crack._half = half
	crack._burns = burns
	crack._thrower = thrower
	crack._damage = thrower.hit_damage()
	crack._type = thrower.data.damage_type
	crack._wall_blow = wall_blow
	var side := way.cross(Vector3.UP).normalized()
	var count := int(ceilf(length / STEP))
	for i in count + 1:
		var jitter := 0.0 if i == 0 else randf_range(0.14, 0.34) * (1.0 if i % 2 == 0 else -1.0)
		crack._points.append(from + way * minf(i * STEP, length) + side * jitter)
	holder.add_child(crack)
	return crack


func _ready() -> void:
	var lips := StandardMaterial3D.new()
	lips.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lips.albedo_color = Color(0.09, 0.025, 0.02)
	lips.cull_mode = BaseMaterial3D.CULL_DISABLED
	var melt := lips.duplicate() as StandardMaterial3D
	melt.albedo_color = Color(1.0, 0.5, 0.06)
	var heart := lips.duplicate() as StandardMaterial3D
	heart.albedo_color = Color(1.0, 0.9, 0.45)
	for i in _points.size() - 1:
		var piece := Node3D.new()
		add_child(piece)
		var a := _points[i]
		var b := _points[i + 1]
		var narrow := 1.0 - 0.6 * float(i) / float(_points.size())
		# A wide crack is drawn wide, with a sheet of fire along each side as well as the middle.
		var wide := _half / HALF
		for layer: Array in [[lips, 0.62, 0.05], [melt, 0.34, 0.07], [heart, 0.13, 0.09]]:
			Fx.Cave._mesh(piece, _strip(a, b, layer[1] * narrow * wide, layer[2]), layer[0])
		var flame := ShaderMaterial.new()
		flame.shader = Fx.FLAMES
		flame.set_shader_parameter(&"tongues", 4.0)
		flame.set_shader_parameter(&"fade", 1.0)
		var sheet := QuadMesh.new()
		sheet.size = Vector2(a.distance_to(b) * 1.25, 1.0 * narrow + 0.2)
		var across := (b - a).cross(Vector3.UP).normalized() * _half * 0.6
		for lane: float in ([-1.0, 0.0, 1.0] if wide > 1.5 else [0.0]):
			var fire := Fx.Cave._mesh(piece, sheet, flame)
			fire.global_position = (a + b) * 0.5 + across * lane + Vector3.UP * sheet.size.y * 0.5
			fire.rotation.y = atan2(-(b.z - a.z), b.x - a.x)
		_flames.append(flame)
		piece.visible = false
		_pieces.append(piece)


## A flat jagged strip from a to b, height above the floor.
func _strip(a: Vector3, b: Vector3, half: float, height: float) -> ArrayMesh:
	var side := (b - a).cross(Vector3.UP).normalized() * half
	var lift := Vector3.UP * height
	var over := (b - a).normalized() * half * 0.6
	var corners := [a - over + lift, a.lerp(b, 0.5) + side * 1.5 + lift, b + over + lift, a.lerp(b, 0.5) - side * 0.8 + lift]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in [0, 1, 2, 0, 2, 3]:
		tool.add_vertex(corners[index])
	return tool.commit()


func _physics_process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	var reached := mini(_pieces.size(), int(_age / RUN * _pieces.size()) + 1)
	while _opened < reached:
		_open_piece(_opened)
		_opened += 1
	_tick -= delta
	if _age > RUN and _tick <= 0.0:
		_tick = TICK
		if _kin.burned != Engine.get_physics_frames() and _hurt(0, _opened, BURN_MULT, 0.0):
			_kin.burned = Engine.get_physics_frames()
	var left := RUN + _burns - _age
	if left < 0.8:
		for flame in _flames:
			flame.set_shader_parameter(&"fade", clampf(left / 0.8, 0.0, 1.0))
	if left <= 0.0:
		queue_free()


func _open_piece(i: int) -> void:
	_pieces[i].visible = true
	var at := (_points[i] + _points[i + 1]) * 0.5
	Fx.embers(get_parent(), at + Vector3.UP * 0.2, 7, 4.5)
	if i % 2 == 0:
		Fx.rocks(get_parent(), at + Vector3.UP * 0.15, 3, 1.1, 0.2, at.y)
		EventBus.sfx_requested.emit(&"inf_fissure_step", at, -1)
	if not _kin.struck and _hurt(i, i + 1, FRONT_MULT, 1.5):
		_kin.struck = true
	if _wall_blow > 0 and i == _pieces.size() - 1:
		var keep := get_tree().get_first_node_in_group(&"fortress")
		if keep != null and keep.has_method(&"take_damage"):
			var source: Node = _thrower if is_instance_valid(_thrower) else null
			keep.take_damage(DamageInfo.new(_wall_blow, _type, source))
			Fx.blast(get_parent(), _points[_points.size() - 1], 1.4)
			_wall_blow = 0


## True when prey stands on one of the pieces from first up to before last.
func _on_it(prey: Node3D, first: int, last: int) -> bool:
	var at := Vector2(prey.global_position.x, prey.global_position.z)
	for i in range(first, last):
		var a := Vector2(_points[i].x, _points[i].z)
		var b := Vector2(_points[i + 1].x, _points[i + 1].z)
		if Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) <= _half:
			return true
	return false


## Hurts every commander on those pieces. True when there was one.
func _hurt(first: int, last: int, mult: float, knockback: float) -> bool:
	var source: Node = _thrower if is_instance_valid(_thrower) else null
	var struck := false
	for prey: Node3D in Heroes.all(get_tree()):
		if not prey.has_method(&"take_damage") or not _on_it(prey, first, last):
			continue
		struck = true
		var side := (_points[_points.size() - 1] - _points[0]).cross(Vector3.UP).normalized()
		if (prey.global_position - _points[0]).dot(side) < 0.0:
			side = -side
		prey.take_damage(DamageInfo.new(roundi(_damage * mult), _type, source, knockback, side))
	return struck
