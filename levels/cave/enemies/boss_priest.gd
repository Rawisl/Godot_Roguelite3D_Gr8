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

const TIDE_REACH := 10.0
const TIDE_WARNING := 1.15
## Seconds from one half going off to the next.
const TIDE_BEAT := 1.35
const TIDE_BEATS := 3
const ICE_DAMAGE := 0.9
const ICE_SLOW := 0.45
const ICE_SLOW_SECONDS := 2.0
const FIRE_DAMAGE := 1.3
const TIDE_COOLDOWN := 9.0
const CALL_COOLDOWN := 18.0
const CALL_SECONDS := 1.4
const COCOONS := 3
const COCOON_RING := 6.5
## A cocoon's health, as a share of the boss's.
const COCOON_HP := 0.06
const WARD_TAKEN_MULT := 0.15
const FIRE := Color(0.72, 0.35, 1.0)
## The row of pillars: how many, metres apart and wide, the warning on each and the seconds
## between one going off and the next.
const ROW_MIN := 5.0
const ROW_MAX := 18.0
const ROW_PILLARS := 7
const ROW_STEP := 2.3
const ROW_RADIUS := 1.35
const ROW_WARNING := 0.75
const ROW_GAP := 0.16
const ROW_DAMAGE := 1.1
const ROW_COOLDOWN := 8.0

var cocoons: Array[Node3D] = []

var _tide_left := 3.0
var _call_left := 8.0
var _row_left := 9.0
var _row: Array[Vector3] = []
var _row_hit := false
var _aim := Vector3.FORWARD
var _ward: MeshInstance3D


func _tick_cooldowns(delta: float) -> void:
	_tide_left = maxf(0.0, _tide_left - delta)
	_row_left = maxf(0.0, _row_left - delta)
	cocoons = cocoons.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not c.is_dead)
	if cocoons.is_empty():
		_call_left = maxf(0.0, _call_left - delta)
	_show_ward(not cocoons.is_empty())


func get_taken_mult(info: DamageInfo = null) -> float:
	var mult := super(info)
	return mult if cocoons.is_empty() else mult * WARD_TAKEN_MULT


func _pick_move(cmd: Node3D, distance: float) -> StringName:
	var size := _size()
	if _call_left <= 0.0 and cocoons.is_empty():
		return CALL
	if _tide_left <= 0.0 and distance <= TIDE_REACH * size:
		return TIDE
	if distance <= SWING_REACH * size and is_in_front(cmd):
		return SWING
	if _row_left <= 0.0 and distance >= ROW_MIN * size and distance <= ROW_MAX * size:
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
			play_anim(SLAM_CLIP, SLAM_CLIP_HIT / CALL_SECONDS)
			_sound(&"downswing")
		ROW:
			play_anim(SLAM_CLIP, SLAM_CLIP_HIT / ROW_WARNING)
			_sound(&"downswing")
			_row.clear()
			_row_hit = false
			var way := _facing()
			var map := get_world_3d().navigation_map
			for i in ROW_PILLARS:
				var at := global_position + way * (2.2 + ROW_STEP * i) * _size()
				if NavigationServer3D.map_get_iteration_id(map) > 0:
					var floor := NavigationServer3D.map_get_closest_point(map, at)
					if Vector2(floor.x - at.x, floor.z - at.z).length() > ROW_RADIUS:
						break
				at.y = global_position.y
				_row.append(at)
				_warnings.append([ROW, at])
				EventBus.telegraph_started.emit(ROW, at, ROW_RADIUS * _size(), ROW_WARNING + ROW_GAP * i)


## Half beat (0, 2...) belongs to the ice head on the boss's right, the odd ones to soul fire on its
## left.
func _half(beat: int) -> Vector3:
	return _aim.rotated(Vector3.UP, -PI * 0.5 if beat % 2 == 0 else PI * 0.5)


