extends "res://levels/cave/enemies/ice_golem.gd"
## Chu Vuc, the lord of the abyss, the cave's last boss. Close in it slams and sweeps like the golem.
## Its big moves take turns, the one that has waited longest first, so a fight shows them all:
## - stalactites shaken down from the roof over red circles;
## - the anchor whirled overhead in both hands, then let fly nearly all the way about it;
## - the maw under its feet, drawing the commander in before it pounds the floor;
## - rifts fanned out along the floor from its fists;
## - a dive into the floor: it hunts from below and bursts out under the commander;
## - waves of dark, each with one opening;
## - and at half health the floor goes dark, its moves come sooner and in greater number, and it calls
##   the eclipse, which spares only the lit circles.

const Chain := preload("res://levels/cave/enemies/chain_fx.gd")

const STALACTITE := &"abyss_stalactite"
const LASH := &"abyss_lash"
const MAW := &"abyss_maw"
const RIFT := &"abyss_rift"
const DIVE := &"abyss_dive"
const WAVES := &"abyss_waves"
const ECLIPSE := &"abyss_eclipse"

const VIOLET := Color(0.5, 0.25, 1.0)
const LILAC := Color(0.7, 0.45, 1.0)
const LIGHT := Color(0.45, 0.95, 1.0)
## Metres under the floor its look goes in the dive, at size 1.
const DIVE_DEPTH := 4.4
## Metres either side of a wave's radius that it strikes.
const WAVE_HALF_DEPTH := 0.45
## The dive's parts, in order.
enum Dive {SINK, HUNT, LOCK, RISE}

var dark := false

## Seconds until each big move is ready; below zero, how long it has waited.
var _waits: Dictionary[StringName, float] = {}
var _specials := 0
var _pull_tick := 0.0
## Where the anchor starts its sweep, as an angle on the ground.
var _sweep_from := 0.0
var _spots: Array[Vector3] = []
var _falling: Array[MeshInstance3D] = []
var _chains: Array[Chain] = []
var _gloom: MeshInstance3D
## The rifts' directions, and how far along the floor they have run.
var _rifts: Array[Vector3] = []
var _rift_front := 0.0
var _dive := Dive.SINK
var _dives_left := 0
var _under := false
var _solid_layer := 0
## Each wave on its way: {node, radius, opening (angle of its middle), hit}.
var _wave_rings: Array[Dictionary] = []
## The opening of the wave about to come.
var _opening := 0.0
var _opening_due := false
## What the running move shows on the floor (the opening, the lights).
var _marks: Array[Node3D] = []

static var _abyss_data_defaults: CaveAbyssBossData

## This boss's numbers, from its data (CaveAbyssBossData). The defaults when the data is of another kind,
## as in a preview or a test.
func _abyss_data() -> CaveAbyssBossData:
	if data is CaveAbyssBossData:
		return data as CaveAbyssBossData
	if _abyss_data_defaults == null:
		_abyss_data_defaults = CaveAbyssBossData.new()
	return _abyss_data_defaults


func _ready() -> void:
	super()
	var own := _abyss_data()
	# The eclipse has no wait of its own to start with: it comes with the dark.
	_waits = {STALACTITE: own.drop_first_wait, RIFT: own.rift_first_wait, LASH: own.lash_first_wait,
			MAW: own.maw_first_wait, WAVES: own.wave_first_wait, DIVE: own.dive_first_wait, ECLIPSE: 0.0}


func _tick_cooldowns(delta: float) -> void:
	super(delta)
	for id: StringName in _waits:
		_waits[id] -= delta
	if not dark and health.hp <= health.max_hp * 0.5:
		_darken()


## The seconds a big move needs before it may come again.
func _wait_of(id: StringName) -> float:
	var own := _abyss_data()
	var wait := 0.0
	match id:
		STALACTITE:
			wait = own.drop_cooldown
		LASH:
			wait = own.lash_cooldown
		MAW:
			wait = own.maw_cooldown
		RIFT:
			wait = own.rift_cooldown
		DIVE:
			wait = own.dive_cooldown
		WAVES:
			wait = own.wave_cooldown
		ECLIPSE:
			return own.eclipse_cooldown
	return wait * (own.dark_cooldown_mult if dark else 1.0)


