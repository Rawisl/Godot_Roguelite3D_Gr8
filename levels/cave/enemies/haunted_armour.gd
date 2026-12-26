extends "res://levels/cave/enemies/cave_enemy.gd"
## Haunted armour. Its shield takes nearly all of a hit from the front, and it turns slowly: get
## round behind it.

const SPARK_GAP := 0.2
const Fx := preload("res://levels/cave/enemies/cave_fx.gd")

var _spark_left := 0.0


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
