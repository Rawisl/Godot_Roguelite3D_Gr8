class_name BulwarkShow
extends RefCounted
## What shows of a Bulwark's moves besides his clip and the lean of his body, for a co-op run: the glow of the whirl,
## the axe or the stake out of his hand, the trail of a blow, the meter and the stars over his head, the ring round his
## axe. The server's boss packs it as plain values, and the copy on a player's machine puts it on.

## Seconds between two words of the server: what flies is carried on evenly over them.
const STEP := 4.0 / 60.0
## Seconds the trail of a blow is drawn in.
const TRAIL := 0.15
## Farther than this between two words it is somewhere else, not on its way there.
const JUMP := 9.0
const STRIKE_FX := preload("res://art/vfx/bulwark_strike_fx.gd")

enum Out { NONE, AXE, LOST_AXE, STAKE }

var _boss: Bulwark
var _out := Out.NONE
var _thing: Node3D
var _from := Transform3D.IDENTITY
var _to := Transform3D.IDENTITY
var _age := 0.0
var _meter: BossMeter
var _stars: Node3D
var _ring: MeshInstance3D
var _trail: STRIKE_FX
var _trail_age := 0.0
var _landing := Vector3.ZERO


func _init(boss: Bulwark) -> void:
	_boss = boss


#region Server
static func pack(boss: Bulwark) -> Array:
	var gear := boss._gear
	if gear == null:
		return []
	var out := Out.NONE
	var thing: Variant = null
	if is_instance_valid(gear._flying_axe):
		out = Out.AXE
		thing = gear._flying_axe
	elif is_instance_valid(boss._stakes._flying):
		out = Out.STAKE
		thing = boss._stakes._flying
	elif is_instance_valid(gear._lost_axe):
		out = Out.LOST_AXE
		thing = gear._lost_axe
	var place := []
	if thing != null and (thing as Node3D).is_inside_tree():
		var body := thing as Node3D
		place = [body.global_position.snappedf(0.01), body.global_rotation.snappedf(0.01), snappedf(body.global_basis.get_scale().x, 0.01)]
	return [boss.is_spinning(), out if not place.is_empty() else Out.NONE, place, boss._stakes.left - int(is_instance_valid(gear._stake_held)),
		is_instance_valid(gear._stake_held), _pack_meter(boss), _pack_stars(boss), _pack_ring(boss), _pack_trail(boss)]


static func _pack_meter(boss: Bulwark) -> Array:
	for meter: Variant in [boss._march._meter, boss._rally._meter, boss._gore._meter]:
		if is_instance_valid(meter):
			return [(meter as BossMeter).saying(), snappedf((meter as BossMeter).fill(), 0.01)]
	return []


static func _pack_stars(boss: Bulwark) -> Array:
	for stars: Variant in [boss._stakes._stars, boss._march._stars, boss._rally._stars, boss._gore._stars]:
		if is_instance_valid(stars):
			return [(stars as Node3D).position]
	return []


static func _pack_ring(boss: Bulwark) -> Array:
	var ring: Variant = boss._gore._mark
	if not is_instance_valid(ring):
		return []
	return [(ring as Node3D).global_position, (ring.material_override as StandardMaterial3D).albedo_color == BulwarkGore.MARK_LINED]


static func _pack_trail(boss: Bulwark) -> Array:
	var trail: Variant = boss._strike_fx
	if not is_instance_valid(trail) or trail.kind == STRIKE_FX.Kind.BREAK:
		return []
	var body := trail as Node3D
	return [trail.kind, body.global_position.snappedf(0.01), body.global_basis.z.normalized().snappedf(0.01),
		boss._locked_stomp_center if boss._locked_stomp_center.is_finite() else boss.get_stomp_center()]
#endregion


#region Client
func follow(state: Array) -> void:
	if state.is_empty() or _boss._gear == null:
		return
	_boss._gear.set_spin_glow(state[0])
	_follow_thing(state[1], state[2])
	_boss._gear.show_stakes(state[3])
	if state[4] != is_instance_valid(_boss._gear._stake_held):
		if state[4]:
			_boss._gear.hold_stake()
		else:
			_boss._gear.drop_stake()
	_follow_meter(state[5])
	_follow_stars(state[6])
	_follow_ring(state[7])
	_follow_trail(state[8])


