extends "res://levels/cave/enemies/two_head_boss.gd"
## Chu Te, the high priest. Its scythe reaps a wide arc. It calls the tide: the ice head and the
## soul-fire head take turns at one half of the ground round it, so cross to the other side on the
## beat. It hangs cocoons about it and is warded while any of them stands. At a commander that keeps
## away it sends a row of soul-fire pillars running along the ground: step off the row.

const ANCHOR := preload("res://levels/cave/enemies/cave_anchor.tscn")
const ANCHOR_DATA := preload("res://levels/cave/enemies/anchor_data.tres")

const TIDE_ICE := &"priest_ice"
const TIDE_FIRE := &"priest_fire"
const TIDE := &"priest_tide"
const CALL := &"priest_call"
const ROW := &"priest_row"

const FIRE := Color(0.72, 0.35, 1.0)

var cocoons: Array[Node3D] = []

var _tide_left := 3.0
var _call_left := 8.0
var _row_left := 9.0
var _row: Array[Vector3] = []
var _row_hit := false
var _aim := Vector3.FORWARD
var _ward: MeshInstance3D

static var _priest_data_defaults: CavePriestBossData

## This boss's numbers, from its data (CavePriestBossData). The defaults when the data is of another kind,
## as in a preview or a test.
func _priest_data() -> CavePriestBossData:
	if data is CavePriestBossData:
		return data as CavePriestBossData
	if _priest_data_defaults == null:
		_priest_data_defaults = CavePriestBossData.new()
	return _priest_data_defaults


func _tick_cooldowns(delta: float) -> void:
	_tide_left = maxf(0.0, _tide_left - delta)
	_row_left = maxf(0.0, _row_left - delta)
	cocoons = cocoons.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not c.is_dead)
	if cocoons.is_empty():
		_call_left = maxf(0.0, _call_left - delta)
	_show_ward(not cocoons.is_empty())


func get_taken_mult(info: DamageInfo = null) -> float:
	var mult := super(info)
	return mult if cocoons.is_empty() else mult * _priest_data().ward_taken_mult


func _pick_move(cmd: Node3D, distance: float) -> StringName:
	var size := _size()
	# What hatches from a cocoon would be wild.
	if _call_left <= 0.0 and cocoons.is_empty() and not is_ally:
		return CALL
	if _tide_left <= 0.0 and distance <= _priest_data().tide_reach * size:
		return TIDE
	if distance <= _two_head_data().swing_reach * size and is_in_front(cmd):
		return SWING
	if _row_left <= 0.0 and distance >= _priest_data().row_min * size and distance <= _priest_data().row_max * size:
		return ROW
	return &""


func _begin(id: StringName, _target: Node3D) -> void:
	match id:
		SWING:
			_swing_color = FIRE
			_begin_swing()
		TIDE:
			_aim = _facing()
			play_anim(&"general/Idle_B", 1.4)
			_sound(&"downswing")
			_warn_half(0)
		CALL:
			play_anim(SLAM_CLIP, SLAM_CLIP_HIT / _priest_data().call_seconds)
			_sound(&"downswing")
		ROW:
			play_anim(SLAM_CLIP, SLAM_CLIP_HIT / _priest_data().row_warning)
			_sound(&"downswing")
			_row.clear()
			_row_hit = false
			var way := _facing()
			for i in _priest_data().row_pillars:
				var at := global_position + way * (2.2 + _priest_data().row_step * i) * _size()
				if not _on_floor(at, _priest_data().row_radius):
					break
				at.y = global_position.y
				_row.append(at)
				_warnings.append([ROW, at])
				send_area_warning(ROW, at, _priest_data().row_radius * _size(), _priest_data().row_warning + _priest_data().row_gap * i)


## Half beat (0, 2...) belongs to the ice head on the boss's right, the odd ones to soul fire on its
## left.
func _half(beat: int) -> Vector3:
	return _aim.rotated(Vector3.UP, -PI * 0.5 if beat % 2 == 0 else PI * 0.5)


func _warn_half(beat: int) -> void:
	_warn_arc(TIDE_ICE if beat % 2 == 0 else TIDE_FIRE, _half(beat), _priest_data().tide_reach * _size(), 180.0, _priest_data().tide_warning)
	# The head that breathes it flares on its side.
	var at := global_position + _half(beat) * 0.9 + Vector3.UP * 3.2 * _size()
	Fx.flash(get_parent(), at, Fx.FROST if beat % 2 == 0 else FIRE, 2.4, _priest_data().tide_warning)


