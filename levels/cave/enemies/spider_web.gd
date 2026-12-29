extends Node3D
## The web an elite ice spider spits. It flies to its mark as a ball of thread, opens flat on the ground and
## lies there: the commander that walks into it is held where it stands until its sword has swung at the web
## web_cuts times. A swing at it from outside tears it as well. Units are only slowed.

const CaveEnemy := preload("res://levels/cave/enemies/cave_enemy.gd")
const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const GROUP := &"spider_web"
const THREAD := Color(0.9, 0.97, 1.0, 0.9)
const ARC_HEIGHT := 1.6
const SPOKES := 12
const RINGS := 5
## Width of a thread, and how high the web hangs over the floor.
const THREAD_WIDTH := 0.05
const LIFT := 0.07
const OPEN_SECONDS := 0.18
const MELT_SECONDS := 0.8
## Metres outside its rim from which a swing towards it still tears it.
const SWING_REACH := 1.4
## Past the rim by this much the commander has been carried off, and the web lets go.
const SLACK := 0.8
## Width of the gap a cut leaves, how far off the middle it runs, and how much the lines of two cuts differ.
const CUT_GAP := 0.24
const CUT_OFF_MIDDLE := 0.2
const CUT_TURN := 0.6
const SLASH := Color(1.0, 1.0, 1.0)

var numbers: IceSpiderData
var for_ally := false
var radius := 0.0

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _age := 0.0
var _laid := false
var _done := false
var _cuts_left := 0
## Each cut so far: the line it ran along, as (normal x, normal z, how far off the middle).
var _cuts: Array[Vector3] = []
var _held: Node3D
var _held_for := 0.0
var _ball: MeshInstance3D
var _sheet: MeshInstance3D
var _wrap: MeshInstance3D
var _material: StandardMaterial3D


## Call before it is added to the tree.
func setup(from: Vector3, to: Vector3, p_numbers: IceSpiderData, p_for_ally: bool, size := 1.0) -> void:
	_from = from
	_to = to
	numbers = p_numbers
	for_ally = p_for_ally
	_cuts_left = maxi(1, p_numbers.web_cuts)
	radius = p_numbers.web_radius * size


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(&"enemy_skill_object")
	_material = Fx.glow_material(THREAD, false)
	var ball := SphereMesh.new()
	ball.radius = 0.28
	ball.height = 0.56
	ball.radial_segments = 8
	ball.rings = 4
	_ball = _add_mesh(ball)
	global_position = _from
	EventBus.commander_swing_struck.connect(_on_swing)


