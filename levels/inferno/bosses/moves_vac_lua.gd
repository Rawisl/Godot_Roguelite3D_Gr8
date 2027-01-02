extends "res://levels/inferno/bosses/boss_moves.gd"
## Vạc Lửa, the walking furnace. It draws coals and fire _drawn into its belly (nap_lo); with three of them
## in, the furnace goes off all round but behind it (no_lo). Kill or touch them on their way and it never
## does. Its wet clay sticks: a dash shakes one layer off, the third bakes the commander stiff.

const SLIME := preload("res://levels/inferno/enemies/units/fire_slime.tscn")
const FULL := 3
## How near a coal the commander has to be to put it out.
const SNUFF := 1.3
## Metres round the spot its two fists come down on.
const NEN_RADIUS := 2.6
const LAYERS := 3
const LAYER_SLOW := 0.15
const LAYER_LASTS := 5.0

var heat := 0
var layers := 0
## The _drawn on their way into it; until then their own mind rests.
var _drawn: Array = []

var _layer_left := 0.0
var _was_dodging := false
var _pips: Label3D


func options(distance: float) -> Dictionary:
	return {
		&"nen": 3.0 if distance < 3.6 else 0.0,
		&"nap_lo": 2.0,
		&"nung_dat": 2.0 if distance > 2.0 and distance < 9.0 else 0.0,
	}


func must(distance: float) -> StringName:
	return &"no_lo" if heat >= FULL and distance < 7.5 else &""


func rest_of(move: StringName) -> float:
	match move:
		&"nap_lo":
			return 9.0
		&"nung_dat":
			return 12.0
	return 0.0


func siege() -> StringName:
	return &"nen"


func close_reach() -> float:
	return 3.4


func _pack_own() -> Variant:
	return heat


func _follow_own(state: Variant, _is_first: bool) -> void:
	heat = state


func _live(delta: float) -> void:
	if _pips == null:
		_pips = Label3D.new()
		_pips.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_pips.font_size = 60
		_pips.outline_size = 14
		_pips.pixel_size = 0.008
		_pips.modulate = Color(1.0, 0.6, 0.2)
		add_child(_pips)
	_pips.global_position = _here() + Vector3.UP * 3.7
	_pips.visible = heat > 0
	_pips.text = "●".repeat(heat) + "○".repeat(FULL - heat)
	_layer_left -= delta
	if _layer_left <= 0.0:
		layers = 0
	if is_copy:
		return
	var hero: Node3D = boss._get_valid_commander()
	var dodging: bool = hero != null and hero.get(&"is_dodging") == true
	if dodging and not _was_dodging and layers > 0:
		layers -= 1
		Fx.rocks(self, hero.global_position + Vector3.UP, 8, 1.2, 0.16, hero.global_position.y)
		if not hero is CoopHeroProxy:
			hero.status.remove(StatusComponent.SLOW)
	_was_dodging = dodging


func _nen() -> void:
	_boss_play("nen")
	if not await _aim_until(0.45, 6.0):
		return
	var at := _spot(0, 2.2)
	_warn_ring(at, NEN_RADIUS, 0.61)
	if not await _until(1.06):
		return
	_crash(at, NEN_RADIUS)
	_strike_ring(at, NEN_RADIUS, 22, 4.0)
	await _until(1.9)


func _nap_lo() -> void:
	_boss_play("nap_lo")
	_sfx(&"inf_gather")
	var coals: Array[Node3D] = []
	# What went into it and what was put out, one after another: a copy does not judge that itself.
	var gone := 0
	for side: float in [-1.0, 1.0]:
		coals.append(Fx.orb(_stage, _spot(4.6 * side, 3.2) + Vector3.UP * 0.9, 0.36))
		if not is_copy and not boss.in_hazard_room:
			var slime := _call_up(SLIME, _spot(3.0 * side, 6.0))
			slime.set_physics_process(false)
			slime.play_anim(&"walk")
			_drawn.append(slime)
	while _time < 4.0:
		var delta := _step
		var mouth := _spot(0, 1.45) + Vector3.UP * 0.75
		for i in range(coals.size() - 1, -1, -1):
			var coal := coals[i]
			if _time > 0.8 + i * 0.5:
				coal.global_position = coal.global_position.move_toward(mouth, 2.1 * delta)
			if is_copy:
				continue
			if _hero != null and Vector2(coal.global_position.x - _hero.global_position.x,
					coal.global_position.z - _hero.global_position.z).length() < SNUFF:
				_came_to("coal%d" % gone, [i, true])
				gone += 1
				_put_out(coal)
				coals.remove_at(i)
			elif coal.global_position.distance_to(mouth) < 0.25:
				_came_to("coal%d" % gone, [i, false])
				gone += 1
				coal.queue_free()
				coals.remove_at(i)
				_swallow(mouth)
		while is_copy and _outcomes.has("coal%d" % gone):
			var told: Array = _outcomes["coal%d" % gone]
			gone += 1
			if told[1]:
				_put_out(coals[told[0]])
			else:
				_show_swallowed(mouth)
			if told[0] >= 0:
				if not told[1]:
					coals[told[0]].queue_free()
				coals.remove_at(told[0])
		for i in range(_drawn.size() - 1, -1, -1):
			var slime: Variant = _drawn[i]
			if not is_instance_valid(slime) or slime.is_dead:
				_drawn.remove_at(i)
				continue
			var way: Vector3 = (mouth - slime.global_position) * Vector3(1, 0, 1)
			slime.global_position += way.normalized() * minf(2.4 * delta, way.length())
			slime.rotation.y = atan2(way.x, way.z)
			if way.length() < 0.7:
				_came_to("coal%d" % gone, [-1, false])
				gone += 1
				_drawn.remove_at(i)
				slime.cull(&"EATEN")
				_swallow(mouth)
		if not await _next():
			return
	for coal in coals:
		Fx.dust(_stage, coal.global_position, 0.4, 4, Fx.SMOKE)
		coal.queue_free()
	_let_loose()
	await _until(4.8)


