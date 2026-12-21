class_name EclipseSkill
extends TimedSkill
## Eclipse: a ring of light of radius round the caster closes on it over CLOSE_TIME seconds, slowly at first
## and then faster, holds shut for HOLD_TIME seconds and runs back out to radius over OPEN_TIME seconds. The
## ring is centred on the caster while it closes and holds; when it starts back out it stays where the caster
## stood at that moment.
## While it closes it draws every enemy within radius pull metres toward the caster (an elite less by
## elite_resist, a boss not at all); they keep their own steps. As it shuts, every enemy within radius of the
## caster is hit once for close_damage, up to centre_bonus more the nearer the caster it stands. Each one that
## is really hurt is marked and gives energy: 1, or 2 for an elite or a boss, up to charge_cap. With the ring
## shut the caster gets a ward of shield points that lasts shield_time seconds, past the end of the cast. The energy is fixed then:
## the opening pass hits an enemy once when the ring reaches it, up to radius, for burst_damage and up to
## charge_bonus more with a full charge. A marked enemy it hits is also pushed out push metres (elites less,
## bosses not) and slowed by slow for slow_time seconds; nothing is stunned. The cooldown counts from the end.
## The skill is carried on the commander: it goes when the commander dies or enters Commander mode, a cast cut
## short taking its ward with it, and the passes not yet made are lost. Its moments for the sound are "hold" and "burst". A single
## tier skill.

## Game seconds the ring takes to close, to stay shut and to open again.
const CLOSE_TIME := 1.0
const HOLD_TIME := 0.4
const OPEN_TIME := 0.35
## The closing ring covers 1 - progress to this power of its radius: above 1 it is slow at first and fast at the end.
const CLOSE_EASE := 2.0
## Game seconds between two tugs of the pull, and the metres from the caster it stops at.
const PULL_STEP := 0.2
const PULL_STOP := 1.0
## Game seconds the push out takes.
const PUSH_TIME := 0.25
## Energy an elite or a boss gives, against 1 for any other enemy.
const HEAVY_ENERGY := 2

## The ring is shut and holds at point.
signal hold(point: Vector3)
## The ring starts back out from point to radius metres.
signal burst(point: Vector3, radius: float)
## The ring crossed an enemy at point; opening is false for the closing pass and true for the opening one.
signal swept(point: Vector3, opening: bool)
## The ring shut: where the marked enemies stand and how full the charge is (0 to 1).
signal charged(marked_points: PackedVector3Array, share: float)

## Where the ring started back out; INF until then.
var _burst_centre := Vector3.INF
var _marked: Dictionary = {}
var _hit_opening: Dictionary = {}
## The enemies the opening pass may reach, taken once when it starts so it does not walk the whole group each frame.
var _open_pool: Array[Node3D] = []
var _charge := 0
var _pulls := 0


## The ring's radius at game second t of the cast, for a ring that starts at radius metres. The effect draws
## the ring from this too, so the picture and the hits cannot drift apart.
static func ring_radius_at(t: float, radius: float) -> float:
	if t <= 0.0:
		return radius
	if t < CLOSE_TIME:
		return radius * (1.0 - pow(t / CLOSE_TIME, CLOSE_EASE))
	if t <= CLOSE_TIME + HOLD_TIME:
		return 0.0
	var progress := (t - CLOSE_TIME - HOLD_TIME) / OPEN_TIME
	if progress >= 1.0:
		return radius
	return radius * (1.0 - (1.0 - progress) * (1.0 - progress))


## Game seconds from the press to the end of the opening pass.
static func total_time() -> float:
	return CLOSE_TIME + HOLD_TIME + OPEN_TIME


## Flat distance from centre to the nearest point of the enemy's hurt box.
static func flat_distance(centre: Vector3, enemy: Node3D) -> float:
	var point := enemy.global_position
	if enemy.has_method(&"get_flat_hit_point"):
		point = enemy.call(&"get_flat_hit_point", centre)
	return Vector2(point.x - centre.x, point.z - centre.z).length()


func ends_with_commander() -> bool:
	return true


func effect_length() -> float:
	return total_time()


func cooldown_from_end() -> bool:
	return true


func _exit_tree() -> void:
	# A cast that ran its course leaves the ward to run out by itself.
	if elapsed < total_time():
		_set_ward(0)


## The ring now: radius metres at the caster's feet.
func ring_radius() -> float:
	return ring_radius_at(elapsed, value(&"radius"))


## Energy gathered so far, and how full that is (0 to 1).
func charge() -> int:
	return _charge


func charge_share() -> float:
	return clampf(float(_charge) / maxf(value(&"charge_cap"), 1.0), 0.0, 1.0)


## True when the enemy was hurt by the closing hit of this cast.
func is_marked(enemy: Node3D) -> bool:
	return _marked.has(enemy.get_instance_id())


## Where the ring stays once it runs back out; INF while it still follows the caster.
func burst_centre() -> Vector3:
	return _burst_centre


## True once the opening pass is over.
func is_done() -> bool:
	return elapsed >= total_time()