func _tick_move(_delta: float) -> void:
	match move:
		SWING:
			_tick_swing()
		TIDE:
			var hit_at := _priest_data().tide_warning + _strikes * _priest_data().tide_beat
			if _strikes < _priest_data().tide_beats and move_time >= hit_at:
				_land_half(_strikes)
				_strikes += 1
				if _strikes < _priest_data().tide_beats:
					_warn_half(_strikes)
			if move_time >= _priest_data().tide_warning + (_priest_data().tide_beats - 1) * _priest_data().tide_beat + 0.6:
				_tide_left = _priest_data().tide_cooldown
				_end_move()
		ROW:
			while _strikes < _row.size() and move_time >= _priest_data().row_warning + _priest_data().row_gap * _strikes:
				_land_pillar(_row[_strikes], _strikes == 0)
				_strikes += 1
			if move_time >= _priest_data().row_warning + _priest_data().row_gap * _priest_data().row_pillars + 0.5:
				_row_left = _priest_data().row_cooldown
				_end_move()
		CALL:
			if _strikes == 0 and move_time >= _priest_data().call_seconds:
				_strikes = 1
				_hang_cocoons()
			if move_time >= _priest_data().call_seconds + 0.6:
				_end_move()


## One soul-fire pillar out of the floor. The row hurts the commander once at most.
func _land_pillar(at: Vector3, first: bool) -> void:
	var holder := get_parent()
	var radius := _priest_data().row_radius * _size()
	if first:
		_sound(&"impact")
	Fx.flash(holder, at + Vector3.UP * 1.2, FIRE, radius * 2.4, 0.3)
	Fx.ring(holder, at, radius * 1.1, FIRE, 0.35)
	Fx.stream(holder, at, at + Vector3.UP * 3.5, 12.0, 0.35, 18, 0.5, FIRE)
	EventBus.screen_shake_requested.emit(0.15, &"cave_enemy")
	if not _row_hit and _strike_hero(at, radius, _priest_data().row_damage, 3.0):
		_row_hit = true


func _land_half(beat: int) -> void:
	var holder := get_parent()
	var way := _half(beat)
	var ice := beat % 2 == 0
	var reach := _priest_data().tide_reach * _size()
	_sound(&"impact")
	for i in 9:
		var turn := -PI * 0.42 + PI * 0.84 * i / 8.0
		var at := global_position + way.rotated(Vector3.UP, turn) * reach * (0.45 if i % 2 == 0 else 0.78)
		if ice:
			Fx.spikes(holder, at, 0.8, 4, 1.3, 0.02 * i)
		else:
			Fx.cloud(holder, at + Vector3.UP * 0.6, 0.9, 8, 1.1, FIRE)
			Fx.flash(holder, at + Vector3.UP * 0.4, FIRE, 2.0, 0.3)
	Fx.arc(holder, global_position + Vector3.UP * 0.6, atan2(way.x, way.z), reach, Fx.FROST if ice else FIRE, 180.0)
	EventBus.screen_shake_requested.emit(0.35, &"cave_enemy")
	if _strike_hero_arc(way, reach, 180.0, _priest_data().ice_damage if ice else _priest_data().fire_damage, 3.0) and ice and not was_parried:
		var cmd := _get_valid_commander()
		if cmd != null:
			preload("res://levels/cave/enemies/cave_enemy.gd").slow_commander(cmd, _priest_data().ice_slow, _priest_data().ice_slow_seconds)


func _hang_cocoons() -> void:
	_call_left = _priest_data().call_cooldown
	for i in _priest_data().cocoons:
		var turn := rotation.y + TAU * i / _priest_data().cocoons + PI / _priest_data().cocoons
		var at := _floor_spot(global_position + Vector3(sin(turn), 0.0, cos(turn)) * _priest_data().cocoon_ring,
				global_position.y if in_hazard_room else 0.0)
		var cocoon := ANCHOR.instantiate() as Enemy
		cocoon.set(&"kind", &"cocoon")
		cocoon.set(&"owner_boss", self)
		cocoon.data = ANCHOR_DATA.duplicate()
		cocoon.data.base_hp = maxi(roundi(health.max_hp * _priest_data().cocoon_hp), 40)
		cocoon.in_hazard_room = in_hazard_room
		get_parent().add_child(cocoon)
		cocoon.global_position = at
		cocoons.append(cocoon)
		Fx.ring(get_parent(), at, 1.6, Color(0.9, 0.3, 0.8), 0.5)


func _show_ward(on: bool) -> void:
	if _ward == null:
		if not on:
			return
		var shell := SphereMesh.new()
		shell.radius = 2.3
		shell.height = 4.6
		shell.radial_segments = 16
		shell.rings = 8
		_ward = MeshInstance3D.new()
		_ward.mesh = shell
		_ward.material_override = Fx.glow_material(Color(0.7, 0.3, 1.0, 0.22))
		_ward.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ward.position.y = 1.8
		add_child(_ward)
	_ward.visible = on and not is_dead


func _on_cut(id: StringName) -> void:
	if id == TIDE:
		_tide_left = _priest_data().tide_cooldown
	elif id == CALL:
		_call_left = _priest_data().call_cooldown
	elif id == ROW:
		_row_left = _priest_data().row_cooldown


func _on_boss_gone() -> void:
	for cocoon in cocoons:
		if is_instance_valid(cocoon):
			cocoon.call(&"crumble")
	cocoons.clear()
	_show_ward(false)
