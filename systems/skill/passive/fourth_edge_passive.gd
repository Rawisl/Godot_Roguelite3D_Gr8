class_name FourthEdgePassive
extends PassiveEffect
## Guard Breaker, the answer to shields, armour and invulnerable units: every `swings`-th plain swing, hit or miss,
## sends a wide wave along the cut when its blade lands. It flies `range` metres, `width` metres across, goes
## through every enemy and deals `wave_damage` percent of a sword hit. It ignores a raised shield, ends an invulnerable
## spell, breaks a ward and keeps wards off for `ward_off` seconds. A swing that meets a shield or an invulnerable unit
## makes the next swing send it at once.
## Looks: it is a slash like those of the active skills, so it is drawn as a Sword Wave, in steel, or in the look of the
## sword in hand when that has an element: a wide wave with a narrower one close behind it. The blade light grows longer
## with each swing before it.

const SPEED := 20.0
## Metres ahead of the commander the wave appears, as Phantom Echo's.
const START := 0.3
## The second wave: seconds after the first, and its width against it.
const SECOND_AFTER := 0.07
const SECOND_WIDTH := 0.6
const BLADE_RUN := 0.12
const BLADE_AFTER := 0.2
const MANY := 999

var count := 0
## The last swing met a guard: the next one sends the wave.
var primed := false
var _sends := false
var _met_guard := false
## The wave in flight has struck somebody: only the first is felt.
var _struck_one := false


func _ready() -> void:
	EventBus.damage_immune.connect(_on_damage_immune)
	EventBus.enemy_guard_broken.connect(_on_guard_broken)


func _on_damage_immune(_target: Node3D, info: DamageInfo) -> void:
	if info != null and info.source == caster() and not info.is_passive:
		_met_guard = true


func _on_guard_broken(target: Node3D) -> void:
	if fx() != null:
		fx().guard_shatter(target)


func on_hit_landed(target: Node3D, info: DamageInfo) -> void:
	if is_instance_valid(target) and target.has_method(&"blocks_hit") and bool(target.call(&"blocks_hit", info)):
		_met_guard = true


func _is_due() -> bool:
	return primed or count + 1 >= int(value(&"swings"))


## Whether the swing being played sends the wave is settled as it starts: a guard it meets itself primes the next.
func on_swing_started(swing: Dictionary) -> void:
	_sends = _is_due()
	var look := fx()
	if look != null and _sends:
		look.request_swing(look.slash_palette().rim, 1.3, 40, BLADE_RUN, float(swing.get("strike_in", 0.0)) + BLADE_AFTER)


func on_swing_struck(_combo_step: int, direction: Vector3) -> void:
	if _sends:
		_sends = false
		count = 0
		primed = _met_guard
		fire(direction)
	else:
		count += 1
		primed = primed or _met_guard
	_met_guard = false
	_show()


func on_level_changed() -> void:
	_show()


func on_removed() -> void:
	var look := fx()
	if look != null:
		look.clear_aura_source(data.id)
		look.set_blade_growth(0.0)
		look.tell_steps(data.id, 0, 0, -1.0, look.edge_color)


func _show() -> void:
	var look := fx()
	if look == null:
		return
	var need := maxi(int(value(&"swings")), 1)
	var steps := need - 1 if primed else mini(count, need - 1)
	look.set_blade_growth(0.35 * steps)
	look.set_aura_source(data.id, look.slash_palette().rim, 0.3 + 0.3 * steps, 40)
	look.tell_steps(data.id, steps, need, -1.0, look.edge_color)


func _on_struck(_enemy: Node3D, point: Vector3) -> void:
	if fx() != null:
		fx().edge_hit(point, not _struck_one)
	_struck_one = true


## Sends one wave along dir from the commander. Null when the commander is gone.
func fire(dir: Vector3) -> PassiveBolt:
	var who := caster()
	if who == null:
		return null
	var width := value(&"width")
	var distance := value(&"range")
	var info := sword_hit_info(value(&"wave_damage"), dir)
	info.guard_break = value(&"ward_off")
	# Drawn on whoever it hits as a slash of the active skills is.
	info.skill_id = &"sword_wave"
	var bolt := PassiveBolt.send(who, info, who.global_position, dir, null, null)
	if bolt == null:
		return null
	bolt.speed = SPEED
	bolt.distance = distance
	bolt.radius = width * 0.5
	bolt.hits = MANY
	bolt.struck.connect(_on_struck)
	_struck_one = false
	if fx() != null:
		fx().edge_release(who.global_position, dir)
		_play_wave(dir, width, distance)
		fx().bursts.after(SECOND_AFTER, _play_wave.bind(dir, width * SECOND_WIDTH, distance))
	EventBus.sfx_requested.emit(&"sword_finisher", who.global_position, -1)
	return bolt


## One Sword Wave from where the commander stands now, as SkillFxManager draws those of the active skills.
func _play_wave(dir: Vector3, width: float, distance: float) -> void:
	var who := caster()
	if who == null or not who.is_inside_tree():
		return
	var waves := who.get_tree().get_first_node_in_group(&"skill_fx")
	if waves != null and waves.has_method(&"play_sword_wave"):
		waves.call(&"play_sword_wave", who.global_position, dir, width, distance, SPEED, START)
