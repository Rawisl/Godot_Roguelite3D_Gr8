extends "res://levels/inferno/bosses/boss_moves.gd"
## Tàn Kỳ, the last standard. As the fight begins it calls its two fallen knights up, once. When both are
## down again it tears its helmet off (co_tan) and fights on bareheaded, faster, with a leap of its own.
## Its three winds (goi_loc) fly to where the commander stood when it pointed, never after them.

const KNIGHTS: Array[PackedScene] = [
	preload("res://levels/inferno/bosses/units/hon_khien.tscn"),
	preload("res://levels/inferno/bosses/units/hon_kiem.tscn"),
]
const RAGE_TEMPO := 1.15
const WIND := 1.1

var called := false
var raging := false

var _knights: Array[Enemy] = []
var _kept: Node3D


func options(distance: float) -> Dictionary:
	return {
		&"quet_co": 3.0 if distance < 5.4 else 0.0,
		&"dam_co": 2.6 if distance < 6.0 else 0.0,
		&"goi_loc": 2.0 if distance > 3.5 and distance < 15.0 else 0.0,
		&"nhay_bo": 2.4 if raging and distance > 4.5 and distance < 11.0 else 0.0,
	}


func must(_distance: float) -> StringName:
	if not called:
		return &"trieu_quan"
	_knights = _knights.filter(func(unit: Variant) -> bool: return is_instance_valid(unit) and not unit.is_dead)
	return &"co_tan" if not raging and _knights.is_empty() else &""


func rest_of(move: StringName) -> float:
	match move:
		&"goi_loc":
			return 11.0
		&"nhay_bo":
			return 7.0
	return 0.0


func siege() -> StringName:
	return &"quet_co"


func close_reach() -> float:
	return 4.8


func _pack_own() -> Variant:
	return raging


## Somebody who comes later finds it bareheaded already.
func _follow_own(state: Variant, is_first: bool) -> void:
	if is_first and state:
		raging = true
		_look_raging()


## From one move to the next a stage goes; what it wears since the rage does not.
func _wear() -> Node3D:
	if _kept == null:
		_kept = Node3D.new()
		add_child(_kept)
	return _kept


func _quet_co() -> void:
	_boss_play("quet_co")
	if not await _aim_until(0.45, 6.0):
		return
	var yaw := boss.rotation.y
	_warn_sector(_here(), yaw, 5.4, 170.0, 0.55)
	_blade_trail(0.88, 1.2, 0.3, "standard", POLE_MID, POLE_TIP)
	if not await _until(1.04):
		return
	_sfx(&"inf_swing_heavy")
	_strike_sector(_here(), yaw, 5.4, 170.0, 22, 4.0)
	await _until(1.85)


func _dam_co() -> void:
	_boss_play("dam_co")
	if not await _aim_until(0.3, 9.0):
		return
	var yaw := boss.rotation.y
	var from := _spot(0, 0.6)
	_warn_box(from, yaw, 5.6, 1.4, 0.46)
	_blade_trail(0.66, 0.84, 0.25, "standard", POLE_MID, POLE_TIP)
	if not await _until(0.78):
		return
	_sfx(&"inf_swing_heavy")
	Fx.embers(_stage, _on_bone("standard", POLE_TIP), 14, 4.0)
	_strike_box(from, yaw, 5.6, 1.4, 24, 6.0)
	await _until(1.45)


func _trieu_quan() -> void:
	called = true
	_boss_play("trieu_quan")
	if not await _until(1.28):
		return
	var butt := _on_ground(_on_bone("standard", Vector3(-0.2, -0.9, 0.0)))
	Fx.blast(_stage, butt, 1.2)
	Fx.ring(_stage, butt, 4.6, Fx.FIRE, 0.6, 0.4)
	_crash(butt, 2.6)
	var graves: Array[Vector3] = [_spot(2.9, 3.0), _spot(-2.9, 3.0)]
	for grave in graves:
		_warn_ring(grave, 1.2, 0.7)
	if not await _until(1.95):
		return
	_sfx(&"inf_challenge")
	for i in KNIGHTS.size():
		Fx.cracks(_stage, graves[i], 1.5, 2.6)
		Fx.rocks(_stage, graves[i] + Vector3.UP * 0.2, 12, 1.5, 0.22, graves[i].y)
		Fx.dust(_stage, graves[i], 1.0, 12, Fx.ASH)
		var knight := _call_up(KNIGHTS[i], graves[i])
		if knight != null:
			knight.rotation.y = boss.rotation.y
			_knights.append(knight)
	await _until(3.9)


