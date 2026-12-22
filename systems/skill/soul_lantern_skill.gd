class_name SoulLanternSkill
extends TimedSkill
## Soul Lantern: a paper lantern floats beside the caster for duration seconds with soul_start souls in it
## (1, 2 and 4 by level). Every enemy that dies within range metres of the caster at that moment gives it one
## more soul, whoever killed it, up to SOUL_CAP; the soul flies from where the enemy fell into the lantern. A
## death that was no kill (a cull, a self-destruct) or that happened on the other side of the Hazard Trial
## gives nothing. Each soul is a flame that fights on its own: when it has rested REST_TIME seconds and an
## enemy stands within radius metres of the caster, it flies at the enemy through it and on, hitting every
## enemy within hit_radius of it once on the way. At the end of that line it bounces: it flies the same way at the
## nearest enemy within bounce_range that it has not hit on this attack, up to bounces times, then flies back to
## the lantern and rests again. It is never used up. When
## the time is up the lantern and its souls go. The cooldown is duration plus the tier's own. The skill is
## carried on the commander: it goes when the commander dies or enters Commander mode. It never moves or
## holds an enemy. Its moments for the sound are "soul" and "hit". A single tier skill.

const SOUL_CAP := 8
## Game seconds a soul rests after an attack before it goes again.
const REST_TIME := 1.0
const DASH_SPEED := 16.0
const ARRIVE_SPEED := 12.0
const RETURN_SPEED := 12.0
## Metres a soul flies on past the enemy it went for.
const OVERSHOOT := 1.5
## The lantern: metres to the right of the model and above the feet; the souls circle it at ORBIT_RADIUS metres,
## ORBIT_SPEED radians a second.
const LANTERN_SIDE := 0.6
const LANTERN_HEIGHT := 1.55
const ORBIT_RADIUS := 0.45
const ORBIT_SPEED := 2.4
## Height of the chest a soul aims at.
const AIM_HEIGHT := 0.9
## Seconds between the attacks of two souls that start together.
const START_STAGGER := 0.2

const ARRIVING := 0
const RESTING := 1
const DASHING := 2
const RETURNING := 3

## An enemy died in range and became a soul: its number (0 to SOUL_CAP - 1) and where it fell. The first
## souls, those the lantern starts with, are not announced.
signal soul_gathered(index: int, point: Vector3)
## A soul touched an enemy at point.
signal soul_hit(point: Vector3)

## One entry per soul: {state, pos, dir, rest, goal, travelled, length, hits, bounces (left on this attack)}.
var _souls: Array[Dictionary] = []
var _orbit := 0.0


func effect_length() -> float:
	return value(&"duration")


func ends_with_commander() -> bool:
	return true


func _ready() -> void:
	super._ready()
	EventBus.enemy_died.connect(_on_enemy_died)
	var start := mini(int(value(&"soul_start")), SOUL_CAP)
	for i in start:
		_add_soul(lantern_spot(), RESTING, float(i) * START_STAGGER)


## Where the lantern floats: to the right of the way the model faces, at shoulder height.
func lantern_spot() -> Vector3:
	var side := model_facing().cross(Vector3.UP).normalized()
	return caster.global_position + side * LANTERN_SIDE + Vector3.UP * LANTERN_HEIGHT


## Souls the lantern holds.
func soul_count() -> int:
	return _souls.size()


## Game seconds left of the lantern.
func time_left() -> float:
	return maxf(effect_length() - elapsed, 0.0)


## The souls: {pos, state, dir, rest}. The effect draws them from this.
func soul_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for soul in _souls:
		out.append({"pos": soul.pos, "state": soul.state, "dir": soul.dir, "rest": soul.rest})
	return out


func _add_soul(from: Vector3, state: int, rest: float) -> void:
	_souls.append({"state": state, "pos": from, "dir": Vector3.FORWARD, "rest": rest, "goal": Vector3.ZERO,
			"travelled": 0.0, "length": 0.0, "hits": {}, "bounces": 0})


func _on_enemy_died(_enemy_type: StringName, _wave_label: int, _gold: int, _xp: float, _mithril: int, world_pos: Vector3,
		killer_source: StringName, _hit_by_commander: bool, in_hazard: bool) -> void:
	if elapsed >= effect_length() or _souls.size() >= SOUL_CAP or is_queued_for_deletion():
		return
	if killer_source == &"OTHER":
		return
	if in_hazard != _caster_in_hazard():
		return
	if _flat_distance(caster.global_position, world_pos) > value(&"range"):
		return
	_add_soul(world_pos + Vector3.UP * AIM_HEIGHT, ARRIVING, REST_TIME)
	EventBus.skill_moment.emit(data.id, &"soul", world_pos)
	soul_gathered.emit(_souls.size() - 1, world_pos)


func _advance(from: float, to: float) -> bool:
	global_position = caster.global_position
	var delta := maxf(to - from, 0.0)
	_orbit += ORBIT_SPEED * delta
	for index in _souls.size():
		_step(_souls[index], index, delta)
	return to < effect_length()


