extends "res://levels/cave/enemies/cave_enemy.gd"
## Haunted armour. Its shield takes nearly all of a hit from the front, and it turns slowly: get
## round behind it. An elite raises that shield for others too: every few seconds the two allies nearest to it get
## a ward that takes one hit whole.

const SPARK_GAP := 0.2
const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const WardBubble := preload("res://entities/enemy/skills/ward_bubble.gd")
const WARD := &"ward"
const WARD_CLIP := &"melee/Melee_Block"
const WARD_GOLD := Color(1.0, 0.85, 0.45)
## Second of the clip at which the shield is up.
const SHIELD_UP := 0.3
const WARD_RECOVER := 0.35

var _spark_left := 0.0
var _warded := false


static var _armour_data_defaults: HauntedArmourData

## This unit's numbers, from its data (HauntedArmourData). The defaults when the data is of another kind,
## as in a preview or a test.
func _armour_data() -> HauntedArmourData:
	if data is HauntedArmourData:
		return data as HauntedArmourData
	if _armour_data_defaults == null:
		_armour_data_defaults = HauntedArmourData.new()
	return _armour_data_defaults


func blocks_hit(info: DamageInfo) -> bool:
	if info == null or is_dead or info.is_dot or info.is_true or info.typeless or info.guard_break > 0.0:
		return false
	var from := info.source as Node3D
	if from == null:
		return false
	var offset := from.global_position - global_position
	offset.y = 0.0
	return offset.length_squared() < 0.01 \
			or rad_to_deg(_facing().angle_to(offset)) <= _armour_data().block_arc_deg * 0.5


func get_taken_mult(info: DamageInfo = null) -> float:
	var mult := super(info)
	if info != null and blocks_hit(info):
		mult *= _armour_data().block_taken_mult
	return mult


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	var done := super(damage_input, p_damage_type)
	if _spark_left <= 0.0 and damage_input is DamageInfo and blocks_hit(damage_input):
		_spark_left = SPARK_GAP
		Fx.flash(get_parent(), global_position + _facing() * 0.8 + Vector3.UP * 1.3, Color(1.0, 0.85, 0.45), 1.4)
		Fx.arc(get_parent(), global_position + Vector3.UP * 1.3, rotation.y, 1.0, Color(1.0, 0.85, 0.45), 100.0, 0.0)
	return done


## Its one skill, and only an elite's: it needs allies to shield, not the commander.
func _may_use_skill() -> bool:
	return has_elite_skill() and not _allies_to_ward().is_empty()


func _try_skill() -> void:
	_warded = false
	start_skill(WARD)
	act(WARD_CLIP, SHIELD_UP, _armour_data().ward_windup)
	_sound_attack(&"guard_up")


func _tick_skill(_delta: float) -> void:
	if not _warded and skill_time >= _armour_data().ward_windup:
		_warded = true
		_ward_allies()
		follow_through()
	if _warded and skill_time >= _armour_data().ward_windup + WARD_RECOVER:
		end_skill(_armour_data().ward_cooldown)


## The nearest allies without a ward. Armours do not shield each other, or a few of them together would never fall.
func _allies_to_ward() -> Array[Enemy]:
	var found: Array[Enemy] = []
	for node in get_tree().get_nodes_in_group(side_group()):
		var ally := node as Enemy
		if ally == null or ally == self or ally.get_script() == get_script() or ally.is_dead or ally.is_reviving \
				or ally.is_boss() or ally.has_ward or ally.ward_off_left > 0.0 or ally.spawn_grace:
			continue
		# A cocoon and the like stands still: no unit.
		if ally.data == null or ally.data.move_speed <= 0.0:
			continue
		if flat_distance(ally.global_position) <= _armour_data().ward_radius:
			found.append(ally)
	found.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return flat_distance(a.global_position) < flat_distance(b.global_position))
	return found.slice(0, _armour_data().ward_allies)


func _ward_allies() -> void:
	_sound_attack(&"knight_ward")
	Fx.ring(get_parent(), global_position, 2.2, WARD_GOLD, 0.35)
	for ally in _allies_to_ward():
		ally.grant_ward()
		if ally.has_ward:
			WardBubble.put_on(ally)
			Fx.link(get_parent(), global_position + Vector3.UP * 1.4 * scale.y, ally.global_position + Vector3.UP, WARD_GOLD)


func is_steady() -> bool:
	return skill == WARD


func skill_rest() -> float:
	return _armour_data().ward_cooldown


## It holds itself to its own turn rate every tick.
func can_rest_tick() -> bool:
	return false


func _physics_process(delta: float) -> void:
	var before := rotation.y
	super(delta)
	var scaled := delta * TimeManager.arena_scale_for(self)
	_spark_left -= scaled
	if not is_dead:
		rotation.y = rotate_toward(before, rotation.y, _armour_data().turn_rate * scaled)