## Nearest and furthest a big move is made from, in metres at size 1.
func _range_of(id: StringName) -> Vector2:
	var own := _abyss_data()
	match id:
		LASH:
			return Vector2(0.0, own.lash_reach)
		MAW:
			return Vector2(own.maw_pick_min, own.maw_pick_max)
		RIFT:
			return Vector2(own.rift_min, own.rift_reach)
		DIVE:
			return Vector2(own.dive_min, own.dive_max)
		WAVES:
			return Vector2(0.0, own.wave_max)
	return Vector2(0.0, _golem_data().throw_max)


func _pick_move(cmd: Node3D, distance: float) -> StringName:
	var size := _size()
	var close := distance <= _golem_data().sweep_reach * size
	if dark and _waits[ECLIPSE] <= 0.0:
		return ECLIPSE
	if not close or _specials < _abyss_data().specials_in_row:
		var picked: StringName = &""
		for id: StringName in _waits:
			var reach := _range_of(id) * size
			if id == ECLIPSE or _waits[id] > 0.0 or distance < reach.x or distance > reach.y:
				continue
			if picked == &"" or _waits[id] < _waits[picked]:
				picked = id
		if picked != &"":
			_specials += 1
			return picked
	if not close:
		return &""
	_specials = 0
	if not is_in_front(cmd) or distance > _golem_data().slam_pick * size:
		return SWEEP
	return SWEEP if _last_close == SLAM else SLAM


## Ends the running big move and starts its wait.
func _finish() -> void:
	_waits[move] = _wait_of(move)
	_end_move()


func _begin(id: StringName, target: Node3D) -> void:
	match id:
		STALACTITE:
			play_anim(&"golem/Erupt")
			_sound(&"downswing")
			_mark_drops(target)
		LASH:
			play_anim(&"abyss/Lash", Clips.LASH_HIT / _abyss_data().lash_warning)
			_sound(&"slash")
			_warn_arc(LASH, _facing(), _abyss_data().lash_reach * _size(), _abyss_data().lash_arc, _abyss_data().lash_warning)
			var f := _facing()
			_sweep_from = atan2(f.z, f.x) - deg_to_rad(_abyss_data().lash_arc * 0.5)
			# The anchor's chain, and the length of it between the hands.
			for thrown: bool in [true, false]:
				var chain := Chain.new()
				chain.with_hook = thrown
				if thrown:
					chain.wear_anchor(LILAC)
				add_child(chain)
				_chains.append(chain)
		MAW:
			play_anim(&"golem/Erupt")
			_sound(&"downswing")
			_pull_tick = 0.0
			_warn_circle(MAW, global_position, _abyss_data().maw_radius * _size(), Clips.ERUPT_HITS[0])
			Fx.flash(get_parent(), global_position + Vector3.UP * 0.4, VIOLET, 5.0, 0.4)
		RIFT:
			play_anim(&"golem/Slam")
			_sound(&"downswing")
			_rift_front = 0.0
			_rifts.clear()
			var count := _abyss_data().rifts + (_abyss_data().dark_extra_rifts if dark else 0)
			for i in count:
				var way := _facing().rotated(Vector3.UP, deg_to_rad((i - (count - 1) * 0.5) * _abyss_data().rift_fan))
				_rifts.append(way)
				_warn_line(RIFT, way, _abyss_data().rift_reach * _size(), _abyss_data().rift_width, Clips.SLAM_HIT)
		DIVE:
			_dives_left = 1 + (_abyss_data().dark_extra_dives if dark else 0)
			_sink()
		WAVES:
			play_anim(&"abyss/Waves")
			_sound(&"downswing")
			_opening_due = false
			_mark_opening()
		ECLIPSE:
			play_anim(&"abyss/Eclipse")
			_sound(&"downswing")
			_light_circles(target)
			_warn_circle(ECLIPSE, global_position, _abyss_data().eclipse_radius, Clips.ECLIPSE_HIT)
			Fx.flash(get_parent(), global_position + Vector3.UP * 3.0, VIOLET, 8.0, 0.8)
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
		RIFT:
			_tick_rifts(delta)
		DIVE:
			_tick_dive(delta)
		WAVES:
			_tick_waves(delta)
		ECLIPSE:
			_tick_eclipse()
		_:
			super(delta)


## One over the commander, the rest about it.
func _mark_drops(target: Node3D) -> void:
	_spots.clear()
	var under := target.global_position if target != null else global_position
	under.y = 0.0
	_spots.append(under)
	var count := _abyss_data().drops + (_abyss_data().dark_extra_drops if dark else 0)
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
		_finish()