func _goi_loc() -> void:
	_boss_play("goi_loc")
	_sfx(&"inf_golem_storm")
	if not await _aim_until(0.6, 5.0):
		return
	var storms: Array[Node3D] = []
	for spot: Vector2 in [Vector2(-4.4, 3.4), Vector2(0.0, 2.3), Vector2(4.4, 3.4)]:
		if not await _until(0.7 + storms.size() * 0.25):
			return
		storms.append(_twister(_spot(spot.x, spot.y), [[0.3, 1.0, 3.2, 9.0], [0.5, 1.5, 3.6, 6.0]], 0.8))
	if not await _until(1.75):
		return
	var told: Variant = await _came_to("aim", _on_ground(_hero.global_position) if _hero != null else _spot(0, 8))
	if told == null:
		return
	var aim: Vector3 = told
	_warn_ring(aim, 1.8, 1.65)
	if not await _until(1.85):
		return
	var out: Array[float] = []
	for i in 3:
		out.append(1.85 + 1.55 + i * 0.4)
		_send_wind(storms[i], aim, (1.55 + i * 0.4) / tempo, -1.0 if i == 0 else 1.0)
	var hurt_at := -9.0
	var landed := 0
	while landed < 3:
		if landed < 3 and _time >= out[landed]:
			landed += 1
			_sfx(&"inf_blast", aim)
			if _time > hurt_at + 0.9 and _strike_ring(aim, 1.8, 26, 4.0):
				hurt_at = _time
		elif _time > hurt_at + 0.9 and _hero != null:
			for i in range(landed, 3):
				if is_instance_valid(storms[i]) and (storms[i].position - _hero.global_position).length() < WIND + BODY \
						and _strike_them(20, 4.0):
					hurt_at = _time
					break
		if not await _next():
			return


## Bareheaded and burning from here on.
func _co_tan() -> void:
	raging = true
	_boss_play("co_tan")
	if not await _until(0.7):
		_look_raging()
		return
	var cloth := _light_standard()
	_borrowed.clear()  # it burns for good
	for fire in cloth:
		_wear().create_tween().tween_property(fire, "shader_parameter/burn", 1.0, 0.8).from(0.0)
	_sfx(&"inf_burn")
	if not await _until(1.92):
		_look_raging()
		return
	Fx.flash(_stage, _on_bone("head", Vector3(0, 0.3, 0.1)), Fx.FIRE, 2.2)
	_light_head()
	if not await _until(2.33):
		_look_raging()
		return
	_throw_off()
	_look_raging()
	if not await _until(3.0):
		return
	_sfx(&"inf_challenge")
	Fx.ring(_stage, _here(), 4.0, Fx.FIRE, 0.5, 0.5)
	_camera.position += Vector3.UP * 1.5
	await _leap()


func _look_raging() -> void:
	tempo = PACE * RAGE_TEMPO
	if _worn.is_empty():
		_light_head()
	_bareheaded = true
	if not _boss_anim.mixer_applied.is_connected(_keep_bare):
		_boss_anim.mixer_applied.connect(_keep_bare)


func _light_head() -> void:
	var stage := _stage
	var glows := _glows
	_stage = _wear()
	_glows = []
	_burn_head()
	_worn = _glows
	_glows = glows
	_stage = stage


func _throw_off() -> void:
	var helm := _loose_helm()
	var from := _on_bone("helm", Vector3(0, 0.35, 0))
	var first := _spot(-4.0, 2.0) + Vector3.UP * 0.42
	helm.position = from
	var fall := _stage.create_tween()
	fall.tween_method(func(u: float) -> void:
		helm.position = from.lerp(first, u) + Vector3.UP * 2.8 * u * (1.0 - u)
		helm.rotation = Vector3(0.4, 0.3, 1.2).lerp(Vector3(3.0, 0.8, 5.6), u), 0.0, 1.0, 0.55)
	fall.tween_callback(_sfx.bind(&"inf_clank", first))


## The leap at the end of its rage, on its own.
func _nhay_bo() -> void:
	_boss_play("co_tan")
	_skip_clip_to(3.2)
	_time = 3.2
	await _leap()


## From second 3.2 of its clip: it picks the spot, leaps, brings the standard down.
func _leap() -> void:
	if not await _aim_until(3.7, 7.0):
		return
	var told: Variant = await _came_to("far", clampf(_away().length(), 4.0, 12.0))
	if told == null:
		return
	var far: float = told
	var struck := _spot(0, far)
	_warn_ring(struck, 2.4, 1.1)
	if not await _until(4.16):
		return
	push = _ahead() * (far - 4.0) / 0.62 * tempo
	_blade_trail(4.52, 4.84, 0.4, "standard", POLE_MID, POLE_TIP)
	if not await _until(4.78):
		return
	push = Vector3.ZERO
	Fx.blast(_stage, struck, 2.0)
	_crash(struck, 2.8)
	_strike_ring(struck, 2.4, 40, 6.0)
	for i in 5:
		_burning(_spot(0, 1.6 + i * 0.95), 0.9, 1.8)
	open = true
	await _until(5.8)
