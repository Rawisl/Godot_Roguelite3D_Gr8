class_name CannonProjectile
extends Projectile


signal exploded(center: Vector3, radius: float, hits: int)

@export var max_flight_time: float = 5.0


var _from: Vector3 = Vector3.ZERO
var _dest: Vector3 = Vector3.ZERO
var _flight_time: float = 0.0
var _t: float = 0.0
var _radius: float = 0.0
var _edge_mult: float = 1.0


func _ready() -> void:
	add_to_group(&"projectile")
	_ensure_visual_fallback()


func fire(from: Vector3, to: Node3D, dmg: int, dmg_type: Enums.DamageType, spd: float, src: Node = null) -> void:
	super.fire(from, to, dmg, dmg_type, spd, src)
	_radius = 0.0
	_edge_mult = 1.0
	var shell_scale := 1.0
	var tower := src as Tower
	if tower != null and tower.data != null:
		var lv: TowerLevelData = tower.data.levels[tower.level - 1]
		_radius = lv.splash_radius
		_edge_mult = tower.data.splash_falloff_edge
		shell_scale = lv.projectile_scale
	# Pooled shells are reused, so the scale is always set, back to 1 for a shot without a tower.
	var model := get_node_or_null("Model") as Node3D
	if model != null:
		model.scale = Vector3.ONE * shell_scale
	launch_at(from, predict_landing(from, to, spd))


func launch_at(from: Vector3, dest: Vector3) -> void:
	_from = from
	_dest = dest
	_t = 0.0
	var flat := Vector2(dest.x - from.x, dest.z - from.z).length()
	_flight_time = maxf(0.1, flat / maxf(1.0, speed))
	global_position = from


## Lead the target by its current velocity over the flight time.
static func predict_landing(from: Vector3, to: Node3D, spd: float) -> Vector3:
	if to == null or not is_instance_valid(to):
		return from
	var pos := to.global_position
	var vel := Vector3.ZERO
	if to is CharacterBody3D:
		vel = (to as CharacterBody3D).velocity
		vel.y = 0.0
	var dest := pos
	for i in 2:
		var flat := Vector2(dest.x - from.x, dest.z - from.z).length()
		dest = pos + vel * (flat / maxf(1.0, spd))
	return dest


func _physics_process(delta: float) -> void:
	if not in_use:
		return
	# Arena time: slow while the boss fight runs in the Hazard room.
	delta *= TimeManager.arena_scale_for(self)
	_t += delta
	if _t >= _flight_time or _t >= max_flight_time:
		global_position = _dest
		explode(_dest)
		release()
		return
	var k := _t / _flight_time
	var pos := _from.lerp(_dest, k)
	pos.y += 4.0 * arc_height * k * (1.0 - k)
	var dir := pos - global_position
	global_position = pos
	if dir.length_squared() > 0.0001:
		var up := Vector3.UP if absf(dir.normalized().y) < 0.99 else Vector3.FORWARD
		look_at(pos + dir, up)


## Applies blast damage around center.
func explode(center: Vector3) -> int:
	if _radius <= 0.0 or damage <= 0:
		return 0
	var valid_src: Node = source if is_instance_valid(source) else null
	var mult := hit_dealt_mult()
	var hits := 0
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var e := node as Enemy
		if e == null or not is_instance_valid(e) or e.is_dead:
			continue
		var d := sqrt(e.flat_hit_distance_sq(center))
		if d > _radius:
			continue
		# Falloff and dealt_mult are applied before the single rounding.
		var raw := blast_raw(damage, d, _radius, _edge_mult)
		if raw <= 0.0:
			continue
		var dir := e.global_position - center
		dir.y = 0.0
		var info := DamageInfo.outgoing(raw, mult, damage_type, valid_src, 0.0, dir.normalized())
		var amount: int = e.take_damage(info)
		EventBus.projectile_hit.emit(e, amount,
				StringName(Enums.DamageType.keys()[damage_type]), info.resist)
		hits += 1
		_apply_frost(e)
	exploded.emit(center, _radius, hits)
	return hits


## Bang gia card: a tower shell's explosion slows the enemies it hits.
func _apply_frost(e: Enemy) -> void:
	# The firing tower can be destroyed and freed while the shell is still in flight.
	if not is_instance_valid(source) or not (source is Tower) or not is_instance_valid(e) or e.is_dead:
		return
	var pct := TowerCards.frost_pct(TowerCards.card_level(get_tree(), TowerCards.FROST))
	if pct > 0.0:
		e.apply_slow(pct, TowerCards.FROST_DURATION, damage_type, TowerCards.SLOW_SOURCE_FROST_CARD)


## 100% at the centre, edge_mult at the radius, linear in between.
static func blast_damage(base: int, dist: float, radius: float, edge_mult: float) -> int:
	return roundi(blast_raw(base, dist, radius, edge_mult))


## Blast damage before rounding, 0 outside the radius.
static func blast_raw(base: int, dist: float, radius: float, edge_mult: float) -> float:
	if radius <= 0.0 or dist > radius:
		return 0.0
	return base * lerpf(1.0, edge_mult, dist / radius)


## Test hook: set the blast numbers without a Tower.
func setup_blast(dmg: int, radius: float, edge_mult: float, src: Node = null) -> void:
	damage = dmg
	damage_type = Enums.DamageType.BLAST
	_radius = radius
	_edge_mult = edge_mult
	source = src
	dealt_mult = src.get_dealt_mult() if src != null and src.has_method(&"get_dealt_mult") else 1.0
