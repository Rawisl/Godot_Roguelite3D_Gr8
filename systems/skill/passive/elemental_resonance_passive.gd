class_name ElementalResonancePassive
extends PassiveEffect
## Elemental Resonance, the answer to ill effects on the commander. `charge_hits` sword hits fill the physical orb, a
## skill cast the magic one; with both full the commander resonates for `duration` seconds, then rests `rest`. While
## it lasts every plain swing bursts for `burst_damage` percent of the skill base damage within `radius`: round the first
## enemy it hits, or, when it hits nobody, at the end of its reach. Meanwhile
## no slow, stun, cooldown drain or weapon wear takes hold: each one kept off bursts at whoever did it and adds `extend`
## seconds, up to `most_time` in all (at most one answer every `block_gap` seconds). An ill effect that comes while the
## orbs are not full is kept off and starts the resonance at once, unless it rests.
## Looks: two orbs turn round the commander and join into a two-coloured halo behind it.

const AURA_PRIORITY := 45

var hits := 0
var magic_ready := false
## Game seconds of the resonance left and gone by, 0 left when there is none.
var left := 0.0
var _gone := 0.0
var _rest := 0.0
var _gap_left := 0.0
## Metres the swing being played reaches, and whether it has hit somebody.
var _reach := 2.0
var _swing_hit := false


func is_active() -> bool:
	return left > 0.0


func on_level_changed() -> void:
	_show()


func on_swing_started(swing: Dictionary) -> void:
	_reach = float(swing.get("reach", _reach))
	_swing_hit = false
	var look := fx()
	if look == null or not is_active():
		return
	var color := look.resonance_magic_color if int(swing.get("combo_step", 0)) % 2 == 0 else look.resonance_physical_color
	look.request_swing(color, 1.2, AURA_PRIORITY, 0.0, float(swing.get("strike_in", 0.0)) + 0.15)


## The blade landed, after on_sword_hit when it hit: a swing through the air bursts too.
func on_swing_struck(_combo_step: int, direction: Vector3) -> void:
	if not is_active() or _swing_hit or caster() == null:
		return
	var way := Vector3(direction.x, 0.0, direction.z).normalized()
	burst_at(caster().global_position + way * _reach, direction)


func on_sword_hit(_combo_step: int, direction: Vector3, targets: Array) -> void:
	_swing_hit = true
	if is_active():
		for target in targets:
			if is_instance_valid(target):
				burst_at((target as Node3D).global_position, direction)
				return
		return
	if _rest > 0.0:
		return
	hits = mini(hits + 1, int(value(&"charge_hits")))
	_try_start()


func on_skill_cast(_skill_id: StringName, _origin: Vector3) -> void:
	if is_active() or _rest > 0.0:
		return
	magic_ready = true
	if fx() != null:
		fx().resonance_cast(true)
	_try_start()


func on_debuff(from: Node3D) -> bool:
	if not is_active():
		if _rest > 0.0:
			return false
		start()
	_answer(from)
	return true


func _try_start() -> void:
	if hits >= int(value(&"charge_hits")) and magic_ready:
		start()
	else:
		_show()


func start() -> void:
	hits = 0
	magic_ready = false
	left = value(&"duration")
	_gone = 0.0
	_gap_left = 0.0
	var who := caster()
	var status := who.get("status") as StatusComponent if who != null else null
	if status != null:
		status.remove(StatusComponent.SLOW)
	if fx() != null and who != null:
		fx().resonance_start(who.global_position)
	_show()


## An ill effect was kept off: it bursts back at whoever did it.
func _answer(from: Node3D) -> void:
	if _gap_left > 0.0:
		return
	_gap_left = value(&"block_gap")
	left = minf(left + value(&"extend"), maxf(value(&"most_time") - _gone, 0.0))
	var who := caster()
	var at := from.global_position if is_instance_valid(from) else who.global_position
	burst_at(at, Vector3.ZERO)
	if fx() != null:
		fx().counter(from if is_instance_valid(from) else who)


## A burst at centre. Returns the enemies hit.
func burst_at(centre: Vector3, direction: Vector3) -> Array[Node3D]:
	if caster() == null:
		return []
	var info := skill_hit_info(value(&"burst_damage"), Enums.DamageType.MAGIC, direction)
	info.is_area = true
	var radius := value(&"radius")
	var hit := hit_circle(centre, radius, info)
	if fx() != null:
		fx().resonance_burst(centre, radius, hit)
	EventBus.sfx_requested.emit(&"enemy_explode", centre, -1)
	return hit


func on_removed() -> void:
	left = 0.0
	var look := fx()
	if look != null:
		look.clear_aura_source(data.id)
		look.props.clear(data.id)
		look.tell_steps(data.id, 0, 0, -1.0, look.resonance_magic_color)


func _show() -> void:
	var look := fx()
	if look == null:
		return
	var need := maxi(int(value(&"charge_hits")), 1)
	look.props.orbs(float(hits) / need, 1.0 if magic_ready else 0.0, is_active(), _rest > 0.0)
	if is_active():
		look.set_aura_source(data.id, look.resonance_core_color, 0.9, AURA_PRIORITY, 0.0, true, look.resonance_magic_color)
		look.tell_steps(data.id, need + 1, need + 1, clampf(left / value(&"duration"), 0.0, 1.0), look.resonance_magic_color)
	else:
		look.clear_aura_source(data.id)
		look.tell_steps(data.id, hits + int(magic_ready), need + 1, -1.0, look.resonance_magic_color)


func _physics_process(delta: float) -> void:
	_gap_left = maxf(0.0, _gap_left - delta)
	if is_active():
		left -= delta
		_gone += delta
		if left <= 0.0:
			left = 0.0
			_rest = value(&"rest")
		_show()
	elif _rest > 0.0:
		_rest = maxf(0.0, _rest - delta)
		if _rest <= 0.0:
			_show()
