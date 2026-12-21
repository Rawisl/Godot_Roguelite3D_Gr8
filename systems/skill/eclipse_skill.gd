class_name EclipseSkill
extends TimedSkill
## Eclipse: a ring of light of radius round the caster closes on it over CLOSE_TIME seconds, slowly at first
## and then faster, holds shut for HOLD_TIME seconds and runs back out to radius over OPEN_TIME seconds. The
## ring is centred on the caster while it closes and holds; when it starts back out it stays where the caster
## stood at that moment. The closing pass hits an enemy once when the ring line
## crosses it: the enemy stood inside the ring on the step before and the ring has now come in to its
## distance (the nearest point of its hurt box, flat). An enemy outside the ring while it closes takes nothing
## from this pass, and one standing on the caster is hit at the latest when the ring reaches the centre. The
## opening pass hits an enemy once when the ring reaches it on the way out, up to radius. Both the ring and
## the enemies move, so every step compares itself with the one before and a long frame skips nobody. The
## cooldown counts from the cast. The skill is carried on the commander: it goes when the commander dies or
## enters Commander mode, and the passes not yet made are lost. It never moves or holds an enemy. Its moments
## for the sound are "hold" and "burst". A single tier skill.

## Game seconds the ring takes to close, to stay shut and to open again.
const CLOSE_TIME := 1.0
const HOLD_TIME := 0.15
const OPEN_TIME := 0.35
## The closing ring covers 1 - progress to this power of its radius: above 1 it is slow at first and fast at the end.
const CLOSE_EASE := 2.0
## Metres from the centre inside which an enemy counts as standing on the caster.
const CENTRE_REACH := 0.05

## The ring is shut and holds at point.
signal hold(point: Vector3)
## The ring starts back out from point to radius metres.
signal burst(point: Vector3, radius: float)
## The ring crossed an enemy at point; opening is false for the closing pass and true for the opening one.
signal swept(point: Vector3, opening: bool)

## Per enemy instance id: whether the ring's radius held it on the step before (closing pass only).
var _inside_before: Dictionary = {}
## Where the ring started back out; INF until then.
var _burst_centre := Vector3.INF
var _hit_closing: Dictionary = {}
var _hit_opening: Dictionary = {}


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


func _ready() -> void:
	super._ready()
	_remember_start()


## The ring now: radius metres at the caster's feet.
func ring_radius() -> float:
	return ring_radius_at(elapsed, value(&"radius"))


## Where the ring stays once it runs back out; INF while it still follows the caster.
func burst_centre() -> Vector3:
	return _burst_centre


## True once the opening pass is over.
func is_done() -> bool:
	return elapsed >= total_time()


func _advance(from: float, to: float) -> bool:
	global_position = caster.global_position
	if from < CLOSE_TIME:
		_close_to(minf(to, CLOSE_TIME))
	if crossed(from, to, CLOSE_TIME):
		EventBus.skill_moment.emit(data.id, &"hold", caster.global_position)
		hold.emit(caster.global_position)
	if crossed(from, to, CLOSE_TIME + HOLD_TIME):
		_burst_centre = caster.global_position
		EventBus.skill_moment.emit(data.id, &"burst", caster.global_position)
		burst.emit(caster.global_position, value(&"radius"))
	if to > CLOSE_TIME + HOLD_TIME:
		_open_to(minf(to, total_time()))
	return to < total_time()


## What stood inside the ring when the cast began: the first closing step compares with this.
func _remember_start() -> void:
	var centre := caster.global_position
	var radius := value(&"radius")
	for enemy in _enemies():
		_inside_before[enemy.get_instance_id()] = flat_distance(centre, enemy) <= radius


## The closing pass up to game second to: every enemy the ring line crossed since the last step is hit once.
func _close_to(to: float) -> void:
	var centre := caster.global_position
	var ring := ring_radius_at(to, value(&"radius"))
	var shut := to >= CLOSE_TIME
	var crossed_now: Array[Dictionary] = []
	for enemy in _enemies():
		var id := enemy.get_instance_id()
		var distance := flat_distance(centre, enemy)
		var was_inside: bool = _inside_before.get(id, false)
		_inside_before[id] = distance <= ring
		if _hit_closing.has(id):
			continue
		var crossed_line := was_inside and distance >= ring
		var on_centre := shut and distance <= CENTRE_REACH
		if crossed_line or on_centre:
			crossed_now.append({"enemy": enemy, "distance": distance})
	_strike(crossed_now, centre, value(&"close_damage"), _hit_closing, false)


## The opening pass up to game second to: every enemy the ring has reached on the way out is hit once.
func _open_to(to: float) -> void:
	var centre := _burst_centre if _burst_centre.is_finite() else caster.global_position
	var ring := ring_radius_at(to, value(&"radius"))
	var reached: Array[Dictionary] = []
	for enemy in _enemies():
		if _hit_opening.has(enemy.get_instance_id()):
			continue
		var distance := flat_distance(centre, enemy)
		if distance <= ring:
			reached.append({"enemy": enemy, "distance": distance})
	_strike(reached, centre, value(&"burst_damage"), _hit_opening, true)


## Hits the enemies in list, nearest first, and marks each in done. A hit can free an enemy.
func _strike(list: Array[Dictionary], centre: Vector3, damage: float, done: Dictionary, opening: bool) -> void:
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.distance) < float(b.distance))
	for entry in list:
		var enemy := entry.enemy as Node3D
		if not is_instance_valid(enemy):
			continue
		done[enemy.get_instance_id()] = true
		var at := enemy.global_position
		hit(enemy, damage, flat_dir(centre, enemy))
		swept.emit(at, opening)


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
