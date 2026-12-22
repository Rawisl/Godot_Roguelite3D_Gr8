extends "res://levels/cave/enemies/ice_golem.gd"
## Chu Vuc, the lord of the abyss. It slams like the golem; it shakes stalactites down from the roof
## over red circles; it whirls its broken chain over its head and lets it fly round nearly all the
## way about it; it opens the abyss under its feet, drawing the commander in before it pounds the
## floor; and at half health the floor goes dark.

const Chain := preload("res://levels/cave/enemies/chain_fx.gd")

const STALACTITE := &"abyss_stalactite"
const LASH := &"abyss_lash"
const MAW := &"abyss_maw"


var dark := false

var _drop_left := 1.0
var _lash_left := 6.0
var _maw_left := 8.0
var _pull_tick := 0.0
## Where the flail starts its sweep, as an angle on the ground, and whether it has hit.
var _sweep_from := 0.0
var _spots: Array[Vector3] = []
var _falling: Array[MeshInstance3D] = []
var _chains: Array[Chain] = []
var _gloom: MeshInstance3D

static var _abyss_data_defaults: CaveAbyssBossData

## This boss's numbers, from its data (CaveAbyssBossData). The defaults when the data is of another kind,
## as in a preview or a test.
func _abyss_data() -> CaveAbyssBossData:
	if data is CaveAbyssBossData:
		return data as CaveAbyssBossData
	if _abyss_data_defaults == null:
		_abyss_data_defaults = CaveAbyssBossData.new()
	return _abyss_data_defaults


func _tick_cooldowns(delta: float) -> void:
	super(delta)
	_drop_left = maxf(0.0, _drop_left - delta)
	_lash_left = maxf(0.0, _lash_left - delta)
	_maw_left = maxf(0.0, _maw_left - delta)
	if not dark and health.hp <= health.max_hp * 0.5:
		_darken()


func _pick_move(cmd: Node3D, distance: float) -> StringName:
	var size := _size()
	if _lash_left <= 0.0 and distance <= _abyss_data().lash_reach * size:
		return LASH
	if _maw_left <= 0.0 and distance >= _abyss_data().maw_pick_min * size and distance <= _abyss_data().maw_pick_max * size:
		return MAW
	if _drop_left <= 0.0 and distance <= _golem_data().throw_max * size:
		return STALACTITE
	if distance <= _golem_data().sweep_reach * size:
		if not is_in_front(cmd) or distance > _golem_data().slam_pick * size:
			return SWEEP
		return SWEEP if _last_close == SLAM else SLAM
	return &""


func _begin(id: StringName, target: Node3D) -> void:
	match id:
		STALACTITE:
			play_anim(&"golem/Erupt")
			_sound(&"downswing")
			_mark_drops(target)
		LASH:
			play_anim(&"golem/Sweep", Clips.SWEEP_HIT / _abyss_data().lash_warning)
			_sound(&"slash")
			_warn_arc(LASH, _facing(), _abyss_data().lash_reach * _size(), _abyss_data().lash_arc, _abyss_data().lash_warning)
			var f := _facing()
			_sweep_from = atan2(f.z, f.x) - deg_to_rad(_abyss_data().lash_arc * 0.5)
			var chain := Chain.new()
			chain.with_hook = false
			add_child(chain)
			_chains.append(chain)
		MAW:
			play_anim(&"golem/Erupt")
			_sound(&"downswing")
			_pull_tick = 0.0
			_warn_circle(MAW, global_position, _abyss_data().maw_radius * _size(), Clips.ERUPT_HITS[0])
			Fx.flash(get_parent(), global_position + Vector3.UP * 0.4, Color(0.5, 0.25, 1.0), 5.0, 0.4)
		_:
			super(id, target)


func _tick_move(delta: float) -> void:
	match move:
		STALACTITE:
			_tick_drops()
		LASH:
			_tick_lash()
		MAW:
			_tick_maw(delta)
		_:
			super(delta)