func _step(soul: Dictionary, index: int, delta: float) -> void:
	match int(soul.state):
		ARRIVING:
			_fly_to_lantern(soul, ARRIVE_SPEED, delta, index)
		RESTING:
			soul.pos = _orbit_spot(index)
			soul.rest = float(soul.rest) - delta
			if float(soul.rest) <= 0.0:
				_try_attack(soul)
		DASHING:
			_dash(soul, delta)
		RETURNING:
			soul.rest = float(soul.rest) - delta
			_fly_to_lantern(soul, RETURN_SPEED, delta, index)


## Where soul index circles the lantern.
func _orbit_spot(index: int) -> Vector3:
	var angle := _orbit + TAU * float(index) / float(maxi(_souls.size(), 1))
	return lantern_spot() + Vector3(cos(angle), 0.0, sin(angle)) * ORBIT_RADIUS


## Flies the soul toward its place by the lantern; it rests there once it arrives.
func _fly_to_lantern(soul: Dictionary, speed: float, delta: float, index: int) -> void:
	var goal := _orbit_spot(index)
	var offset := goal - (soul.pos as Vector3)
	var step := speed * delta
	if offset.length() <= step:
		soul.pos = goal
		soul.state = RESTING
		return
	soul.pos = (soul.pos as Vector3) + offset.normalized() * step


## Sends the soul at an enemy within radius of the caster, the one the fewest other souls are going for.
func _try_attack(soul: Dictionary) -> void:
	var enemy := _pick_enemy(soul)
	if enemy == null:
		soul.rest = 0.0
		return
	var aim := enemy.global_position + Vector3.UP * AIM_HEIGHT - (soul.pos as Vector3)
	if aim.is_zero_approx():
		return
	soul.hits = {}
	soul.bounces = int(value(&"bounces"))
	_dash_at(soul, aim)


## Starts a dash along aim (from the soul to an enemy's chest) that goes OVERSHOOT on past it.
func _dash_at(soul: Dictionary, aim: Vector3) -> void:
	var distance := aim.length()
	soul.state = DASHING
	soul.dir = aim / distance
	soul.length = distance + OVERSHOOT
	soul.travelled = 0.0


func _pick_enemy(soul: Dictionary) -> Node3D:
	var best: Node3D = null
	var best_distance := 0.0
	var best_busy := false
	for enemy in targets_in_circle(caster.global_position, value(&"radius")):
		var distance := (enemy.global_position - (soul.pos as Vector3)).length()
		var busy := _is_gone_for(enemy, soul)
		if best == null or (best_busy and not busy) or (busy == best_busy and distance < best_distance):
			best = enemy
			best_distance = distance
			best_busy = busy
	return best


## True when another soul in a dash is already flying at the enemy.
func _is_gone_for(enemy: Node3D, soul: Dictionary) -> bool:
	for other in _souls:
		if other == soul or other.state != DASHING:
			continue
		var offset := enemy.global_position + Vector3.UP * AIM_HEIGHT - (other.pos as Vector3)
		if not offset.is_zero_approx() and (other.dir as Vector3).dot(offset.normalized()) > 0.97:
			return true
	return false


## Flies the soul on along its line, hitting each enemy it touches once; at the end of the line it turns back.
func _dash(soul: Dictionary, delta: float) -> void:
	var step := minf(DASH_SPEED * delta, float(soul.length) - float(soul.travelled))
	soul.pos = (soul.pos as Vector3) + (soul.dir as Vector3) * step
	soul.travelled = float(soul.travelled) + step
	for enemy in targets_in_circle(soul.pos, value(&"hit_radius")):
		var id := enemy.get_instance_id()
		if (soul.hits as Dictionary).has(id) or not is_instance_valid(enemy):
			continue
		soul.hits[id] = true
		EventBus.skill_moment.emit(data.id, &"hit", soul.pos)
		soul_hit.emit(soul.pos)
		hit(enemy, value(&"soul_damage"), soul.dir)
	if float(soul.travelled) < float(soul.length) - 0.001:
		return
	var next: Node3D = _bounce_target(soul) if int(soul.bounces) > 0 else null
	if next != null:
		soul.bounces = int(soul.bounces) - 1
		_dash_at(soul, next.global_position + Vector3.UP * AIM_HEIGHT - (soul.pos as Vector3))
		return
	soul.state = RETURNING
	soul.rest = REST_TIME


## The nearest enemy within bounce_range of the soul that it has not hit on this attack, null when there is none.
func _bounce_target(soul: Dictionary) -> Node3D:
	var best: Node3D = null
	var best_distance := 0.0
	for enemy in targets_in_circle(soul.pos, value(&"bounce_range")):
		if (soul.hits as Dictionary).has(enemy.get_instance_id()):
			continue
		var aim := enemy.global_position + Vector3.UP * AIM_HEIGHT - (soul.pos as Vector3)
		if aim.is_zero_approx():
			continue
		var distance := aim.length()
		if best == null or distance < best_distance:
			best = enemy
			best_distance = distance
	return best


func _caster_in_hazard() -> bool:
	return caster.has_method(&"is_in_hazard_room") and caster.call(&"is_in_hazard_room") == true


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