func _follow_thing(out: Out, place: Array) -> void:
	if out != _out:
		_let_go()
		_out = out
		match out:
			Out.AXE:
				_boss._gear.launch_axe(_boss)
				_thing = _boss._gear._flying_axe
			Out.LOST_AXE:
				_boss._gear.take_lost_axe(_boss)
				_thing = _boss._gear._lost_axe
			Out.STAKE:
				_thing = BossLooks.piece(BossLooks.parts(&"gatebreaker").weapon_piece, BossLooks.material(&"gatebreaker", "_parts"))
				_boss.get_parent().add_child(_thing)
		if is_instance_valid(_thing) and out != Out.LOST_AXE:
			_to = _placed(place)
			_thing.global_transform = _to
	if not is_instance_valid(_thing):
		return
	_from = _thing.global_transform
	_to = _placed(place)
	_age = STEP if _from.origin.distance_to(_to.origin) > JUMP else 0.0


static func _placed(place: Array) -> Transform3D:
	return Transform3D(Basis.from_euler(place[1]).scaled(Vector3.ONE * float(place[2])), place[0])


## The axe is back in the hand, the stake is in the ground as a unit of its own. A lost axe stays the gear's.
func _let_go() -> void:
	if _out == Out.AXE:
		_boss._gear.catch_axe()
	elif _out == Out.STAKE and is_instance_valid(_thing):
		_thing.queue_free()
	_thing = null
	_out = Out.NONE


func _follow_meter(told: Array) -> void:
	if told.is_empty():
		if is_instance_valid(_meter):
			_meter.queue_free()
		_meter = null
		return
	if not is_instance_valid(_meter):
		_meter = BossMeter.open(_boss.get_parent(), _boss, BulwarkRally.METER_HEIGHT, told[0], BulwarkRally.METER_COLOR)
	if _meter.saying() != told[0]:
		_meter.say(told[0], BulwarkRally.METER_COLOR)
	_meter.set_fill(told[1])


func _follow_stars(told: Array) -> void:
	if told.is_empty():
		if is_instance_valid(_stars):
			_stars.queue_free()
		_stars = null
		return
	if not is_instance_valid(_stars):
		_stars = BulwarkStakes.daze(_boss)
	_stars.position = told[0]


func _follow_ring(told: Array) -> void:
	if told.is_empty():
		if is_instance_valid(_ring):
			_ring.queue_free()
		_ring = null
		return
	if not is_instance_valid(_ring):
		_ring = _boss._gore._ring((_boss.data as BossData).gore_axe_reach)
	_ring.global_position = told[0]
	(_ring.material_override as StandardMaterial3D).albedo_color = BulwarkGore.MARK_LINED if told[1] else BulwarkGore.MARK_IDLE


## Drawn here from start to end as soon as the server's has begun: it is over within two or three words.
func _follow_trail(told: Array) -> void:
	if told.is_empty():
		if is_instance_valid(_trail) and _trail_age >= TRAIL:
			_trail = null
		return
	if is_instance_valid(_trail):
		return
	_trail = STRIKE_FX.new()
	_boss.add_child(_trail)
	_trail.setup(told[0], told[1], told[2], _boss.data as BossData, _boss.is_enraged, _boss.scale.x)
	_landing = told[3]
	_trail_age = 0.0


func tick(delta: float) -> void:
	if is_instance_valid(_thing) and _age < STEP:
		_age += delta
		_thing.global_transform = _from.interpolate_with(_to, minf(_age / STEP, 1.0))
	if is_instance_valid(_trail) and _trail_age < TRAIL:
		_trail_age += delta
		var share := minf(_trail_age / TRAIL, 1.0)
		if _trail.kind == STRIKE_FX.Kind.SLAM:
			_trail.trace_slam(share, _landing)
		else:
			_trail.trace(share)
		if share >= 1.0:
			_trail.release_trail()


## The boss falls or goes.
func clear() -> void:
	_let_go()
	_follow_meter([])
	_follow_stars([])
	_follow_ring([])
#endregion