## The anchor whirls over its head, faster and faster, while the body winds back against it; at the
## throw it runs out to its full length and the whole body swings it round over the warned ground.
## What it passes over is hit.
func _tick_lash() -> void:
	var reach := _abyss_data().lash_reach * _size()
	var arc := deg_to_rad(_abyss_data().lash_arc)
	var warning := _abyss_data().lash_warning
	var model := get_node(^"Model") as Node3D
	if move_time < warning:
		model.rotation.y = arc * 0.5 * smoothstep(warning * 0.2, warning, move_time)
		# Angle such that the whirl, speeding up, comes round to the sweep's start at the throw.
		var left := warning - move_time
		var slope := (_abyss_data().whirl_speed_end - _abyss_data().whirl_speed_start) / (2.0 * warning)
		var angle := _sweep_from - _abyss_data().whirl_speed_end * left + slope * left * left
		_span_chain(func(hand: Vector3) -> Vector3:
			return hand + Vector3(cos(angle) * _abyss_data().whirl_radius, 0.8, sin(angle) * _abyss_data().whirl_radius))
		return
	var out := clampf((move_time - warning) / _abyss_data().lash_spin, 0.0, 1.0)
	var swept := arc * out
	model.rotation.y = arc * 0.5 - swept
	# The anchor's flukes, not the last link, reach the edge of the warned ground.
	var length := lerpf(_abyss_data().whirl_radius, reach - Chain.ANCHOR_LENGTH, clampf(out * 4.0, 0.0, 1.0))
	var way := _sweep_from + swept
	var tip := global_position + Vector3(cos(way), 0.0, sin(way)) * length + Vector3.UP * 0.7
	_span_chain(func(_hand: Vector3) -> Vector3: return tip)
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
		Fx.ring(get_parent(), global_position, reach, LILAC, 0.45)
		EventBus.screen_shake_requested.emit(0.45, &"cave_enemy")
	if move_time >= warning + _abyss_data().lash_spin + 0.6:
		_keep_turn()
		_finish()


## Runs the chain from the right hand to the left and on to where end puts its far end.
func _span_chain(end: Callable) -> void:
	var look := get_node_or_null(^"Model/Look")
	var hands: Array[Vector3] = [_grip(), _grip()]
	if look != null and look.has_method(&"hand_positions"):
		hands = look.call(&"hand_positions")
	_chains[0].span(hands[0], end.call(hands[0]))
	_chains[1].span(hands[1], hands[0])


## The abyss opens round its feet: while it roars the commander is drawn toward it (it can still run
## out, slowly, or dodge free a moment), then it pounds the ring.
func _tick_maw(delta: float) -> void:
	var radius := _abyss_data().maw_radius * _size()
	var hit := Clips.ERUPT_HITS[0]
	if _strikes == 0:
		_pull_tick -= delta
		if _pull_tick <= 0.0:
			_pull_tick = 0.2
			Fx.ring(get_parent(), global_position, radius * (1.0 - 0.25 * move_time / hit), VIOLET, 0.3)
			var cmd := _get_valid_commander()
			if cmd != null and cmd.has_method(&"apply_pull") and _flat_distance(cmd.global_position) <= _abyss_data().maw_pick_max * _size():
				cmd.apply_pull(global_position, _abyss_data().maw_pull_speed, 0.3)
		if move_time >= hit:
			_strikes = 1
			_land(global_position, radius)
			_strike_hero(global_position, radius, _abyss_data().maw_damage, _abyss_data().maw_knockback)
	if move_time >= hit + 0.9:
		_finish()


