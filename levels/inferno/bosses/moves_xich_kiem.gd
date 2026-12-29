extends "res://levels/inferno/bosses/boss_moves.gd"
## Xích Kiếm, the red sabre: a wide cut (chem_kiem), a straight one that leaves the sabre in the ground
## (bo_kiem), a stamp that raises burning rock before it (dam_dat), and the sabre driven down for a storm
## of fire round itself (cam_kiem): keep off it until the storm is gone, then strike.

const STORM := 3.3


func options(distance: float) -> Dictionary:
	return {
		&"chem_kiem": 3.2 if distance < 4.4 else 0.0,
		&"bo_kiem": 2.6 if distance < 5.0 else 0.0,
		&"dam_dat": 2.4 if distance > 2.8 and distance < 8.5 else 0.0,
		&"cam_kiem": 1.8 if distance < 4.0 else 0.0,
	}


func rest_of(move: StringName) -> float:
	match move:
		&"cam_kiem":
			return 13.0
		&"dam_dat":
			return 6.0
	return 0.0


func siege() -> StringName:
	return &"bo_kiem"


func close_reach() -> float:
	return 4.0


func _chem_kiem() -> void:
	_boss_play("chem_kiem")
	if not await _aim_until(0.25, 8.0):
		return
	var yaw := boss.rotation.y
	_warn_sector(_here(), yaw, 4.4, 150.0, 0.45)
	_blade_trail(0.62, 0.9, 0.25)
	if not await _until(0.74):
		return
	_sfx(&"inf_swing_heavy")
	Fx.embers(_stage, _on_bone("hand_R", SABRE_TIP), 14, 4.0)
	_strike_sector(_here(), yaw, 4.4, 150.0, 18, 3.0)
	await _until(1.45)


func _bo_kiem() -> void:
	_boss_play("bo_kiem")
	if not await _aim_until(0.45, 6.0):
		return
	var yaw := boss.rotation.y
	var from := _spot(0, 0.6)
	_warn_box(from, yaw, 4.9, 1.7, 0.55)
	_blade_trail(0.84, 1.03, 0.3)
	if not await _until(1.0):
		return
	var struck := _on_ground(_on_bone("hand_R", SABRE_TIP))
	Fx.blast(_stage, struck, 1.0)
	_crash(struck, 1.7)
	if target != null and not boss._is_hero(target):
		boss.strike_building()
	_strike_box(from, yaw, 4.9, 1.7, 30, 4.0)
	open = true
	await _until(1.95)


func _dam_dat() -> void:
	_boss_play("dam_dat")
	if not await _aim_until(0.45, 4.0):
		return
	var yaw := boss.rotation.y
	_warn_sector(_here(), yaw, 8.0, 70.0, 0.75)
	if not await _until(1.2):
		return
	var foot := _on_ground(_bone("foot_L"))
	Fx.ring(_stage, foot, 2.4, Fx.FIRE, 0.35, 0.5)
	_crash(foot, 1.6, &"inf_fissure")
	Fx.cracks(_stage, _spot(0, 3.0), 3.0, 3.2)
	var rock := _shaded(FIRE_ROCK)
	var struck := false
	for row in 5:
		if not await _until(1.22 + row * 0.08):
			return
		var far := 2.5 + row * 1.25
		var count := 3 + row
		for i in count:
			var angle := deg_to_rad(lerpf(-31.0, 31.0, float(i) / (count - 1)) + _dice.randf_range(-3.0, 3.0))
			var out := Vector3(sin(yaw + angle), 0, cos(yaw + angle))
			var spot := _here() + out * (far + _dice.randf_range(-0.25, 0.25))
			_fire_rock(spot, _dice.randf_range(1.3, 1.9) + row * 0.12, out * _dice.randf_range(0.15, 0.4), rock, 1.7)
			if i % 2 == 0:
				_burning(spot, 0.9, 2.2)
		# The rock reaches them row by row.
		if not struck and _away().length() < far + 0.7 and _in_sector(_here(), yaw, 8.0, 70.0):
			struck = _strike_them(35, 7.0, _away())
	await _until(2.5)


func _cam_kiem() -> void:
	_boss_play("cam_kiem")
	_warn_ring(_here(), 3.4, 1.33)
	if not await _until(1.33):
		return
	Fx.blast(_stage, _spot(-0.3, 1.5), 1.2)
	Fx.ring(_stage, _here(), 3.8, Fx.FIRE, 0.4, 0.5)
	_crash(_here(), 3.4)
	_sfx(&"inf_golem_storm")
	_strike_ring(_here(), 3.4, 28, 6.0)
	var storm := _twister(_here(), [[2.1, 2.9, 5.2, 5.0], [2.5, 3.6, 5.8, 3.5]], 2.4)
	var burnt := _time + 0.6
	while _time < 4.2:
		if not is_copy and _time < 3.9 and _boss_anim.current_animation_position > 2.5:
			_boss_anim.seek(_boss_anim.current_animation_position - 0.915)  # wrings the sabre for as long as the fire lasts
		if _time > burnt and _hero != null and _away().length() < STORM:
			burnt = _time + 0.6
			_strike_them(10, 4.0, _away())
		if not await _next():
			_end_twister(storm)
			return
	_end_twister(storm)
	Fx.dust(_stage, _here(), 2.4, 16, Fx.SMOKE)
	open = true
	await _until(5.3)
