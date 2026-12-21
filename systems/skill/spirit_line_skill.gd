class_name SpiritLineSkill
extends TimedSkill
## Spirit Line: two posts go up, one at the caster's feet and one where the cursor points (at least MIN_SPAN and
## at most range metres from the caster, along the way to the cursor), and a taut line of light joins them for
## duration seconds, width metres wide. The line is left on the field: it plays on when the commander dies or
## enters Commander mode and never reads the commander's place after the cast. It is looked at in steps of
## SCAN_STEP game seconds, and every enemy whose hurt box touches it is hit at once on its first touch and then
## once every TICK_GAP seconds while it still touches, at most MAX_TICKS times for the whole cast. The first
## touch also stuns the enemy for stun seconds (a knockback-immune knight too; a boss is never stunned), the
## later ticks do not. An enemy that
## leaves and comes back does not get a tick earlier than TICK_GAP after its last one. The line never blocks,
## slows or moves anyone. The cooldown counts from the cast. Its moments for the sound are "connect" (the posts
## join), "tick" (a step in which something was hit) and "end". A single tier skill.

## Shortest distance between the two posts, when the cursor is closer than this to the caster.
const MIN_SPAN := 3.0
## Game seconds between two ticks on the same enemy.
const TICK_GAP := 0.5
## Most ticks one enemy takes from one cast; the meta level of the card stretches the time, never this.
const MAX_TICKS := 5
## Scan steps in one TICK_GAP: the line is looked at every TICK_GAP / SCAN_PER_TICK game seconds.
const SCAN_PER_TICK := 5
## Cursor distances below this from the caster count as "on the commander": the line goes the way the commander faces.
const ON_CASTER := 0.05

## The posts join: from is the caster's post, to the other one.
signal connected(from: Vector3, to: Vector3)
## An enemy took a tick; point is the spot on the line nearest to it.
signal ticked(point: Vector3)
## The time ran out (not sent when the skill is cut or the run ends).
signal ended

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _scan_box: BoxShape3D
var _scan_query: HitboxQuery
## Index of the next scan; scan i looks at game second i * scan_step().
var _next_scan := 0
## Per enemy instance id: {ticks, next (scan index from which it may take the next tick)}.
var _taken: Dictionary = {}
var _finished := false


## The far post for a caster at from whose cursor is at aim_point (INF when it has none) and who faces facing:
## the way to the cursor, kept between MIN_SPAN and max_range metres from from, flat. When the cursor is on the
## caster the line follows facing. SkillAim uses this too, so the preview shows the real line.
static func far_post(from: Vector3, aim_point: Vector3, facing: Vector3, max_range: float) -> Vector3:
	var way := Vector3.ZERO
	if aim_point.is_finite():
		way = aim_point - from
		way.y = 0.0
	var dir := way
	if way.length() < ON_CASTER:
		dir = Vector3(facing.x, 0.0, facing.z)
	if dir.is_zero_approx():
		dir = Vector3.FORWARD
	var span := clampf(way.length(), minf(MIN_SPAN, max_range), max_range)
	return Vector3(from.x, from.y, from.z) + dir.normalized() * span


## Game seconds between two looks at the line.
static func scan_step() -> float:
	return TICK_GAP / float(SCAN_PER_TICK)


func effect_length() -> float:
	return 0.0


func _ready() -> void:
	super._ready()
	_from = caster.global_position
	var aim: Variant = caster.get(&"aim_point")
	var facing: Variant = caster.get(&"aim_dir")
	_to = far_post(_from, aim if aim is Vector3 else Vector3.INF, facing if facing is Vector3 else Vector3.FORWARD, value(&"range"))
	_scan_box = BoxShape3D.new()
	_scan_box.size = Vector3(value(&"width"), data.hit_height, _from.distance_to(_to))
	_scan_query = SkillGeometry.make_query(_scan_box, data.id)


## The post at the caster's feet, as it stood at the cast.
func post_from() -> Vector3:
	return _from


## The post at the cursor end.
func post_to() -> Vector3:
	return _to


## Game seconds the line stands.
func line_time() -> float:
	return value(&"duration")


## True once the time has run out.
func is_done() -> bool:
	return _finished


func _advance(from: float, to: float) -> bool:
	if crossed(from, to, 0.0):
		EventBus.skill_moment.emit(data.id, &"connect", _from)
		connected.emit(_from, _to)
	var ticked_now := false
	while float(_next_scan) * scan_step() <= to and float(_next_scan) * scan_step() < line_time():
		ticked_now = _scan(_next_scan) or ticked_now
		_next_scan += 1
	if ticked_now:
		EventBus.skill_moment.emit(data.id, &"tick", _from.lerp(_to, 0.5))
	if to < line_time():
		return true
	_finished = true
	EventBus.skill_moment.emit(data.id, &"end", _to)
	ended.emit()
	return false


## One look at the line at scan index index. True when an enemy took a tick.
func _scan(index: int) -> bool:
	var any := false
	for enemy in _enemies_on_line():
		if not is_instance_valid(enemy):
			continue
		var id := enemy.get_instance_id()
		var record: Dictionary = _taken.get(id, {"ticks": 0, "next": 0})
		if int(record.ticks) >= MAX_TICKS or index < int(record.next):
			continue
		var first := int(record.ticks) == 0
		record.ticks = int(record.ticks) + 1
		record.next = index + SCAN_PER_TICK
		_taken[id] = record
		var point := nearest_on_line(enemy.global_position)
		hit(enemy, value(&"damage"), _side_of(enemy.global_position, point))
		if first and is_instance_valid(enemy) and enemy.has_method(&"apply_stun"):
			enemy.call(&"apply_stun", value(&"stun"))
		any = true
		ticked.emit(point)
	return any


## Live, damageable enemies whose hurt box touches the line.
func _enemies_on_line() -> Array[Node3D]:
	var world := get_world_3d()
	if world == null:
		return []
	var dir := _to - _from
	dir.y = 0.0
	var xform := SkillGeometry.standing_transform((_from + _to) * 0.5, data.hit_height, Basis.looking_at(dir.normalized(), Vector3.UP))
	return SkillGeometry.damageable(_scan_query.hit(world.direct_space_state, xform))


## The spot of the line (the segment between the posts, flat) nearest to point.
func nearest_on_line(point: Vector3) -> Vector3:
	var along := Vector2(_to.x - _from.x, _to.z - _from.z)
	var share := 0.0
	if along.length_squared() > 0.0001:
		share = clampf(Vector2(point.x - _from.x, point.z - _from.z).dot(along) / along.length_squared(), 0.0, 1.0)
	return _from.lerp(_to, share)


## The way from the line to an enemy, for the hit reaction: sideways, never along the line.
func _side_of(enemy_at: Vector3, on_line: Vector3) -> Vector3:
	var off := enemy_at - on_line
	off.y = 0.0
	return off.normalized() if not off.is_zero_approx() else (_to - _from).cross(Vector3.UP).normalized()