## The cracks run out from its fists, breaking the floor open as they go.
func _tick_rifts(delta: float) -> void:
	if move_time < Clips.SLAM_HIT:
		return
	var reach := _abyss_data().rift_reach * _size()
	var holder := get_parent()
	if _strikes == 0:
		_strikes = 1
		_sound(&"impact")
		Fx.flash(holder, _ahead(1.8 * _size()) + Vector3.UP * 0.5, VIOLET, 5.0, 0.25)
		EventBus.screen_shake_requested.emit(0.5, &"cave_enemy")
	if _rift_front < reach:
		var before := _rift_front
		_rift_front = minf(reach, _rift_front + reach / maxf(_abyss_data().rift_seconds, 0.01) * delta)
		const STEP := 1.9
		for i in range(floori(before / STEP), floori(_rift_front / STEP)):
			for way in _rifts:
				var at := global_position + way * STEP * (i + 1)
				Fx.spikes(holder, at, 0.35, 2, 1.7, 0.0, 0.3)
				Fx.cracks(holder, at, 1.3, 1.1)
		var cmd := _get_valid_commander()
		if _strikes == 1 and cmd != null:
			var to := cmd.global_position - global_position
			to.y = 0.0
			for way in _rifts:
				var ahead := to.dot(way)
				if ahead < before - 0.5 or ahead > _rift_front \
						or (to - way * ahead).length() > _abyss_data().rift_width * 0.5 + 0.25:
					continue
				if _strike_hero(cmd.global_position, 0.5, _abyss_data().rift_damage, _abyss_data().rift_knockback, way):
					_strikes = 2
				break
	if move_time >= Clips.SLAM_HIT + _abyss_data().rift_seconds + 0.6:
		_finish()


func _sink() -> void:
	_dive = Dive.SINK
	move_time = 0.0
	play_anim(&"abyss/Dive")
	_sound(&"downswing")
	Fx.cracks(get_parent(), global_position, 2.6 * _size(), 1.4)
	Fx.ring(get_parent(), global_position, 3.0 * _size(), VIOLET, 0.5)


## Down into the floor, after the commander, still under the warned ring, and out.
func _tick_dive(delta: float) -> void:
	var model := get_node(^"Model") as Node3D
	var depth := DIVE_DEPTH
	var radius := _abyss_data().dive_radius * _size()
	match _dive:
		Dive.SINK:
			var down := clampf((move_time - Clips.DIVE_LENGTH * 0.5) / (Clips.DIVE_LENGTH * 0.5), 0.0, 1.0)
			model.position.y = -depth * down * down
			if move_time >= Clips.DIVE_LENGTH:
				_go_under()
				_dive = Dive.HUNT
				move_time = 0.0
				_pull_tick = 0.0
		Dive.HUNT:
			var cmd := _get_valid_commander()
			if cmd != null:
				var to := _floor_spot(cmd.global_position, global_position.y)
				global_position = global_position.move_toward(to, _abyss_data().dive_speed * delta)
			_pull_tick -= delta
			if _pull_tick <= 0.0:
				_pull_tick = 0.16
				Fx.ring(get_parent(), global_position, 1.8 * _size(), VIOLET, 0.35)
				Fx.cracks(get_parent(), global_position, 1.3 * _size(), 0.7)
			if move_time >= _abyss_data().dive_hunt:
				_dive = Dive.LOCK
				move_time = 0.0
				# The hunt may run out over ground that is no floor.
				global_position = _floor_spot(global_position, global_position.y)
				_spot = global_position
				_warn_circle(DIVE, _spot, radius, _abyss_data().dive_warning)
				EventBus.screen_shake_requested.emit(0.25, &"cave_enemy")
		Dive.LOCK:
			if move_time >= _abyss_data().dive_warning:
				_dive = Dive.RISE
				move_time = 0.0
				_come_up()
				play_anim(&"abyss/Rise")
				_land(_spot, radius)
				Fx.spikes(get_parent(), _spot, radius * 0.55, 8, 2.6, 0.0)
				_strike_hero(_spot, radius, _abyss_data().dive_damage, _abyss_data().dive_knockback)
		Dive.RISE:
			# Out of the floor, off it, and back down on its feet.
			var up := clampf(move_time / 0.2, 0.0, 1.0)
			var hop := clampf((move_time - 0.2) / 0.36, 0.0, 1.0)
			model.position.y = -depth * (1.0 - up) if up < 1.0 else 4.0 * 0.9 * hop * (1.0 - hop)
			var cmd := _get_valid_commander()
			if cmd != null and hop >= 1.0:
				current_target = cmd
				_turn_toward_target(delta)
			if move_time < Clips.RISE_LENGTH:
				return
			_dives_left -= 1
			if _dives_left > 0 and cmd != null:
				_sink()
			else:
				_finish()


func _go_under() -> void:
	# Twice over, the layer kept for coming up would be the empty one.
	if _under:
		return
	_under = true
	(get_node(^"Model") as Node3D).visible = false
	_solid_layer = collision_layer
	collision_layer = 0
	for shape in _hurt_shapes:
		shape.set_deferred(&"disabled", true)


