class_name ArrowProjectile
extends Projectile

@export var aim_height: float = 0.9
@export var max_flight_time: float = 5.0

var _homing: bool = false
var _dest: Vector3 = Vector3.ZERO
var _life: float = 0.0

func _ready() -> void:
	add_to_group(&"projectile")
	body_entered.connect(_on_body_entered)
	_ensure_visual_fallback()

func fire(from: Vector3, to: Node3D, dmg: int, dmg_type: Enums.DamageType, spd: float, src: Node = null) -> void:
	super.fire(from, to, dmg, dmg_type, spd, src)
	_homing = true
	_life = 0.0
	_dest = _aim_point(to)
	_face(_dest - from)

func _physics_process(delta: float) -> void:
	if not in_use:
		return
	# Arena time: slow while the boss fight runs in the Hazard room.
	delta *= TimeManager.arena_scale_for(self)
	_life += delta
	if _life > max_flight_time:
		release()
		return

	if _homing:
		if _is_alive(target):
			_dest = _aim_point(target)
		else:
			_lose_target()
			if not in_use:
				return

	var to_dest := _dest - global_position
	var step := speed * delta
	if to_dest.length() <= step:
		global_position = _dest
		if _homing:
			_hit(target as Enemy)
		else:
			release()
		return
	var dir := to_dest.normalized()
	global_position += dir * step
	_face(dir)

## Target died in flight, keep flying to its last position.
func _lose_target() -> void:
	_homing = false
	target = null
	for body in get_overlapping_bodies():
		if _is_alive(body):
			_hit(body as Enemy)
			return

func _on_body_entered(body: Node) -> void:
	if not in_use or _homing:
		return
	if _is_alive(body):
		_hit(body as Enemy)

func _hit(e: Enemy) -> void:
	if _is_alive(e):
		var valid_src: Node = source if is_instance_valid(source) else null
		var hit_dir := (e.global_position - global_position).normalized() if (e.global_position - global_position).length_squared() > 0.0001 else Vector3.FORWARD
		var info := DamageInfo.outgoing(float(damage), hit_dealt_mult(), damage_type, valid_src, 0.0, hit_dir)
		var amount: int = e.take_damage(info)
		EventBus.projectile_hit.emit(e, amount,
				StringName(Enums.DamageType.keys()[damage_type]), info.resist)
		_apply_wound(e, info)
	release()

## Trong thuong card: a tower arrow that connects makes the enemy take more damage for a while.
func _apply_wound(e: Enemy, info: DamageInfo) -> void:
	# The firing tower can be destroyed and freed while the arrow is still in flight.
	if info.immune or not is_instance_valid(source) or not (source is Tower):
		return
	var pct := TowerCards.wound_pct(TowerCards.card_level(get_tree(), TowerCards.WOUND))
	if pct > 0.0 and is_instance_valid(e) and not e.is_dead:
		e.apply_wound(pct, TowerCards.WOUND_DURATION)

func _aim_point(n: Node3D) -> Vector3:
	return n.global_position + Vector3.UP * aim_height

func _is_alive(obj) -> bool:
	return (obj != null 
		and is_instance_valid(obj) 
		and obj is Enemy 
		and not obj.is_dead)

## rotation direction of arrow tracking to the dest obj
func _face(dir: Vector3) -> void:
	if dir.length_squared() < 0.0001:
		return
	var up := Vector3.UP if absf(dir.normalized().y) < 0.99 else Vector3.FORWARD
	look_at(global_position + dir, up)