## One over the commander, the rest about it.
func _mark_drops(target: Node3D) -> void:
	_spots.clear()
	var under := target.global_position if target != null else global_position
	under.y = 0.0
	_spots.append(under)
	var count := _abyss_data().drops + (3 if dark else 0)
	var tries := 0
	while _spots.size() < count and tries < 60:
		tries += 1
		var turn := _roll_range(0.0, TAU)
		var at := under + Vector3(cos(turn), 0.0, sin(turn)) * _roll_range(_abyss_data().drop_radius * 1.5, _abyss_data().drop_spread)
		if _spots.all(func(spot: Vector3) -> bool: return spot.distance_to(at) > _abyss_data().drop_radius * 1.4):
			_spots.append(at)
	for at in _spots:
		_warn_circle(STALACTITE, at, _abyss_data().drop_radius, _abyss_data().drop_warning)


func _tick_drops() -> void:
	if _strikes == 0 and move_time >= _abyss_data().drop_warning - _abyss_data().drop_fall:
		_strikes = 1
		for at in _spots:
			var spike := MeshInstance3D.new()
			spike.mesh = Fx.spike_mesh()
			spike.material_override = Fx.ice_material()
			spike.top_level = true
			add_child(spike)
			spike.global_transform = Transform3D(Basis(Vector3.RIGHT, PI).scaled_local(Vector3(1.4, 3.4, 1.4)),
					at + Vector3.UP * 14.0)
			spike.create_tween().tween_property(spike, "global_position:y", 3.0, _abyss_data().drop_fall)
			_falling.append(spike)
	if _strikes == 1 and move_time >= _abyss_data().drop_warning:
		_strikes = 2
		_sound(&"impact")
		var holder := get_parent()
		var hurt := false
		for at in _spots:
			Fx.ring(holder, at, _abyss_data().drop_radius * 1.15, Fx.PALE, 0.35)
			Fx.cracks(holder, at, _abyss_data().drop_radius, 1.6)
			Fx.shards(holder, at + Vector3.UP * 0.5, 9, 3.0, 0.4, 0.55)
			Rubble.burst(holder, at, 4, 3.0, 0.2)
			if not hurt and _strike_hero(at, _abyss_data().drop_radius, _abyss_data().drop_damage, 5.0):
				hurt = true
		EventBus.screen_shake_requested.emit(0.55, &"cave_enemy")
		_drop_spikes()
	if move_time >= _abyss_data().drop_warning + 0.6:
		_drop_left = _abyss_data().drop_cooldown * (0.7 if dark else 1.0)
		_end_move()


## One flail: it whirls over the head, faster and faster, and at the throw it runs out to its full
## length and carries on round the same way, over the warned ground. What it passes over is hit.
func _tick_lash() -> void:
	var reach := _abyss_data().lash_reach * _size()
	var hand := _grip()
	var chain := _chains[0]
	if move_time < _abyss_data().lash_warning:
		# Angle such that the whirl, speeding up, comes round to the sweep's start at the throw.
		var left := _abyss_data().lash_warning - move_time
		var slope := (_abyss_data().whirl_speed_end - _abyss_data().whirl_speed_start) / (2.0 * _abyss_data().lash_warning)
		var angle := _sweep_from - _abyss_data().whirl_speed_end * left + slope * left * left
		chain.span(hand, hand + Vector3(cos(angle) * _abyss_data().whirl_radius, 0.8, sin(angle) * _abyss_data().whirl_radius))
		return
	var out := clampf((move_time - _abyss_data().lash_warning) / _abyss_data().lash_spin, 0.0, 1.0)
	var swept := deg_to_rad(_abyss_data().lash_arc) * out
	var length := lerpf(_abyss_data().whirl_radius, reach, clampf(out * 4.0, 0.0, 1.0))
	var angle := _sweep_from + swept
	var tip := global_position + Vector3(cos(angle), 0.0, sin(angle)) * length + Vector3.UP * 0.7
	chain.span(hand, tip)
	if _strikes == 0:
		_strikes = 1
		_sound(&"impact")
		EventBus.screen_shake_requested.emit(0.4, &"cave_enemy")
	if _strikes == 1:
		var cmd := _get_valid_commander()
		if cmd != null:
			var to := cmd.global_position - global_position
			to.y = 0.0
			var at := fposmod(atan2(to.z, to.x) - _sweep_from, TAU)
			if at <= swept and to.length() <= reach:
				_strikes = 2
				_strike_hero(global_position, reach, _abyss_data().lash_damage, _abyss_data().lash_knockback)
	if out >= 1.0 and _strikes < 3:
		_strikes = 3 if _strikes == 2 else 4
		Fx.arc(get_parent(), global_position + Vector3.UP * 0.8, rotation.y, reach, Fx.PALE, _abyss_data().lash_arc)
		Fx.ring(get_parent(), global_position, reach, Color(0.7, 0.45, 1.0), 0.45)
		EventBus.screen_shake_requested.emit(0.45, &"cave_enemy")
	if move_time >= _abyss_data().lash_warning + _abyss_data().lash_spin + 0.5:
		_lash_left = _abyss_data().lash_cooldown
		_end_move()