func _warn_half(beat: int) -> void:
	_warn_arc(TIDE_ICE if beat % 2 == 0 else TIDE_FIRE, _half(beat), TIDE_REACH * _size(), 180.0, TIDE_WARNING)
	# The head that breathes it flares on its side.
	var at := global_position + _half(beat) * 0.9 + Vector3.UP * 3.2 * _size()
	Fx.flash(get_parent(), at, Fx.FROST if beat % 2 == 0 else FIRE, 2.4, TIDE_WARNING)


func _tick_move(_delta: float) -> void:
	match move:
		SWING:
			_tick_swing()
		TIDE:
			var hit_at := TIDE_WARNING + _strikes * TIDE_BEAT
			if _strikes < TIDE_BEATS and move_time >= hit_at:
				_land_half(_strikes)
				_strikes += 1
				if _strikes < TIDE_BEATS:
					_warn_half(_strikes)
			if move_time >= TIDE_WARNING + (TIDE_BEATS - 1) * TIDE_BEAT + 0.6:
				_tide_left = TIDE_COOLDOWN
				_end_move()
		ROW:
			while _strikes < _row.size() and move_time >= ROW_WARNING + ROW_GAP * _strikes:
				_land_pillar(_row[_strikes], _strikes == 0)
				_strikes += 1
			if move_time >= ROW_WARNING + ROW_GAP * ROW_PILLARS + 0.5:
				_row_left = ROW_COOLDOWN
				_end_move()
		CALL:
			if _strikes == 0 and move_time >= CALL_SECONDS:
				_strikes = 1
				_hang_cocoons()
			if move_time >= CALL_SECONDS + 0.6:
				_end_move()


## One soul-fire pillar out of the floor. The row hurts the commander once at most.
func _land_pillar(at: Vector3, first: bool) -> void:
	var holder := get_parent()
	var radius := ROW_RADIUS * _size()
	if first:
		_sound(&"impact")
	Fx.flash(holder, at + Vector3.UP * 1.2, FIRE, radius * 2.4, 0.3)
	Fx.ring(holder, at, radius * 1.1, FIRE, 0.35)
	Fx.stream(holder, at, at + Vector3.UP * 3.5, 12.0, 0.35, 18, 0.5, FIRE)
	EventBus.screen_shake_requested.emit(0.15, &"cave_enemy")
	if not _row_hit and _strike_hero(at, radius, ROW_DAMAGE, 3.0):
		_row_hit = true


func _land_half(beat: int) -> void:
	var holder := get_parent()
	var way := _half(beat)
	var ice := beat % 2 == 0
	var reach := TIDE_REACH * _size()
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
	if _strike_hero_arc(way, reach, 180.0, ICE_DAMAGE if ice else FIRE_DAMAGE, 3.0) and ice:
		var cmd := _get_valid_commander()
		if cmd != null:
			preload("res://levels/cave/enemies/cave_enemy.gd").slow_commander(cmd, ICE_SLOW, ICE_SLOW_SECONDS)


func _hang_cocoons() -> void:
	_call_left = CALL_COOLDOWN
	var map := get_world_3d().navigation_map
	for i in COCOONS:
		var turn := rotation.y + TAU * i / COCOONS + PI / COCOONS
		var at := global_position + Vector3(sin(turn), 0.0, cos(turn)) * COCOON_RING
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			at = NavigationServer3D.map_get_closest_point(map, at)
		at.y = 0.0
		var cocoon := ANCHOR.instantiate() as Enemy
		cocoon.set(&"kind", &"cocoon")
		cocoon.set(&"owner_boss", self)
		cocoon.data = ANCHOR_DATA.duplicate()
		cocoon.data.base_hp = maxi(roundi(health.max_hp * COCOON_HP), 40)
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
		_tide_left = TIDE_COOLDOWN
	elif id == CALL:
		_call_left = CALL_COOLDOWN
	elif id == ROW:
		_row_left = ROW_COOLDOWN


func _on_boss_gone() -> void:
	for cocoon in cocoons:
		if is_instance_valid(cocoon):
			cocoon.call(&"crumble")
	cocoons.clear()
	_show_ward(false)
