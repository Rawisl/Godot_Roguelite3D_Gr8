class_name Fortress
extends StaticBody3D
## The main Fortress. Unique and fixed; cannot be built, sold or moved.
## Its HP is shared across the whole run. Damage, repairs and melee attack slots all go through here.

## A hit can land during practice even while the wall is invulnerable.
signal struck(source: Node)
## A blow landed on it in a fight: the share of its whole HP it took, 0 when it held, and the way the blow went over the
## ground, zero when nobody knows.
signal jarred(share: float, way: Vector3)

## Tolerance for float comparisons of HP percentages.
const PCT_EPSILON := 0.000001

@export var stats: FortressStats
## Meta FORT_HP level. RunLoading sets it before the Fortress enters the tree.
@export_range(0, 5) var fort_hp_level: int = 0

@onready var health: HealthComponent = %Health
@onready var _melee_slots: FortressMeleeSlots = %MeleeSlots

var _destroyed: bool = false
## Current wave state, tracked via EventBus.state_changed.
var _wave_state: StringName = &"PREP"
var _low_hp_alerted_this_wave: bool = false
## Last HP sent on fortress_hp_changed, used to compute delta.
var _last_hp: int = 0


func _ready() -> void:
	var max_hp := compute_max_hp(stats.max_hp, fort_hp_level)
	health.max_hp = max_hp
	health.hp = max_hp
	_last_hp = max_hp
	health.hp_changed.connect(_on_hp_changed)
	health.died.connect(_on_died)
	_melee_slots.setup(stats.melee_slots)
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	EventBus.wave_started.connect(_on_wave_started.unbind(1))
	EventBus.fortress_hp_changed.emit.call_deferred(health.hp, health.max_hp, 0)


#region Stats
## Effective HP = base × (1 + 0.05 × FORT_HP level), computed once in RunLoading.
static func compute_max_hp(base_hp: int, level: int) -> int:
	return roundi(base_hp * (1.0 + 0.05 * level))


func get_hp() -> int:
	return health.hp


func get_max_hp() -> int:
	return health.max_hp


func is_full() -> bool:
	return health.hp >= health.max_hp


func is_destroyed() -> bool:
	return _destroyed


## Missing HP percentage as a float, not rounded before multiplying by price.
func get_missing_pct() -> float:
	if health.max_hp <= 0:
		return 0.0
	return float(health.max_hp - health.hp) / float(health.max_hp) * 100.0
#endregion


#region Damage
## fortress_damage = raw × (1 - armor), rounded up once, minimum 1.
## True damage ignores armor. Armor is capped at fortress_armor_cap.
static func compute_damage(raw: int, is_true: bool, armor_pct: float) -> int:
	if raw <= 0:
		return 0
	if is_true:
		return raw
	var armor := clampf(armor_pct, 0.0, GameConfig.fortress_armor_cap)
	return maxi(1, ceili(raw * (1.0 - armor) - PCT_EPSILON))


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> void:
	if _destroyed:
		return
	var info: DamageInfo = null
	if damage_input is DamageInfo:
		info = damage_input
	elif damage_input is int:
		info = DamageInfo.new(damage_input, p_damage_type)
	if info == null:
		return
	struck.emit(info.source)
	if CoopMode.is_client():
		return
	if not _can_take_damage():
		return
	StructureDamage.apply_fortress(info, get_tree())
	if not info.is_true and _commander_away():
		info.amount = maxi(1, roundi(float(info.amount) * GameConfig.fortress_unmanned_damage_taken))

	var amount := GameModeData.scale_hit(info, GameModeData.of_run(get_tree()).damage_to_fortress_mult)
	var final_amount := compute_damage(amount, info.is_true, stats.armor_pct)
	if final_amount <= 0:
		return
	var final_info := DamageInfo.new(final_amount, info.damage_type, info.source, info.knockback_force, info.hit_direction).caused_by(info.cause)
	var taken := health.take_damage(final_info)
	if taken <= 0:
		return
	var src_name := &""
	if info.source != null and is_instance_valid(info.source):
		src_name = StringName(info.source.name)
	EventBus.fortress_damaged.emit(taken, _damage_type_name(info.damage_type), src_name)
	jarred.emit(float(taken) / health.max_hp, _way_of(info))


## The aftershock of a blow meant for the commander: a share of max HP past armor, which never takes the HP below
## floor_share. It is felt even when nothing is lost. Returns the HP taken.
func take_aftershock(share: float, floor_share: float, way: Vector3, cause: StringName) -> int:
	if _destroyed or not _can_take_damage():
		return 0
	var amount := mini(roundi(health.max_hp * share), health.hp - ceili(health.max_hp * floor_share))
	var taken := health.take_damage(DamageInfo.true_damage(amount).caused_by(cause)) if amount > 0 else 0
	if taken > 0:
		EventBus.fortress_damaged.emit(taken, _damage_type_name(Enums.DamageType.PHYSICAL), cause)
	jarred.emit(share, way)
	return taken


