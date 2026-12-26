class_name BladeBreaker
extends DemonEnemy
## Armoured in jagged iron: every sword hit on it wears the commander's weapon down. Skills and towers
## cost nothing, and the base sword has no durability to lose.
## Its blow is a heavy chop down a strip of ground: one that draws blood wears the weapon further.

const GROUND_SIGN := preload("res://entities/enemy/demon/demon_ground_sign.gd")
const SCRATCHES := preload("res://art/materials/demon_blade_breaker_scratch.tres")
## The hooked iron at the end of its arms, from their joints.
const IRON_L := Vector3(-0.35, -0.9, 0.45)
const IRON_R := Vector3(0.35, -0.9, 0.45)
const CHOP_HEIGHT := 0.3
const CHOP_TIME := 0.1
## Length and width in metres, height and number of the sparks off whoever it hits.
const SPARK_LENGTH := 1.6
const SPARK_WIDTH := 1.1
const SPARK_HEIGHT := 1.0
const SPARKS := 4


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	var dealt := super(damage_input, p_damage_type)
	if dealt > 0 and damage_input is DamageInfo and _is_sword_hit(damage_input):
		_wear_weapon(demon().weapon_wear)
	return dealt


func _is_sword_hit(info: DamageInfo) -> bool:
	return info.is_from_commander() and not info.is_skill and not info.is_weapon_effect and not info.is_dot


func _after_blow(_hits: Array[Node3D], bled: Node3D) -> void:
	if bled == null:
		return
	_wear_weapon(demon().blow_wear)
	DemonSweep.cut(get_parent(), bled.global_position + Vector3.UP * SPARK_HEIGHT, _blow_area.way, SPARK_LENGTH, SPARK_WIDTH,
			look_of_fx(), CHOP_TIME, SPARKS)


func _show_windup(seconds: float) -> void:
	charge_on("ArmL", seconds, 1.0, IRON_L)
	charge_on("ArmR", seconds, 1.0, IRON_R)
	var scratches := GROUND_SIGN.new()
	get_parent().add_child(scratches)
	scratches.lay(_blow_area, SCRATCHES, look_of_fx(), seconds)
	scratches.hold_while(is_blowing)


func _show_burst() -> void:
	super()
	DemonSweep.cut(get_parent(), _blow_area.origin + Vector3.UP * CHOP_HEIGHT, _blow_area.way, _blow_area.reach,
			_blow_area.width, look_of_fx(), CHOP_TIME)


func _wear_weapon(times: int) -> void:
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState
	if run_state == null:
		return
	var hero := _get_valid_commander()
	if hero != null and hero.has_method(&"resists_debuff") and hero.call(&"resists_debuff", self):
		return
	for i in times:
		run_state.wear_equipped_weapon()
