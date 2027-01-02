class_name ElementalResonancePassive
extends PassiveEffect
## Elemental Resonance, the answer to ill effects on the commander. `charge_hits` sword hits fill the physical orb, a
## skill cast the magic one; with both full the commander resonates for `duration` seconds, then rests `rest`. While
## it lasts every plain swing bursts for `burst_damage` percent of the skill base damage within `radius`: round the first
## enemy it hits, or, when it hits nobody, at the end of its reach. Every enemy caught in a burst bursts once more where it
## stood, at most once every `echo_gap` seconds each; those bursts spread the same way. They only
## carry the blow further: whoever one swing has already hurt takes nothing more from the bursts it set off. Meanwhile
## no slow, stun, cooldown drain or weapon wear takes hold: each one kept off bursts at whoever did it and adds `extend`
## seconds, up to `most_time` in all (at most one answer every `block_gap` seconds). An ill effect that comes while the
## orbs are not full is kept off and starts the resonance at once, unless it rests.
## Looks: two orbs cross on their rounds about the commander and join into a two-coloured halo behind it (PassiveOrbs).

const AURA_PRIORITY := 45
## Seconds from a burst to those of the enemies it caught.
const ECHO_WAIT := 0.14
## Most of those set off in one tick, so a caught horde goes off as a run of bursts and not in one frame.
const ECHOES_PER_TICK := 4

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
## Seconds before an enemy (instance id) may burst again.
var _echo_rest: Dictionary[int, float] = {}
## Bursts still to come: {at, left, struck (instance ids the same swing has hurt, shared by all its bursts)}.
var _echoes: Array[Dictionary] = []


func is_active() -> bool:
	return left > 0.0


func pack_state() -> Array[int]:
	return [hits, int(magic_ready), int(is_active()), int(_rest > 0.0)]


func follow_state(state: Array) -> void:
	hits = state[0]
	magic_ready = state[1] != 0
	# A copy counts nothing down by itself.
	left = INF if state[2] != 0 else 0.0
	_rest = INF if state[3] != 0 else 0.0
	_show()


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
	charge_magic()
	_try_start()


## A cast fills the magic orb.
func charge_magic() -> void:
	tell(&"charge_magic", [])
	magic_ready = true
	if fx() != null:
		fx().resonance_cast(true)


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
	tell(&"start", [])
	hits = 0
	magic_ready = false
	# A copy ends it when the owner's card says so.
	left = INF if is_copy() else value(&"duration")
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
	counter_foe(from if is_instance_valid(from) else who)


## A burst at centre. Returns the enemies hit.
func burst_at(centre: Vector3, direction: Vector3) -> Array[Node3D]:
	tell(&"burst_at", [centre, direction])
	var hit := _strike(centre, direction, {})
	if fx() != null:
		fx().resonance_burst(centre, value(&"radius"), hit)
	sound(&"enemy_explode", centre)
	return hit


## The hit of a burst, without its look, on those not in struck yet; each enemy caught that may burst again will.
func _strike(centre: Vector3, direction: Vector3, struck: Dictionary[int, bool]) -> Array[Node3D]:
	if caster() == null:
		return []
	var info := skill_hit_info(value(&"burst_damage"), Enums.DamageType.MAGIC, direction)
	info.is_area = true
	var hit := hit_circle(centre, value(&"radius"), info, struck)
	for enemy in hit:
		if is_instance_valid(enemy):
			struck[enemy.get_instance_id()] = true
	for enemy in hit:
		if not is_instance_valid(enemy) or _echo_rest.has(enemy.get_instance_id()):
			continue
		_echo_rest[enemy.get_instance_id()] = value(&"echo_gap")
		_echoes.append({"at": enemy.global_position, "left": ECHO_WAIT, "struck": struck})
	return hit


## Sets off the bursts whose time has come. Those they bring on wait for their own.
func _tick_echoes(delta: float) -> void:
	for key in _echo_rest.keys():
		_echo_rest[key] -= delta
		if _echo_rest[key] <= 0.0:
			_echo_rest.erase(key)
	var due: Array[Dictionary] = []
	for echo in _echoes:
		echo.left = float(echo.left) - delta
	# The oldest stand first.
	while due.size() < ECHOES_PER_TICK and not _echoes.is_empty() and float(_echoes[0].left) <= 0.0:
		due.append(_echoes.pop_front())
	for echo in due:
		var at: Vector3 = echo.at
		_strike(at, Vector3.ZERO, echo.struck)
		if fx() != null:
			fx().resonance_echo(at, value(&"radius"))
	# Many at once are one sound.
	if not due.is_empty():
		sound(&"enemy_explode", due[0].at)


func on_commander_died() -> void:
	_echoes.clear()
	left = 0.0
	hits = 0
	magic_ready = false
	_show()


func on_removed() -> void:
	super()
	_echoes.clear()
	left = 0.0


func _show() -> void:
	var look := fx()
	if look == null:
		return
	var need := maxi(int(value(&"charge_hits")), 1)
	look.props.orbs.hold(float(hits) / need, 1.0 if magic_ready else 0.0, is_active(), _rest > 0.0)
	if is_active():
		look.set_aura_source(data.id, look.resonance_core_color, 0.9, AURA_PRIORITY, 0.0, true, look.resonance_magic_color)
		look.tell_steps(data.id, need + 1, need + 1, clampf(left / value(&"duration"), 0.0, 1.0), look.resonance_magic_color)
	else:
		look.clear_aura_source(data.id)
		look.tell_steps(data.id, hits + int(magic_ready), need + 1, -1.0, look.resonance_magic_color)


func _physics_process(delta: float) -> void:
	_gap_left = maxf(0.0, _gap_left - delta)
	_tick_echoes(delta)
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
