extends Archer
## Frost archer. An elite looses three arrows at once in a fan, each with a row of ice bursting up behind it: stand
## between two of the red strips.

const CaveEnemy := preload("res://levels/cave/enemies/cave_enemy.gd")
const Volley := preload("res://levels/cave/enemies/ice_volley.gd")
const FAN := &"ice_fan"
const AIM_CLIP := &"ranged/Ranged_2H_Aiming"
const AIMED_AT := 0.6
const RECOVER := 0.45
## One kind for each strip, so each is told apart from the others laid from the same spot.
const STRIPS: Array[StringName] = [&"ice_fan_left", &"ice_fan", &"ice_fan_right"]

var _ways: Array[Vector3] = []
var _fan_loosed := false

static var _archer_data_defaults: FrostArcherData


## This unit's numbers, from its data (FrostArcherData). The defaults when the data is of another kind,
## as in a preview or a test.
func _archer_data() -> FrostArcherData:
	if data is FrostArcherData:
		return data as FrostArcherData
	if _archer_data_defaults == null:
		_archer_data_defaults = FrostArcherData.new()
	return _archer_data_defaults


func skill_size_mult() -> float:
	return CaveEnemy.elite_size_of(self)


func _may_use_skill() -> bool:
	return is_after_hero() and CaveEnemy.may_cast(self, FAN, _archer_data().fan_gap)


func _try_skill() -> void:
	var hero := hero_within(_archer_data().fan_range)
	if hero == null:
		return
	CaveEnemy.cast(self, FAN)
	face(hero.global_position)
	_fan_loosed = false
	_ways.clear()
	for i in STRIPS.size():
		var way := _facing().rotated(Vector3.UP, deg_to_rad(_archer_data().fan_angle_deg) * (1 - i))
		_ways.append(way)
		warn_line(STRIPS[i], way, _archer_data().fan_reach, sized(_archer_data().fan_width), _archer_data().fan_warning)
	_sound_attack(&"archer_draw")
	act(AIM_CLIP, AIMED_AT, _archer_data().fan_warning)


func _tick_skill(_delta: float) -> void:
	if not _fan_loosed and skill_time >= _archer_data().fan_warning:
		_fan_loosed = true
		_warnings.clear()
		_play_shoot_anim()
		_sound_attack(&"archer_loose")
		var volley := Volley.new()
		volley.setup(self, _archer_data(), _blow_from, _ways, maxi(1, roundi(hit_damage() * _archer_data().fan_damage)),
				skill_size_mult())
		get_parent().add_child(volley)
	if skill_time >= _archer_data().fan_warning + RECOVER:
		end_skill(_archer_data().fan_cooldown)


func skill_rest() -> float:
	return _archer_data().fan_cooldown


func is_channeling() -> bool:
	return skill == FAN and not _fan_loosed