func _come_up() -> void:
	if not _under:
		return
	_under = false
	(get_node(^"Model") as Node3D).visible = true
	collision_layer = _solid_layer
	for shape in _hurt_shapes:
		shape.set_deferred(&"disabled", false)


## Under the floor nothing can aim at it or hurt it.
func can_be_targeted() -> bool:
	return not _under and super()


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	return 0 if _under else super(damage_input, p_damage_type)


func _wave_count() -> int:
	return mini(_abyss_data().waves + (_abyss_data().dark_extra_waves if dark else 0), Clips.WAVE_HITS.size())


## Shows where the next wave opens: off to one side of the commander, near enough to reach.
func _mark_opening() -> void:
	_drop_marks()
	var cmd := _get_valid_commander()
	var to := cmd.global_position - global_position if cmd != null else _facing()
	var side := -1.0 if _ai_roll() < 0.5 else 1.0
	_opening = atan2(to.z, to.x) + side * deg_to_rad(_roll_range(45.0, 80.0))
	var half := deg_to_rad(_abyss_data().wave_opening) * 0.5
	var lit := MeshInstance3D.new()
	lit.mesh = Fx._band(_opening - half, _opening + half, 0.2, 1.0, false)
	lit.material_override = Fx.glow_material(Color(LIGHT, 0.35))
	_add_mark(lit, global_position + Vector3.UP * 0.12)
	lit.scale = Vector3.ONE * _abyss_data().wave_reach


func _tick_waves(delta: float) -> void:
	var count := _wave_count()
	if count <= 0:
		_finish()
		return
	if _strikes < count and move_time >= Clips.WAVE_HITS[_strikes]:
		# The last one has not reached a commander this far out: the light moves on all the same.
		if _opening_due:
			_mark_opening()
		_strikes += 1
		_sound(&"impact")
		Fx.flash(get_parent(), global_position + Vector3.UP * 0.5, VIOLET, 5.0, 0.25)
		Fx.cracks(get_parent(), global_position, 3.0 * _size(), 1.4)
		EventBus.screen_shake_requested.emit(0.45, &"cave_enemy")
		_send_wave()
		_opening_due = true
	_run_waves(delta)
	# The light stays with its own wave until that has gone by, then moves to the next one's opening.
	if _opening_due and _wave_gone_by():
		_opening_due = false
		if _strikes < count:
			_mark_opening()
		else:
			_drop_marks()
	if _strikes >= count and _wave_rings.is_empty() and move_time >= Clips.WAVE_HITS[count - 1] + 1.0:
		_finish()


## True once the last wave sent is past the commander, or has run out.
func _wave_gone_by() -> bool:
	var cmd := _get_valid_commander()
	return cmd == null or _wave_rings.is_empty() \
			or _wave_rings.back().radius > _flat_distance(cmd.global_position) + WAVE_HALF_DEPTH


func _send_wave() -> void:
	var half := deg_to_rad(_abyss_data().wave_opening) * 0.5
	var wall := MeshInstance3D.new()
	wall.mesh = Fx.curtain(_opening + half, _opening + TAU - half)
	wall.material_override = Fx.glow_material(LILAC)
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.top_level = true
	add_child(wall)
	wall.global_position = global_position + Vector3.UP * 0.05
	_wave_rings.append({"node": wall, "radius": 1.2, "opening": _opening, "hit": false})


func _run_waves(delta: float) -> void:
	var cmd := _get_valid_commander()
	for wave: Dictionary in _wave_rings:
		wave.radius += _abyss_data().wave_speed * delta
		var fade := clampf((_abyss_data().wave_reach - wave.radius) / 2.5, 0.0, 1.0)
		(wave.node as Node3D).scale = Vector3(wave.radius, 0.4 + 1.5 * fade, wave.radius)
		if wave.hit or cmd == null:
			continue
		var to := cmd.global_position - global_position
		to.y = 0.0
		if absf(to.length() - wave.radius) > WAVE_HALF_DEPTH:
			continue
		if absf(angle_difference(atan2(to.z, to.x), wave.opening)) <= deg_to_rad(_abyss_data().wave_opening) * 0.5:
			continue
		if _strike_hero(global_position, wave.radius + 1.0, _abyss_data().wave_damage, _abyss_data().wave_knockback):
			wave.hit = true
	for wave: Dictionary in _wave_rings.filter(func(w: Dictionary) -> bool: return w.radius >= _abyss_data().wave_reach):
		(wave.node as Node3D).queue_free()
		_wave_rings.erase(wave)