## From where its attacker stands. The direction of the hit is only for one that names nobody: a unit in a melee place
## aims at that place, a step away from it on any side.
func _way_of(info: DamageInfo) -> Vector3:
	var from := info.source as Node3D if is_instance_valid(info.source) else null
	return global_position - from.global_position if from != null else info.hit_direction


## The price of a commander's fall: a share of max HP, taken in every wave state and past armor.
## Not an attack, so fortress_damaged is not sent. Returns the HP taken.
## In a co-op run the server takes it, once for each fall.
func apply_death_penalty(pct: float) -> int:
	if _destroyed or pct <= 0.0 or CoopMode.is_client():
		return 0
	return health.take_damage(DamageInfo.true_damage(roundi(health.max_hp * pct)).caused_by(&"commander_fall"))


## True while every commander is down or inside the town, so nobody is out defending the walls.
func _commander_away() -> bool:
	var heroes := Heroes.all(get_tree())
	return not heroes.is_empty() and heroes.all(_is_away)


func _is_away(commander: Node) -> bool:
	return bool(commander.get(&"is_dead")) or (commander.has_method(&"is_in_town") and commander.is_in_town())


func _can_take_damage() -> bool:
	return _wave_state == &"COMBAT" or _wave_state == &"BOSS_COMBAT"


static func _damage_type_name(t: Enums.DamageType) -> StringName:
	return StringName(Enums.damage_type_key(t))
#endregion


#region Repair
## The heal of the one repair: floor(heal_pct x max HP), clamped at max. Charges, Mithril,
## cooldown and the other conditions belong to EmergencyRepair, which sends fortress_repaired.
## Refused (0) when destroyed or at full HP. Returns the HP actually healed.
func repair(heal_pct: float) -> int:
	if _destroyed or is_full() or heal_pct <= 0.0:
		return 0
	var amount := floori(health.max_hp * heal_pct + PCT_EPSILON)
	if CoopMode.is_client():
		CoopMode.ask(CoopProtocol.Ask.REPAIR, heal_pct)
		return mini(amount, health.max_hp - health.hp)
	return health.heal(amount)
#endregion


## Co-op client: takes the HP the server says.
func follow(hp: int, max_hp: int) -> void:
	if hp == health.hp and max_hp == health.max_hp:
		return
	health.max_hp = max_hp
	health.hp = hp
	health.hp_changed.emit(hp, max_hp)
	if hp <= 0:
		health.died.emit()


#region Melee attack slots
## Claims one of the fortress_melee_slots attack positions. Returns false when full (the unit must WAIT).
func claim_melee_slot(attacker: Node3D) -> bool:
	return _melee_slots.claim(attacker)


func release_melee_slot(attacker: Node3D) -> void:
	_melee_slots.release(attacker)


func has_melee_slot(attacker: Node3D) -> bool:
	return _melee_slots.has(attacker)


## Attack position of a unit holding a slot. Without a slot, returns the gate center.
func get_melee_slot_position(attacker: Node3D) -> Vector3:
	return _melee_slots.position_for(attacker)


## Radius of the circle units stand on to hit a round Fortress, 0 for a straight wall.
func get_ring_radius() -> float:
	return _melee_slots.ring_radius


func get_free_melee_slots() -> int:
	return _melee_slots.free_count()


## Slot holders walk onto their slot before swinging (read by Enemy), as on towers, instead
## of stopping attack_range short; the units waiting behind them then fit on crowd_wait_ring.
func get_melee_arrive_distance() -> float:
	return Tower.MELEE_ARRIVE_DISTANCE
#endregion


func _on_hp_changed(hp: int, max_hp: int) -> void:
	var delta := hp - _last_hp
	_last_hp = hp
	EventBus.fortress_hp_changed.emit(hp, max_hp, delta)
	_check_low_hp(hp, max_hp)


## At low_hp_warning_pct, emit fortress_low_hp once per wave. The HUD bar shows the warning.
func _check_low_hp(hp: int, max_hp: int) -> void:
	if _destroyed or _low_hp_alerted_this_wave or max_hp <= 0 or hp <= 0:
		return
	var ratio := float(hp) / float(max_hp)
	if ratio > stats.low_hp_warning_pct:
		return
	_low_hp_alerted_this_wave = true
	EventBus.fortress_low_hp.emit(ratio)


func _on_died() -> void:
	if _destroyed:
		return
	_destroyed = true
	_melee_slots.release_all()
	EventBus.fortress_destroyed.emit()


func _on_state_changed(new_state: StringName) -> void:
	_wave_state = new_state


func _on_wave_started(_wave_index: int) -> void:
	_low_hp_alerted_this_wave = false
