extends "res://levels/inferno/bosses/boss_moves.gd"
## Thiết Quyền, the forge's fists. One fist is the anvil behind the commander, the other the hammer
## (de_bua); a blow from above drives them into the ground, and hurting it enough in time spares them the
## second (dong_dinh); white hot it charges (quyen_trang). Its grab (tom_thieu) has no breaking free: only
## not being there, and then it is wide open.

const Pin := preload("res://levels/inferno/enemies/pin.gd")
## Share of its whole health that makes it drop the second blow of dong_dinh.
const CUT_SHARE := 0.035

var _dealt := 0
var _pin: Node
var _held: Node3D
## A co-op player kept on the spot.
var _pinned: CoopHeroProxy


func setup(of: CharacterBody3D, skeleton: Skeleton3D) -> void:
	super(of, skeleton)
	of.health.damaged.connect(func(amount: int, _info: DamageInfo) -> void: _dealt += amount)


func options(distance: float) -> Dictionary:
	return {
		&"de_bua": 2.6 if distance < 3.8 else 0.0,
		&"dong_dinh": 2.6 if distance < 3.8 else 0.0,
		&"tom_thieu": 2.4 if distance > 2.0 and distance < 5.2 else 0.0,
		&"quyen_trang": 2.4 if distance > 3.5 and distance < 10.0 else 0.0,
	}


func rest_of(move: StringName) -> float:
	match move:
		&"tom_thieu":
			return 10.0
		&"quyen_trang":
			return 9.0
		&"dong_dinh":
			return 6.0
	return 0.0


func siege() -> StringName:
	return &"nen_thanh"


func close_reach() -> float:
	return 3.6


func cut() -> void:
	_let_go(Vector3.ZERO)
	super()


func _live(_delta: float) -> void:
	if _held != null and is_instance_valid(_held):
		_held.global_position = _on_bone("hand_R", TALON_GRIP) + Vector3.DOWN * 0.95


func _let_go(fling: Vector3) -> void:
	if is_instance_valid(_pin):
		_pin.queue_free()
	_pin = null
	if is_instance_valid(_pinned):
		_pinned.pin_down(0.0)
	_pinned = null
	if _held != null and is_instance_valid(_held):
		_held.global_position.y = _here().y
		_held.release_grab(fling)
	_held = null


## On the gate: the first blow of dong_dinh, over and over.
func _nen_thanh() -> void:
	_boss_play("dong_dinh")
	var at := _spot(-0.2, 2.9)
	_warn_ring(at, 1.4, 1.85)
	if not await _until(1.85):
		return
	_crash(at, 1.6)
	_strike_ring(at, 1.4, 20, 4.0)
	await _until(2.5)


func _de_bua() -> void:
	_boss_play("de_bua")
	if not await _aim_until(1.1, 3.0):
		return
	_warn_ring(_spot(0.35, 3.55), 1.0, 1.03)
	if not await _until(2.13):
		return
	_crash(_spot(0.4, 3.5), 1.6)
	_strike_ring(_spot(0.35, 3.55), 1.0, 14, 0.0)
	var side := boss.rotation.y + PI * 0.5
	var from := _spot(-2.8, 2.6)
	_warn_box(from, side, 3.8, 2.6, 1.4)
	if not await _until(3.53):
		return
	Fx.flash(_stage, _spot(0.1, 3.1) + Vector3.UP, Fx.GOLD, 2.6)
	Fx.embers(_stage, _spot(0.1, 3.1) + Vector3.UP, 20, 6.0)
	_sfx(&"inf_clank")
	_camera.position += Vector3.UP
	_strike_box(from, side, 3.8, 2.6, 50, 2.0)
	# The anvil hand is stuck.
	open = true
	await _until(5.3)


func _dong_dinh() -> void:
	_boss_play("dong_dinh_trung")
	if not await _aim_until(1.0, 3.0):
		return
	var at := _spot(-0.25, clampf(_away().length(), 2.2, 3.4))
	_warn_ring(at, 1.2, 0.85)
	if not await _until(1.85):
		return
	_crash(at, 1.5)
	var is_nailed: Variant = await _came_to("nailed", _strike_ring(at, 1.2, 15, 0.0) and not boss.was_parried and _hero != null)
	if is_nailed == null:
		return
	if not is_nailed:
		open = true
		await _until(2.9)
		return
	if _hero is CoopHeroProxy:
		_pinned = _hero
		_pinned.pin_down((3.86 - _time) / tempo)
	elif not is_copy:
		_pin = Pin.new()
		_pin.centre = _hero.global_position
		_hero.add_child(_pin)
	_dealt = 0
	var need := roundi((boss.max_armor_hp + boss.max_core_hp) * CUT_SHARE)
	var bar := _plate(_hero.global_position + Vector3.UP * 2.6, "")
	while not _outcomes.has("freed") if is_copy else _time < 3.5 and _dealt < need:
		var full := clampi(floori(5.0 * _dealt / need), 0, 5)
		bar.text = "●".repeat(full) + "○".repeat(5 - full)
		if not await _next():
			return
	bar.queue_free()
	if await _came_to("freed", _dealt >= need):
		_let_go(Vector3.ZERO)
		var now := maxf(_time, 3.45)
		_boss_play("dong_dinh")
		_skip_clip_to(now)
		_sfx(&"inf_crack")
		open = true
		await _wait(5.4 - now)
		return
	_warn_ring(_on_ground(_hero.global_position), 1.2, 3.86 - _time)
	if not await _until(3.86):
		return
	var under := _on_ground(_hero.global_position)
	_let_go(Vector3.ZERO)
	Fx.blast(_stage, under, 1.4)
	_crash(under, 1.6)
	_strike_ring(under, 1.2, 45, 4.0)
	await _until(5.2)