func cut() -> void:
	_let_loose()
	super()


func _let_loose() -> void:
	for slime: Variant in _drawn:
		if is_instance_valid(slime):
			slime.set_physics_process(true)
	_drawn.clear()


func _put_out(coal: Node3D) -> void:
	Fx.blast(_stage, coal.global_position, 0.6)
	_sfx(&"inf_orb_burst", coal.global_position)
	coal.queue_free()


func _swallow(mouth: Vector3) -> void:
	heat = mini(heat + 1, FULL)
	_show_swallowed(mouth)


func _show_swallowed(mouth: Vector3) -> void:
	Fx.flash(_stage, mouth, Fx.GOLD, 2.2)
	Fx.embers(_stage, mouth, 14, 4.0)
	_sfx(&"inf_absorb")


func _nung_dat() -> void:
	for throw in LAYERS:
		var from := _time
		_boss_play("nung_dat")
		if not await _aim_until(from + 1.2, 6.0):
			return
		var yaw := boss.rotation.y
		_warn_sector(_here(), yaw, 9.0, 40.0, 0.75)
		if not await _until(from + 1.55):
			return
		_sfx(&"inf_spore_spit")
		var reach := clampf(_away().length(), 2.0, 8.5)
		var lands: Array[Vector3] = []
		for spread: float in [-0.3, 0.0, 0.3]:
			var to := _here() + Vector3(sin(yaw + spread), 0, cos(yaw + spread)) * reach
			lands.append(to)
			var glob := _ball(_bone("hand_L"), 0.24, _flat(Color(0.5, 0.3, 0.18)))
			_lob(glob, to, 0.42, 0.9, Fx.dust.bind(_stage, to, 0.7, 6, Color(0.5, 0.32, 0.2)))
		if not await _until(from + 1.97):
			return
		for to in lands:
			if _hero != null and (_hero.global_position - to).length() < 1.25 and _strike_them(5, 0.0):
				layers += 1
				_layer_left = LAYER_LASTS
				_slow_hero(LAYER_SLOW * layers, LAYER_LASTS)
				break
		if not await _until(from + 2.75):
			return
	if not await _came_to("baked", layers >= LAYERS and _hero != null):
		return
	# Baked: it comes for them.
	layers = 0
	if not is_copy:
		_hero.apply_stun(1.5)
	Fx.embers(_stage, _hero.global_position + Vector3.UP, 20, 3.0)
	_sfx(&"inf_burn", _hero.global_position)
	_boss_play("walk")
	var from := _time
	var way := _away()
	_turn(atan2(way.x, way.z))
	push = way.normalized() * maxf(0.0, way.length() - 1.9) / 0.6
	if not await _until(from + 0.6):
		return
	push = Vector3.ZERO
	from = _time
	_boss_play("nen")
	var at := _spot(0, 2.2)
	_warn_ring(at, NEN_RADIUS, 1.06)
	if not await _until(from + 1.06):
		return
	_crash(at, NEN_RADIUS)
	_strike_ring(at, NEN_RADIUS, 35, 5.0)
	await _until(from + 1.9)


func _no_lo() -> void:
	_boss_play("no_lo")
	_sfx(&"inf_gather")
	var way := _away()
	_turn(atan2(way.x, way.z))
	_warn_sector(_here(), boss.rotation.y, 8.5, 270.0, 2.38)
	while _time < 1.75:
		way = _away()
		_turn(rotate_toward(boss.rotation.y, atan2(way.x, way.z), _step * 0.3))
		_turn_warning(_here(), boss.rotation.y)
		if not await _next():
			return
	if not await _until(2.38):
		return
	heat = 0
	var yaw := boss.rotation.y
	Fx.flash(_stage, _bone("grate"), Fx.GOLD, 5.0, 0.3)
	_sfx(&"inf_blast")
	_camera.position += Vector3.UP * 1.5
	for turn: float in [-2.1, -1.4, -0.7, 0.0, 0.7, 1.4, 2.1]:
		var out := Vector3(sin(yaw + turn), 0, cos(yaw + turn))
		for far: float in [3.0, 6.0]:
			Fx.blast(_stage, _here() + out * far, 1.1)
			_burning(_here() + out * far, 1.1, 2.6)
	_strike_sector(_here(), yaw, 8.5, 270.0, 55, 6.0)
	open = true
	for cough in 3:
		if not await _until(3.7 + cough * 0.5):
			return
		Fx.dust(_stage, _bone("head"), 0.6, 7, Fx.SMOKE)
	await _until(5.6)