func _add_mesh(mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func is_laid() -> bool:
	return _laid and not _done


func holds(who: Node3D) -> bool:
	return who != null and _held == who


func _physics_process(delta: float) -> void:
	if _done:
		return
	var step := delta * TimeManager.arena_scale_for(self)
	_age += step
	if not _laid:
		var way := clampf(_age / maxf(numbers.web_flight, 0.05), 0.0, 1.0)
		global_position = _from.lerp(_to, way) + Vector3.UP * ARC_HEIGHT * 4.0 * way * (1.0 - way)
		if way >= 1.0:
			_open()
		return
	if _held != null:
		_hold(step)
		return
	if _age >= numbers.web_seconds:
		_melt()
		return
	_material.albedo_color.a = THREAD.a * clampf((numbers.web_seconds - _age) / MELT_SECONDS, 0.0, 1.0)
	_catch()


func _open() -> void:
	_laid = true
	_age = 0.0
	global_position = _to
	_ball.queue_free()
	_sheet = _add_mesh(_web_mesh())
	_sheet.position.y = LIFT
	_sheet.scale = Vector3(0.15, 1.0, 0.15)
	_sheet.create_tween().tween_property(_sheet, "scale", Vector3.ONE, OPEN_SECONDS) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Fx.ring(get_parent(), global_position, radius * 1.1, Fx.PALE, 0.3)


func _catch() -> void:
	for foe in BattleSide.foes(get_tree(), for_ally):
		var away := foe.global_position - global_position
		if absf(away.y) > 1.0 or Vector2(away.x, away.z).length() > radius:
			continue
		if not foe.has_method(&"snare"):
			CaveEnemy.slow_commander(foe, numbers.web_unit_slow, 0.3)
			continue
		# A dash goes over it; it catches where the dash ends.
		if foe.is_untouchable() or foe.has_iframe() or foe.is_snared() or foe.is_dead:
			continue
		if not foe.snare(self):
			# A card or a shield threw it off.
			_tear()
			return
		_held = foe
		_held_for = 0.0
		_material.albedo_color.a = THREAD.a
		_wrap = _add_mesh(_wrap_mesh(foe.global_position - global_position))
		Fx.flash(get_parent(), foe.global_position + Vector3.UP * 0.8, Fx.PALE, 2.4)
		return


func _hold(step: float) -> void:
	_held_for += step
	if not is_instance_valid(_held) or _held.is_dead or not _held.is_snared():
		_tear()
		return
	var away := _held.global_position - global_position
	if Vector2(away.x, away.z).length() > radius + SLACK or _held_for >= numbers.web_hold_max:
		_tear()


func _on_swing(_combo_step: int, direction: Vector3) -> void:
	# The copy on a player's machine is cut when the server says so.
	if not CoopMode.is_client():
		take_swing(get_tree().get_first_node_in_group(&"commander") as Node3D, direction)


## The sword of hero went that way. Returns whether it was a cut.
func take_swing(hero: Node3D, direction: Vector3) -> bool:
	if not is_laid() or for_ally or not _is_swung_at(hero, direction):
		return false
	cut(hero, direction)
	return true


func cut(_hero: Node3D, direction: Vector3) -> void:
	if not is_laid():
		return
	_cuts_left -= 1
	if _cuts_left <= 0:
		_tear()
		return
	_slash(direction)
	if _wrap != null:
		_wrap.scale = Vector3(1.0, 0.65, 1.0)
	EventBus.sfx_requested.emit(&"guard_break", global_position, -1)
	Fx.shards(get_parent(), global_position + Vector3.UP * 0.4, 6, 1.2, 0.18, 0.4)


## The blade leaves a gap across the web: the threads it crossed part, the rest still hangs together.
func _slash(direction: Vector3) -> void:
	var way := Vector3(direction.x, 0.0, direction.z)
	way = way.normalized() if way.length_squared() > 0.001 else Vector3.FORWARD
	# Across the swing, a little turned and off the middle, to the other side each time.
	var side := 1.0 if _cuts.size() % 2 == 0 else -1.0
	var normal := way.rotated(Vector3.UP, CUT_TURN * side)
	var off := radius * CUT_OFF_MIDDLE * side
	_cuts.append(Vector3(normal.x, normal.z, off))
	_sheet.mesh = _web_mesh()
	_sheet.scale = Vector3(1.12, 1.0, 1.12)
	_sheet.create_tween().tween_property(_sheet, "scale", Vector3.ONE, OPEN_SECONDS) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var along := normal.cross(Vector3.UP)
	var middle := global_position + normal * off + Vector3.UP * (LIFT + 0.25)
	var half := sqrt(radius * radius - off * off)
	Fx.link(get_parent(), middle - along * half, middle + along * half, SLASH, 0.22)


## Whichever way the held commander swings it cuts the threads on it; from outside it has to face the web.
func _is_swung_at(hero: Node3D, direction: Vector3) -> bool:
	if _held != null:
		return true
	if hero == null:
		return false
	var to := global_position - hero.global_position
	to.y = 0.0
	if to.length() <= radius:
		return true
	return to.length() <= radius + SWING_REACH \
			and Vector3(direction.x, 0.0, direction.z).angle_to(to) <= PI * 0.4


func _tear() -> void:
	if _done:
		return
	EventBus.sfx_requested.emit(&"ward_break", global_position, -1)
	Fx.shards(get_parent(), global_position + Vector3.UP * 0.5, 14, radius * 1.2, 0.2, 0.5)
	Fx.ring(get_parent(), global_position, radius * 1.2, Fx.PALE, 0.3)
	_melt()


func _melt() -> void:
	_done = true
	_let_go()
	queue_free()


func _let_go() -> void:
	if is_instance_valid(_held) and _held.has_method(&"free_from_snare"):
		_held.free_from_snare(self)
	_held = null


func _exit_tree() -> void:
	_let_go()


## The flat web: spokes from the middle to the rim, and rings that sag between them, less what the cuts took.
func _web_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SPOKES:
		var a := _spoke(i)
		var b := _spoke(i + 1)
		_lay_thread(tool, Vector3.ZERO, a * radius * (1.06 if i % 2 == 0 else 0.94))
		for ring in range(1, RINGS + 1):
			var out := radius * 0.92 * ring / RINGS
			var sag := (a + b).normalized() * out * 0.86
			_lay_thread(tool, a * out, sag)
			_lay_thread(tool, sag, b * out)
	return tool.commit()


## A thread of the flat web, parted where a cut crosses it.
func _lay_thread(tool: SurfaceTool, from: Vector3, to: Vector3, cut := 0) -> void:
	if cut >= _cuts.size():
		_thread(tool, from, to, Vector3.UP)
		return
	var normal := Vector3(_cuts[cut].x, 0.0, _cuts[cut].y)
	# What is left of it on either side of the gap.
	for side: float in [1.0, -1.0]:
		var least := _cuts[cut].z * side + CUT_GAP * 0.5
		var a := from.dot(normal) * side - least
		var b := to.dot(normal) * side - least
		if a < 0.0 and b < 0.0:
			continue
		var start := from if a >= 0.0 else from.lerp(to, a / (a - b))
		var end := to if b >= 0.0 else from.lerp(to, a / (a - b))
		if start.distance_squared_to(end) > 0.0001:
			_lay_thread(tool, start, end, cut + 1)


## Threads from the rim up round the caught body, which stands at middle.
func _wrap_mesh(middle: Vector3) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	middle.y = 0.0
	for i in SPOKES:
		var way := _spoke(i)
		var top := middle + way * 0.38 + Vector3.UP * (1.25 if i % 2 == 0 else 0.75)
		_thread(tool, way * radius * 0.8, top, way.cross(Vector3.UP).cross(top - way).normalized())
		var next := _spoke(i + 1)
		for height: float in [0.35, 0.7, 1.05]:
			_thread(tool, middle + way * 0.42 + Vector3.UP * height,
					middle + next * 0.42 + Vector3.UP * (height + 0.08), way)
	return tool.commit()


static func _spoke(i: int) -> Vector3:
	var turn := TAU * i / SPOKES
	return Vector3(cos(turn), 0.0, sin(turn))


static func _thread(tool: SurfaceTool, from: Vector3, to: Vector3, up: Vector3) -> void:
	var side := (to - from).cross(up).normalized() * THREAD_WIDTH * 0.5
	for point: Vector3 in [from - side, from + side, to + side, from - side, to + side, to - side]:
		tool.set_color(Color.WHITE)
		tool.add_vertex(point)
