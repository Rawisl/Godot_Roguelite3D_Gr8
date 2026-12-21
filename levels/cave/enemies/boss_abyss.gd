extends "res://levels/cave/enemies/ice_golem.gd"
## Chu Vuc, the lord of the abyss. It slams like the golem; it shakes stalactites down from the roof
## over red circles; its broken chains sweep nearly all the way round it; and at half health the
## floor goes dark.

const Chain := preload("res://levels/cave/enemies/chain_fx.gd")

const STALACTITE := &"abyss_stalactite"
const LASH := &"abyss_lash"

const DROPS := 6
const DROP_RADIUS := 2.1
const DROP_SPREAD := 9.0
const DROP_WARNING := 1.35
const DROP_FALL := 0.3
const DROP_DAMAGE := 1.2
const DROP_COOLDOWN := 9.0
const LASH_REACH := 7.5
const LASH_ARC := 300.0
const LASH_WARNING := 1.3
const LASH_SPIN := 0.35
const LASH_DAMAGE := 1.4
const LASH_COOLDOWN := 10.0

var dark := false

var _drop_left := 1.0
var _lash_left := 6.0
var _spots: Array[Vector3] = []
var _falling: Array[MeshInstance3D] = []
var _chains: Array[Chain] = []
var _gloom: MeshInstance3D


func _tick_cooldowns(delta: float) -> void:
	super(delta)
	_drop_left = maxf(0.0, _drop_left - delta)
	_lash_left = maxf(0.0, _lash_left - delta)
	if not dark and health.hp <= health.max_hp * 0.5:
		_darken()


func _pick_move(cmd: Node3D, distance: float) -> StringName:
	var size := _size()
	if _lash_left <= 0.0 and distance <= LASH_REACH * size:
		return LASH
	if _drop_left <= 0.0 and distance <= THROW_MAX * size:
		return STALACTITE
	if distance <= SWEEP_REACH * size:
		if not is_in_front(cmd) or distance > SLAM_PICK * size:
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
			play_anim(&"golem/Sweep", Clips.SWEEP_HIT / LASH_WARNING)
			_sound(&"slash")
			_warn_arc(LASH, _facing(), LASH_REACH * _size(), LASH_ARC, LASH_WARNING)
			for i in 2:
				var chain := Chain.new()
				add_child(chain)
				_chains.append(chain)
		_:
			super(id, target)


func _tick_move(delta: float) -> void:
	match move:
		STALACTITE:
			_tick_drops()
		LASH:
			_tick_lash()
		_:
			super(delta)


## One over the commander, the rest about it.
func _mark_drops(target: Node3D) -> void:
	_spots.clear()
	var under := target.global_position if target != null else global_position
	under.y = 0.0
	_spots.append(under)
	var count := DROPS + (3 if dark else 0)
	var tries := 0
	while _spots.size() < count and tries < 60:
		tries += 1
		var turn := randf() * TAU
		var at := under + Vector3(cos(turn), 0.0, sin(turn)) * randf_range(DROP_RADIUS * 1.5, DROP_SPREAD)
		if _spots.all(func(spot: Vector3) -> bool: return spot.distance_to(at) > DROP_RADIUS * 1.4):
			_spots.append(at)
	for at in _spots:
		_warn_circle(STALACTITE, at, DROP_RADIUS, DROP_WARNING)


func _tick_drops() -> void:
	if _strikes == 0 and move_time >= DROP_WARNING - DROP_FALL:
		_strikes = 1
		for at in _spots:
			var spike := MeshInstance3D.new()
			spike.mesh = Fx.spike_mesh()
			spike.material_override = Fx.ice_material()
			spike.top_level = true
			add_child(spike)
			spike.global_transform = Transform3D(Basis(Vector3.RIGHT, PI).scaled_local(Vector3(1.4, 3.4, 1.4)),
					at + Vector3.UP * 14.0)
			spike.create_tween().tween_property(spike, "global_position:y", 3.0, DROP_FALL)
			_falling.append(spike)
	if _strikes == 1 and move_time >= DROP_WARNING:
		_strikes = 2
		_sound(&"impact")
		var holder := get_parent()
		var hurt := false
		for at in _spots:
			Fx.ring(holder, at, DROP_RADIUS * 1.15, Fx.PALE, 0.35)
			Fx.cracks(holder, at, DROP_RADIUS, 1.6)
			Fx.shards(holder, at + Vector3.UP * 0.5, 9, 3.0, 0.4, 0.55)
			Rubble.burst(holder, at, 4, 3.0, 0.2)
			if not hurt and _strike_hero(at, DROP_RADIUS, DROP_DAMAGE, 5.0):
				hurt = true
		EventBus.screen_shake_requested.emit(0.55, &"cave_enemy")
		_drop_spikes()
	if move_time >= DROP_WARNING + 0.6:
		_drop_left = DROP_COOLDOWN * (0.7 if dark else 1.0)
		_end_move()


func _tick_lash() -> void:
	var reach := LASH_REACH * _size()
	var hand := _grip()
	if move_time < LASH_WARNING:
		for i in _chains.size():
			var back := _facing().rotated(Vector3.UP, PI - 0.3 + 0.6 * i)
			_chains[i].span(hand, global_position + back * 2.5 + Vector3.UP * 0.5)
		return
	# The two chains run out from the front to either side, to the edges of the warned ground.
	var out := clampf((move_time - LASH_WARNING) / LASH_SPIN, 0.0, 1.0)
	var turn := deg_to_rad(LASH_ARC * 0.5) * out
	for i in _chains.size():
		var way := _facing().rotated(Vector3.UP, turn if i == 0 else -turn)
		_chains[i].span(hand, global_position + way * reach + Vector3.UP * 0.7)
	if _strikes == 0:
		_strikes = 1
		_sound(&"impact")
		Fx.arc(get_parent(), global_position + Vector3.UP * 0.8, rotation.y, reach, Fx.PALE, LASH_ARC)
		Fx.ring(get_parent(), global_position, reach, Color(0.7, 0.45, 1.0), 0.45)
		EventBus.screen_shake_requested.emit(0.55, &"cave_enemy")
		_strike_hero_arc(_facing(), reach, LASH_ARC, LASH_DAMAGE, 13.0)
	if move_time >= LASH_WARNING + LASH_SPIN + 0.5:
		_lash_left = LASH_COOLDOWN
		_end_move()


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
		_drop_left = DROP_COOLDOWN
	elif id == LASH:
		_lash_left = LASH_COOLDOWN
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
