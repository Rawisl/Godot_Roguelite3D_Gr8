extends "res://levels/cave/enemies/cave_boss.gd"
## The two-headed bosses: the giant's body and clips, its break when the armour goes and its swing.

const SWING := &"giant_swing"
const SLAM_CLIP := &"melee/Melee_2H_Slam"
## Seconds into the slam clip at which the blow meets the ground.
const SLAM_CLIP_HIT := 0.95
const CHOP_CLIP := &"melee/Melee_2H_Attack"
const CHOP_CLIP_HIT := 0.6


var _swing_color := Color(0.86, 0.97, 1.0)

static var _two_head_data_defaults: CaveTwoHeadBossData

## This boss's numbers, from its data (CaveTwoHeadBossData). The defaults when the data is of another kind,
## as in a preview or a test.
func _two_head_data() -> CaveTwoHeadBossData:
	if data is CaveTwoHeadBossData:
		return data as CaveTwoHeadBossData
	if _two_head_data_defaults == null:
		_two_head_data_defaults = CaveTwoHeadBossData.new()
	return _two_head_data_defaults


func _close_reach() -> float:
	return _two_head_data().swing_reach * _size()


func _siege_move() -> StringName:
	return SWING


func _begin_swing() -> void:
	play_anim(CHOP_CLIP, CHOP_CLIP_HIT / _two_head_data().swing_warning)
	_sound(&"slash")
	_warn_arc(SWING, _facing(), _two_head_data().swing_reach * _size(), _two_head_data().swing_arc, _two_head_data().swing_warning)


func _tick_swing() -> void:
	var model := get_node(^"Model") as Node3D
	model.rotation.y = -0.6 * (move_time / _two_head_data().swing_warning) if _strikes == 0 else 0.5
	if _strikes == 0 and move_time >= _two_head_data().swing_warning:
		_strikes = 1
		var reach := _two_head_data().swing_reach * _size()
		Fx.arc(get_parent(), global_position + Vector3.UP * 1.4, rotation.y, reach, _swing_color, _two_head_data().swing_arc)
		Fx.cloud(get_parent(), _ahead(reach * 0.6) + Vector3.UP * 0.3, reach * 0.35, 12, 0.9, Fx.FROST)
		EventBus.screen_shake_requested.emit(0.3, &"cave_enemy")
		_strike_hero_arc(_facing(), reach, _two_head_data().swing_arc, _two_head_data().swing_damage, _two_head_data().swing_knockback)
		if not _at_hero:
			_execute_melee_strike()
	if move_time >= _two_head_data().swing_warning + 0.6:
		_end_move()


func _clear_move() -> void:
	var model := get_node_or_null(^"Model") as Node3D
	if model != null:
		model.rotation = Vector3.ZERO


func _play_break() -> void:
	play_anim(&"general/Hit_A", 0.5)
	_burst()


func _burst() -> void:
	if not is_inside_tree():
		return
	var chest := global_position + Vector3.UP * 2.3 * _size()
	Fx.flash(get_parent(), chest, Fx.FROST, 4.8, 0.35)
	Fx.shards(get_parent(), chest, 26, 3.4, 0.45, 0.9)
	EventBus.screen_shake_requested.emit(0.4, &"cave_enemy")


func _play_locomotion_anim() -> void:
	if anim_player == null or not anim_player.has_animation(&"move/Walking_A"):
		return
	var speed := data.move_speed * speed_multiplier * get_slow_factor()
	play_anim(&"move/Walking_A", speed / (_two_head_data().walk_speed * _size()))


func _play_hazard_stun_anim() -> void:
	play_anim(&"general/Hit_A", 0.3)


func get_fx_anchors() -> Dictionary:
	return {
		"core_bone": &"chest", "core_offset": Vector3.ZERO, "core_fallback": Vector3(0.0, 2.2, 0.5),
		"vent_bones": [&"upperarm.l", &"upperarm.r"] as Array[StringName],
		"vent_offset": Vector3(0.0, 0.2, -0.15), "vent_fallback": Vector3(0.0, 2.8, -0.2),
		"show_core": false, "show_plates": false,
	}


## Where a hand is now, in the world.
func _hand_position(bone: StringName) -> Vector3:
	var skeletons := find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return global_position + Vector3.UP * 2.0
	var skeleton := skeletons[0] as Skeleton3D
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