func _advance(from: float, to: float) -> bool:
	global_position = caster.global_position
	# One tug each PULL_STEP while it closes.
	while _pulls * PULL_STEP < CLOSE_TIME and _pulls * PULL_STEP <= to:
		_pull()
		_pulls += 1
	if crossed(from, to, CLOSE_TIME):
		_shut()
	if crossed(from, to, CLOSE_TIME + HOLD_TIME):
		_burst_centre = caster.global_position
		_open_pool = _enemies()
		EventBus.skill_moment.emit(data.id, &"burst", caster.global_position)
		burst.emit(caster.global_position, value(&"radius"))
	if to > CLOSE_TIME + HOLD_TIME:
		_open_to(minf(to, total_time()))
	return to < total_time()


## Draws the enemies within radius a step toward the caster.
func _pull() -> void:
	var centre := caster.global_position
	var step := value(&"pull") * PULL_STEP / CLOSE_TIME
	for enemy in _enemies():
		if not enemy.has_method(&"apply_skill_slide") or flat_distance(centre, enemy) > value(&"radius"):
			continue
		var offset := centre - enemy.global_position
		offset.y = 0.0
		var room := offset.length() - PULL_STOP
		if room <= 0.0:
			continue
		enemy.call(&"apply_skill_slide", offset.normalized() * minf(step * _give(enemy), room), PULL_STEP)


## The share of a pull or push an enemy takes.
func _give(enemy: Node3D) -> float:
	return 1.0 - value(&"elite_resist") if enemy.get("is_elite") == true else 1.0


## The ring is shut: the closing hit, the energy and marks of those it hurt, and the ward.
func _shut() -> void:
	var centre := caster.global_position
	var radius := value(&"radius")
	EventBus.skill_moment.emit(data.id, &"hold", centre)
	hold.emit(centre)
	var near: Array[Dictionary] = []
	for enemy in _enemies():
		var distance := flat_distance(centre, enemy)
		if distance <= radius:
			near.append({"enemy": enemy, "distance": distance})
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.distance) < float(b.distance))
	var points := PackedVector3Array()
	for entry in near:
		var enemy := entry.enemy as Node3D
		if not is_instance_valid(enemy):
			continue
		var at := enemy.global_position
		var id := enemy.get_instance_id()
		var heavy: bool = enemy.get("is_elite") == true or (enemy.has_method(&"is_boss") and enemy.call(&"is_boss"))
		var health := enemy.get("health") as HealthComponent
		var before := health.hp if health != null else 0
		var share := 1.0 + value(&"centre_bonus") * (1.0 - clampf(float(entry.distance) / maxf(radius, 0.001), 0.0, 1.0))
		hit(enemy, value(&"close_damage") * share, flat_dir(centre, enemy))
		swept.emit(at, false)
		# A blow that did nothing marks nothing and gives no energy.
		if health != null and is_instance_valid(health) and health.hp >= before:
			continue
		_marked[id] = true
		points.append(at)
		_charge = mini(_charge + (HEAVY_ENERGY if heavy else 1), int(value(&"charge_cap")))
	_set_ward(roundi(value(&"shield")))
	charged.emit(points, charge_share())


func _set_ward(points: int) -> void:
	if caster != null and is_instance_valid(caster) and caster.has_method(&"set_ward"):
		caster.call(&"set_ward", points, value(&"shield_time"))


## The opening pass up to game second to: every enemy the ring has reached on the way out is hit once, nearest
## first, harder the fuller the charge; a marked one is also thrown out and slowed.
func _open_to(to: float) -> void:
	var centre := _burst_centre if _burst_centre.is_finite() else caster.global_position
	var ring := ring_radius_at(to, value(&"radius"))
	var reached: Array[Dictionary] = []
	for enemy in SkillGeometry.damageable(_open_pool):
		if _hit_opening.has(enemy.get_instance_id()):
			continue
		var distance := flat_distance(centre, enemy)
		if distance <= ring:
			reached.append({"enemy": enemy, "distance": distance})
	reached.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.distance) < float(b.distance))
	var damage := value(&"burst_damage") * (1.0 + value(&"charge_bonus") * charge_share())
	for entry in reached:
		var enemy := entry.enemy as Node3D
		if not is_instance_valid(enemy):
			continue
		var id := enemy.get_instance_id()
		_hit_opening[id] = true
		var at := enemy.global_position
		var away := flat_dir(centre, enemy)
		hit(enemy, damage, away)
		swept.emit(at, true)
		if not _marked.has(id) or not is_instance_valid(enemy):
			continue
		if enemy.has_method(&"apply_skill_slide"):
			enemy.call(&"apply_skill_slide", away * value(&"push") * _give(enemy), PUSH_TIME)
		if enemy.has_method(&"apply_slow"):
			enemy.call(&"apply_slow", value(&"slow"), value(&"slow_time"), data.damage_type, data.id)


## Live, damageable enemies with a hurt box, wherever they stand.
func _enemies() -> Array[Node3D]:
	var all: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Node3D
		if enemy == null or not enemy.is_inside_tree():
			continue
		if enemy.has_method(&"has_hurt_shape") and not enemy.call(&"has_hurt_shape"):
			continue
		all.append(enemy)
	return SkillGeometry.damageable(all)