func _quyen_trang() -> void:
	for fist: Array in [["hand_L", Vector3(-0.18, -0.06, -0.02), 0.56], ["hand_R", Vector3(0.13, -0.27, 0.43), 0.5]]:
		var glow := _ball(_on_bone(fist[0], fist[1]), fist[2], CaveFx.glow_material(Color(1.0, 0.92, 0.75, 0.4)))
		_glows.append([glow, fist[0], fist[1]])
	_boss_play("quyen_trang")
	_sfx(&"inf_gather")
	if not await _aim_until(0.9, 5.0):
		return
	var yaw := boss.rotation.y
	_warn_box(_spot(0, 1.0), yaw, 9.0, 2.4, 0.75)
	if not await _until(1.52):
		return
	push = _ahead() * 6.4 / 0.62 * tempo
	_sfx(&"inf_fist_launch")
	var struck := false
	var burnt := 1.56
	while _time < 2.14:
		if _time > burnt:
			burnt += 0.1
			Fx.cracks(_stage, _spot(0, 2.0), 1.3, 2.4)
			_burning(_spot(0, 1.0), 0.8, 2.2)
		if not struck and _in_box(_here(), yaw, 3.0, 2.4):
			struck = _strike_them(55, 7.0, _ahead())
		if not await _next():
			return
	push = Vector3.ZERO
	if not await _until(2.44):
		return
	Fx.blast(_stage, _on_ground(_bone("hand_R")), 1.6)
	_crash(_on_ground(_bone("hand_R")), 1.8)
	if not await _until(3.0):
		return
	for glow: Array in _glows:
		(glow[0] as Node3D).visible = false
	open = true
	for puff in 5:
		if not await _until(3.1 + puff * 0.36):
			return
		for bone: String in ["hand_L", "hand_R"]:
			Fx.dust(_stage, _bone(bone), 0.4, 4, Color(0.82, 0.8, 0.78))
	await _until(5.1)


func _tom_thieu() -> void:
	_boss_play("tom_hut")
	_sfx(&"inf_spore_inhale")
	if not await _aim_until(0.55, 7.0):
		return
	var yaw := boss.rotation.y
	var from := _spot(0, 1.0)
	_warn_box(from, yaw, 4.0, 1.9, 0.53)
	Fx.flash(_stage, _bone("hand_R"), Fx.GOLD, 2.2)
	Fx.embers(_stage, _bone("hand_R"), 16, 3.5)
	if not await _until(1.08):
		return
	Fx.dust(_stage, _on_ground(_bone("foot_L")), 0.8, 8)
	var is_caught: bool = not is_copy and _in_box(from, yaw, 4.0, 1.9) and _hero.has_method(&"grab") and _hero.grab(self)
	if is_caught:
		_held = _hero
	if await _came_to("caught", is_caught):
		await _burn_the_held()
		return
	if not await _until(1.7):
		return
	for fist: String in ["hand_L", "hand_R"]:
		_crash(_on_ground(_bone(fist)), 1.4)
	open = true
	await _until(4.2)


func _burn_the_held() -> void:
	_boss_play("tom_thieu")
	_skip_clip_to(1.08)
	_strike_them(10, 0.0)
	if not await _until(1.95):
		return
	Fx.blast(_stage, _on_bone("hand_R", TALON_GRIP), 1.1)
	_sfx(&"inf_burn")
	var flame := Fx.rising(0.45, 46, Fx.FIRE, 0.8, 0.2)
	flame.local_coords = false
	_stage.add_child(flame)
	_glows.append([flame, "hand_R", TALON_GRIP])
	for tick in 4:
		if not await _until(2.0 + tick * 0.22):
			return
		_scorch(_hero, 6)
	if not await _until(3.2):
		return
	flame.emitting = false
	_let_go(_ahead() * 5.0)
	_sfx(&"inf_golem_fling")
	if not await _until(3.84):
		return
	if _hero != null:
		var at := _on_ground(_hero.global_position)
		Fx.cracks(_stage, at, 1.3, 2.0)
		Fx.dust(_stage, at, 1.1, 12)
		_scorch(_hero, 16)
	await _until(4.3)
