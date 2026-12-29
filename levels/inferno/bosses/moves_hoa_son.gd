extends "res://levels/inferno/bosses/boss_moves.gd"
## Hỏa Sơn, the volcano. Its arms sweep twice and hammer once. When it erupts (phun_trao) the bombs fall
## where it was turned, on its own horde too, and on the Fortress if that is there: lead it round. The
## fuse (ngoi_no) runs after the commander along the way they went; led back to its feet it sets the
## mountain off at once.

const VENT_REACH := 15.5
const VENT_ARC := 90.0
const BOMBS := 8
const BOMB_RADIUS := 1.3
## What each of the three bursts costs the Fortress.
const WALL_BLOW := 45
## Share of its health a bomb takes from one of the horde.
const OWN_HORDE := 0.6
## Metres from its middle at which the fuse finds it, and how far it has to have gone out first.
const FUSE_HOME := 3.2
const FUSE_OUT := 4.2


func options(distance: float) -> Dictionary:
	return {
		&"quat_tay": 3.0 if distance < 5.0 else 0.0,
		&"gia_dat": 2.5 if distance < 4.6 else 0.0,
		&"phun_trao": 2.2,
		&"ngoi_no": 2.0 if distance < 12.0 else 0.0,
	}


func rest_of(move: StringName) -> float:
	match move:
		&"phun_trao":
			return 14.0
		&"ngoi_no":
			return 16.0
	return 0.0


func siege() -> StringName:
	return &"gia_dat"


func close_reach() -> float:
	return 4.8


func _crater() -> Vector3:
	return _crater_mouth()


func _quat_tay() -> void:
	_boss_play("quat_tay")
	_sfx(&"inf_swing_heavy")
	if not await _aim_until(0.5, 4.0):
		return
	var yaw := boss.rotation.y
	_warn_sector(_here(), yaw, 4.6, 170.0, 0.78)
	_blade_trail(1.12, 1.5, 0.3, "hand_R", Vector3(0, 0.1, 0.1), Vector3(0, -0.75, 0.3))
	if not await _until(1.31):
		return
	Fx.dust(_stage, _spot(0, 3.0), 1.6, 12)
	_strike_sector(_here(), yaw, 4.6, 170.0, 20, 3.0)
	_warn_sector(_spot(0, 1.0), yaw, 5.2, 170.0, 0.76)
	_blade_trail(1.95, 2.3, 0.3, "hand_L", Vector3(0, 0.1, 0.1), Vector3(0, -0.6, 0.3))
	if not await _until(2.09):
		return
	_sfx(&"inf_swing_heavy")
	Fx.dust(_stage, _spot(0, 4.2), 1.8, 14)
	_strike_sector(_spot(0, 1.0), yaw, 5.2, 170.0, 26, 5.0)
	await _until(3.3)


func _gia_dat() -> void:
	_boss_play("gia_dat")
	if not await _aim_until(0.7, 3.0):
		return
	var at := _spot(0, 3.1)
	_warn_ring(at, 2.1, 0.8)
	if not await _until(1.5):
		return
	Fx.ring(_stage, at, 2.4, Fx.FIRE, 0.35, 0.4)
	Fx.embers(_stage, _crater(), 18, 4.0)
	_crash(at, 2.3)
	_strike_ring(at, 2.1, 32, 5.0)
	open = true
	await _until(2.9)


func _phun_trao() -> void:
	_boss_play("phun_trao")
	_sfx(&"inf_gather")
	var warned := false
	while _time < 2.0:
		var way := _away()
		_turn(rotate_toward(boss.rotation.y, atan2(way.x, way.z), _step * 2.0))
		if not warned and _time > 0.6:
			warned = true
			_warn_sector(_here(), boss.rotation.y, VENT_REACH, VENT_ARC, 2.4)
		if warned:
			_turn_warning(_here(), boss.rotation.y)
		if not await _next():
			return
	if not await _until(3.0) or not await _bursts(3.0):
		return
	open = true
	for puff in 6:
		if not await _until(4.8 + puff * 0.35):
			return
		Fx.dust(_stage, _crater(), 0.9, 8, Fx.SMOKE)
	await _until(6.9)


## Three bursts, half a second apart, the way it faces.
func _bursts(from: float) -> bool:
	for burst in 3:
		if not await _until(from + burst * 0.5):
			return false
		_volley(boss.rotation.y)
	return true