## The abyss opens round its feet: while it roars the commander is drawn toward it (it can still run
## out, slowly, or dodge free a moment), then it pounds the ring.
func _tick_maw(delta: float) -> void:
	var radius := _abyss_data().maw_radius * _size()
	var hit := Clips.ERUPT_HITS[0]
	if _strikes == 0:
		_pull_tick -= delta
		if _pull_tick <= 0.0:
			_pull_tick = 0.2
			Fx.ring(get_parent(), global_position, radius * (1.0 - 0.25 * move_time / hit), Color(0.5, 0.25, 1.0), 0.3)
			var cmd := _get_valid_commander()
			if cmd != null and cmd.has_method(&"apply_pull") and _flat_distance(cmd.global_position) <= _abyss_data().maw_pick_max * _size():
				cmd.apply_pull(global_position, _abyss_data().maw_pull_speed, 0.3)
		if move_time >= hit:
			_strikes = 1
			_land(global_position, radius)
			_strike_hero(global_position, radius, _abyss_data().maw_damage, _abyss_data().maw_knockback)
	if move_time >= hit + 0.9:
		_maw_left = _abyss_data().maw_cooldown * (0.75 if dark else 1.0)
		_end_move()


func _land(at: Vector3, radius: float) -> void:
	_sound(&"impact")
	var holder := get_parent()
	Fx.flash(holder, at + Vector3.UP * 0.5, Color(0.55, 0.3, 1.0), radius * 1.3, 0.25)
	Fx.cracks(holder, at, radius, 2.0)
	Fx.ring(holder, at, radius * 1.1, Color(0.7, 0.45, 1.0), 0.45)
	Fx.spikes(holder, at, radius * 0.85, 12, 1.4, 0.03)
	Rubble.burst(holder, at, 6, 3.0, 0.2)
	EventBus.screen_shake_requested.emit(0.5, &"cave_enemy")


func _drop_spikes() -> void:
	for spike in _falling:
		if is_instance_valid(spike):
			spike.queue_free()
	_falling.clear()


func _clear_move() -> void:
	super()
	_drop_spikes()
	for chain in _chains:
		if is_instance_valid(chain):
			chain.queue_free()
	_chains.clear()


func _on_cut(id: StringName) -> void:
	if id == STALACTITE:
		_drop_left = _abyss_data().drop_cooldown
	elif id == LASH:
		_lash_left = _abyss_data().lash_cooldown
	elif id == MAW:
		_maw_left = _abyss_data().maw_cooldown
	else:
		super(id)


## The light goes out of the floor; the red circles still show on it.
func _darken() -> void:
	dark = true
	Fx.flash(get_parent(), global_position + Vector3.UP * 3.0, Color(0.55, 0.3, 1.0), 7.0, 0.5)
	EventBus.screen_shake_requested.emit(0.5, &"cave_enemy")
	if in_hazard_room:
		return
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(110.0, 60.0)
	var shade := StandardMaterial3D.new()
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.albedo_color = Color(0.01, 0.0, 0.04, 0.0)
	# Under the warnings and effects.
	shade.render_priority = -2
	_gloom = MeshInstance3D.new()
	_gloom.mesh = sheet
	_gloom.material_override = shade
	_gloom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gloom.top_level = true
	add_child(_gloom)
	_gloom.global_position = Vector3(-3.0, 0.03, 0.0)
	_gloom.create_tween().tween_property(shade, "albedo_color:a", 0.5, 1.5)


func _on_boss_gone() -> void:
	if is_instance_valid(_gloom):
		_gloom.queue_free()