## The circles the eclipse spares: one the commander can run to, the rest spread about the boss.
func _light_circles(target: Node3D) -> void:
	_spots.clear()
	var floor_y := global_position.y if in_hazard_room else 0.0
	var from := target.global_position if target != null else global_position
	var within := _abyss_data().eclipse_radius - _abyss_data().eclipse_light_radius
	var tries := 0
	while _spots.size() < _abyss_data().eclipse_lights and tries < 60:
		tries += 1
		var turn := _roll_range(0.0, TAU)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var at := from + out * _abyss_data().eclipse_nearest if _spots.is_empty() \
				else global_position + out * _roll_range(4.0, within)
		at = _floor_spot(at, floor_y)
		if tries < 40 and (_flat_distance(at) > within or _flat_distance(at) < 3.0):
			continue
		if _spots.all(func(spot: Vector3) -> bool: return spot.distance_to(at) > _abyss_data().eclipse_light_radius * 2.2):
			_spots.append(at)
	for at in _spots:
		var radius := _abyss_data().eclipse_light_radius
		var disc := MeshInstance3D.new()
		disc.mesh = Fx._band(0.0, TAU, 0.0, 1.0, false)
		disc.material_override = Fx.glow_material(Color(LIGHT, 0.9))
		_add_mark(disc, at + Vector3.UP * 0.14)
		disc.scale = Vector3.ONE * radius
		var shaft := MeshInstance3D.new()
		shaft.mesh = Fx.curtain(0.0, TAU)
		shaft.material_override = Fx.glow_material(Color(LIGHT, 0.6))
		_add_mark(shaft, at + Vector3.UP * 0.1)
		shaft.scale = Vector3(radius, 3.2, radius)


func _tick_eclipse() -> void:
	if _strikes == 0 and move_time >= Clips.ECLIPSE_HIT:
		_strikes = 1
		_sound(&"impact")
		var holder := get_parent()
		var reach := _abyss_data().eclipse_radius
		Fx.flash(holder, global_position + Vector3.UP * 1.0, LILAC, 14.0, 0.4)
		for share: float in [0.35, 0.65, 1.0]:
			Fx.ring(holder, global_position, reach * share, LILAC, 0.35 + share * 0.3)
		Fx.cracks(holder, global_position, reach * 0.7, 2.0)
		EventBus.screen_shake_requested.emit(0.8, &"cave_enemy")
		var cmd := _get_valid_commander()
		if cmd != null and not _is_lit(cmd.global_position):
			_strike_hero(global_position, reach, _abyss_data().eclipse_damage, _abyss_data().eclipse_knockback)
		_drop_marks()
	if move_time >= Clips.ECLIPSE_LENGTH:
		_finish()


func _is_lit(at: Vector3) -> bool:
	return _spots.any(func(spot: Vector3) -> bool:
		return Vector2(at.x - spot.x, at.z - spot.z).length() <= _abyss_data().eclipse_light_radius + 0.2)


func _add_mark(mark: MeshInstance3D, at: Vector3) -> void:
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.top_level = true
	# Over the red warnings and the dark floor.
	(mark.material_override as StandardMaterial3D).render_priority = 3
	add_child(mark)
	mark.global_position = at
	_marks.append(mark)


func _drop_marks() -> void:
	for mark in _marks:
		if is_instance_valid(mark):
			mark.queue_free()
	_marks.clear()


func _land(at: Vector3, radius: float) -> void:
	_sound(&"impact")
	var holder := get_parent()
	Fx.flash(holder, at + Vector3.UP * 0.5, Color(0.55, 0.3, 1.0), radius * 1.3, 0.25)
	Fx.cracks(holder, at, radius, 2.0)
	Fx.ring(holder, at, radius * 1.1, LILAC, 0.45)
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
	_drop_marks()
	for wave: Dictionary in _wave_rings:
		if is_instance_valid(wave.node):
			(wave.node as Node3D).queue_free()
	_wave_rings.clear()
	_come_up()


func _on_cut(id: StringName) -> void:
	if _waits.has(id):
		_waits[id] = _wait_of(id)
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