func _volley(yaw: float) -> void:
	var from := _crater()
	Fx.flash(_stage, from, Fx.GOLD, 4.5, 0.25)
	Fx.embers(_stage, from, 30, 11.0)
	_sfx(&"inf_flame_throw")
	_camera.position += Vector3.UP
	for i in BOMBS:
		var angle: float = yaw + _dice.randf_range(-0.76, 0.76)
		var to: Vector3 = _here() + Vector3(sin(angle), 0, cos(angle)) * _dice.randf_range(3.0, 14.5)
		if i == 0 and _in_sector(_here(), yaw, VENT_REACH, VENT_ARC):
			to = _on_ground(_hero.global_position)
		_lob(Fx.orb(_stage, from, 0.7), to, randf_range(0.6, 0.9), 3.5, _bomb_lands.bind(to))
	var fortress: Node3D = null if boss.in_hazard_room else boss._get_valid_fortress()
	if fortress != null:
		var wall: Vector3 = (boss._get_attack_point(fortress) - _here()) * Vector3(1, 0, 1)
		if wall.length() < VENT_REACH and rad_to_deg(Vector3(sin(yaw), 0, cos(yaw)).angle_to(wall)) < VENT_ARC * 0.5:
			if not is_copy:
				fortress.take_damage(DamageInfo.new(WALL_BLOW, boss.data.damage_type, boss))
			Fx.blast(_stage, _here() + wall + Vector3.UP * 1.5, 2.6)


func _bomb_lands(at: Vector3) -> void:
	Fx.blast(_stage, at, 1.2)
	_burning(at, 1.1, 2.4)
	_sfx(&"inf_flame_land", at)
	if is_copy:
		return
	boss._strike_hero(at, BOMB_RADIUS + BODY, _mult(16), 3.0)
	for unit: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if unit != boss and not unit.is_dead and not unit.is_boss() and unit.health != null \
				and unit.in_hazard_room == boss.in_hazard_room and unit.global_position.distance_to(at) < 1.8:
			unit.take_damage(DamageInfo.new(maxi(1, roundi(unit.health.max_hp * OWN_HORDE)), Enums.DamageType.PHYSICAL, boss))


func _ngoi_no() -> void:
	_boss_play("ngoi_no")
	_sfx(&"inf_golem_wrench")
	if not await _until(1.2):
		return
	Fx.cracks(_stage, _spot(1.1, 2.0), 1.5, 3.0)
	Fx.cracks(_stage, _spot(-1.2, 2.0), 1.5, 3.0)
	if _hero == null:
		return
	var points: Array[Vector3] = [_on_ground(_hero.global_position)]
	var pieces: Array[MeshInstance3D] = []
	var dim := CaveFx.glow_material(Color(1.0, 0.35, 0.05, 0.4))
	var lit := CaveFx.glow_material(Color(1.0, 0.75, 0.2, 0.95))
	var burnt := 0
	var next := 6.0
	var gone_out := false
	while _time < 11.0:
		if is_copy and _outcomes.has("caught"):
			await _catch_up(_outcomes["caught"])
			return
		if is_copy and _outcomes.has("home"):
			await _backfire()
			return
		if _time > 3.6 and _boss_anim.current_animation != "idle":
			_boss_play("idle")
		var here := _on_ground(_hero.global_position)
		if points[-1].distance_to(here) > 0.55:
			pieces.append(_fuse_piece(points[-1], here, dim))
			points.append(here)
		while _time > next:
			next += 0.045
			if burnt >= pieces.size():
				if is_copy:
					break
				# It has caught up with them: a breath to dodge in.
				_warn_ring(here, 1.5, 0.3)
				if not await _wait(0.3):
					return
				_came_to("caught", here)
				await _catch_up(here)
				return
			pieces[burnt].material_override = lit
			var near := (points[burnt + 1] - _here()).length()
			if burnt % 2 == 0:
				Fx.fire_floor(_stage, points[burnt + 1], 0.6, 1.4)
			gone_out = gone_out or near > FUSE_OUT
			burnt += 1
			if not is_copy and gone_out and near < FUSE_HOME:
				_came_to("home")
				await _backfire()
				return
		if not await _next():
			return


## The fuse goes off under them.
func _catch_up(at: Vector3) -> void:
	Fx.blast(_stage, at, 1.5)
	_sfx(&"inf_blast", at)
	_strike_ring(at, 1.5, 35, 5.0)
	await _wait(1.0)


func _fuse_piece(from: Vector3, to: Vector3, material: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	var strip := BoxMesh.new()
	strip.size = Vector3(0.34, 0.04, from.distance_to(to) + 0.1)
	piece.mesh = strip
	piece.material_override = material
	_stage.add_child(piece)
	piece.position = (from + to) * 0.5 + Vector3.UP * 0.05
	piece.rotation.y = atan2(to.x - from.x, to.z - from.z)
	return piece


## The fuse at its feet: the mountain goes off the way it is already facing, and is spent for it.
func _backfire() -> void:
	Fx.blast(_stage, _here(), 2.4)
	var from := _time
	_boss_play("phun_trao")
	_skip_clip_to(2.4)
	_warn_sector(_here(), boss.rotation.y, VENT_REACH, VENT_ARC, 0.6)
	if not await _bursts(from + 0.62):
		return
	open = true
	await _until(from + 4.6)
