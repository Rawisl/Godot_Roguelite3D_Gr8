class_name ThunderDragon
extends Node3D
## The dragon of lightning that comes with a swing of the lightning sword (DragonSwings). It flies with the sword: it comes out
## at the blade as the cut begins, chases it all the way round, and breaks up along the slash as the arm pulls the sword in. The
## way of the blade in the cut is the recorded one (SwordCut), so the body lies along the slash at any frame rate; after the
## cut it is that of the sword in the hand. The one of a last blow is bigger: as the sword goes into the ground it lunges on ahead with its
## jaws wide open, bites and is gone.
## As the swing strikes it sends out a shock wave (ThunderShock), and an enemy it sweeps past gets a column of lightning on it
## that hurts everybody round there (ThunderBolts); one dragon hurts nobody twice, however close they stand. The dragon itself
## does not hurt, push or stagger, and one whose swing is broken off before it strikes does nothing.
## What it looks and sounds like is ThunderDragonLook, the way its body lies DragonSpine.
## The numbers are WeaponData params: bolt_radius (metres round its foot a column hurts), bolt_damage_pct (its damage as a share of
## the Attack) and those of the ThunderShock.

enum Phase { GONE, CUT, LEAVE }

## Places a tick lays down for its body, so it lies round, and seconds between two places of the blade in the cut.
const STEPS := 5
const WAY_STEP := 1.0 / 240.0
## Places its lunge is made of.
const LUNGE_PLACES := 16
## Degrees round the commander between two of its places from which it went over their head and not round them.
const OVERHEAD := 60.0

@export_group("Flight")
## Share of the way to the blade it makes up each second, and metres a second it goes at the most.
@export var chase := 24.0
@export var speed := 46.0
## Metres from the hand along the blade it goes: on the bright edge of the cut.
@export var edge_at := 1.95
## Metres it keeps from the middle of the commander where the blade comes closer; once round the front it lets go of a sword
## that is pulled in closer than that.
@export var least_reach := 1.8
## Seconds it takes to break up, and metres it may be behind the blade when that starts.
@export var leave_time := 0.5
@export var leave_near := 1.0
## Metres a second it drifts on meanwhile, the way the blade went.
@export var leave_speed := 4.0
## Metres its middle keeps above the ground.
@export var least_height := 0.4
## Degrees it leans into its way.
@export var lean := 24.0
@export_group("Last blow")
## How much bigger it is, metres a second it goes at the most, and seconds it takes to break up once it has bitten.
@export var last_size := 2.1
@export var last_speed := 24.0
@export var last_leave_time := 0.3
## Metres above the ground at which it leaves the falling sword to lunge, metres from the commander it bites at, and how high.
@export var lunge_from := 1.9
@export var bite_reach := 8.0
@export var bite_height := 1.5
## Metres ahead of the sword within which it turns from the fall into the lunge.
@export var lunge_bend := 1.4
@export_group("")
## Metres beside its middle it touches an enemy.
@export var body_radius := 0.9

## The way it flew, which its body lies along.
var spine := DragonSpine.new()

var _phase := Phase.GONE
var _caster: Node3D
var _weapon: WeaponData
## The model that swings and plays its clip with player, null when nobody does.
var _fox: Node3D
var _player: AnimationPlayer
var _clip := &""
## The sword in the hand, null when there is none to be seen.
var _blade: SwordBlade
var _path: Dictionary = {}
## Clip second up to which the way of the blade is read, and where the model stood last while it swung.
var _read_to := 0.0
var _stands := Transform3D.IDENTITY
## False once the swing is over: the sword is no longer this dragon's.
var _on_sword := false
## True once its swing gave way to something else.
var _swing_gone := false
var _was_ahead := false
## The way of the blade in the world, how many metres it is to each place of it, and how many the dragon has come.
var _way := PackedVector3Array()
var _metres := PackedFloat32Array()
var _come := 0.0
var _is_last := false
var _struck := false
var _age := 0.0
var _left := 0.0
var _flight := Vector3.ZERO
## Radians a second it turns, above 0 to its left.
var _turning := 0.0
## Where it went, as seen from the commander at that moment.
var _swept := PackedVector2Array()
var _tested := 0
## Instance ids of the enemies its columns hurt.
var _hurt := {}
## Where it called its columns.
var _called: Array[Vector3] = []

@onready var _look := $Look as ThunderDragonLook
@onready var _bolts := $Bolts as ThunderBolts
@onready var _shock := $Shock as ThunderShock


func _ready() -> void:
	top_level = true
	spine.weave = 0.06
	spine.rise = 0.05
	spine.wave = 2.4
	spine.length = 12.0
	set_physics_process(false)


func is_out() -> bool:
	return _phase != Phase.GONE


## Seconds it has been out.
func age() -> float:
	return _age


## Height of the ground it is over.
func ground_y() -> float:
	return _stands.origin.y


## Comes out at the start of a cut along path (SwordCut) that caster's model fox makes with blade; player plays its clip. One
## that is still out starts over.
func follow(path: Dictionary, fox: Node3D, player: AnimationPlayer, blade: SwordBlade, is_last: bool, weapon: WeaponData, caster: Node3D) -> void:
	_fox = fox
	_player = player
	_clip = StringName(player.current_animation) if player != null else &""
	_blade = blade
	_path = path
	_read_to = float(path.t0)
	_stands = fox.global_transform
	_on_sword = true
	_swing_gone = false
	_was_ahead = false
	_caster = caster
	_weapon = weapon
	_is_last = is_last
	_struck = false
	_age = 0.0
	_turning = 0.0
	_come = 0.0
	_swept.clear()
	_tested = 0
	# A new one: the columns still on their way keep the old one's.
	_hurt = {}
	_called.clear()
	_phase = Phase.CUT
	var at := _clear_of_fox(_stands * SwordCut.edge_of(path, _read_to, edge_at))
	_way = [at]
	_metres = [0.0]
	global_position = at
	_flight = (_stands * SwordCut.edge_of(path, _read_to + WAY_STEP, edge_at) - _stands * SwordCut.edge_of(path, _read_to, edge_at)) / WAY_STEP
	spine.begin(at, _flight.normalized())
	_swept.append(_seen(at))
	_look.appear(last_size if is_last else 1.0, is_last)
	set_physics_process(true)


## Breaks up within time seconds.
func leave(time: float) -> void:
	_phase = Phase.LEAVE
	_left = time
	_look.leave(time)


## Another swing begins: the sword is no longer its own.
func let_go() -> void:
	_on_sword = false
	_swing_gone = true


## The swing it came with strikes now.
func strike() -> void:
	if _struck or not is_out():
		return
	_struck = true
	_shock.send(_caster.global_position, _weapon, _caster)


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time (scaled by TimeManager, stopped by Pause).
func tick(delta: float) -> void:
	if _phase == Phase.GONE or delta <= 0.0:
		return
	if not is_instance_valid(_caster) or not is_instance_valid(_fox):
		vanish()
		return
	_age += delta
	var before := global_position
	if _phase == Phase.LEAVE:
		_left -= delta
	_watch_blade()
	_fly(delta)
	_look.fly((global_position - before) / delta)
	if _struck:
		_touch()
	if _phase == Phase.LEAVE and _left <= 0.0:
		vanish()


## Gone at once; the columns it called still come down.
func vanish() -> void:
	_phase = Phase.GONE
	_look.vanish()
	set_physics_process(false)


## Reads on where the blade goes, as long as the swing lasts.
func _watch_blade() -> void:
	if _player != null and _player.current_animation != _clip:
		let_go()
	if not _on_sword:
		return
	_stands = _fox.global_transform
	var now := _player.current_animation_position if _player != null else float(_path.t0) + _age
	var cut_end := float(_path.t1)
	while _read_to < minf(now, cut_end):
		_read_to = minf(_read_to + WAY_STEP, minf(now, cut_end))
		var edge := SwordCut.edge_of(_path, _read_to, edge_at)
		if _is_last and edge.y < lunge_from and edge.z > 0.0:
			_lunge(_stands * edge)
			return
		_lead(_stands * edge)
		if not _on_sword:
			return
	if now < cut_end:
		return
	if _is_last or not is_instance_valid(_blade) or not _blade.is_inside_tree():
		_on_sword = false
		return
	var hand := _blade.global_position
	_lead(hand + (_blade.tip() - hand).normalized() * edge_at)


## From the falling sword straight on over the ground, the way that was struck.
func _lunge(from: Vector3) -> void:
	_on_sword = false
	_look.gape()
	var ahead := _stands.basis.z.normalized()
	var to := _stands.origin + ahead * bite_reach + Vector3.UP * bite_height
	var bend := Vector3(from.x, to.y, from.z) + ahead * lunge_bend
	for i in range(0, LUNGE_PLACES + 1):
		var share := float(i) / LUNGE_PLACES
		_lead(from.lerp(bend, share).lerp(bend.lerp(to, share), share))


## The blade is at that place of the world now.
func _lead(at: Vector3) -> void:
	if not _is_last and _on_sword:
		var seen := _stands.affine_inverse() * at
		var reach := Vector2(seen.x, seen.z).length()
		_was_ahead = _was_ahead or seen.z > reach * 0.7
		if _was_ahead and reach < least_reach:
			_on_sword = false
			return
	at = _clear_of_fox(at)
	var step := at.distance_to(_way[-1])
	if step < 0.01:
		return
	# The arm swings back.
	if _on_sword and _read_to >= float(_path.t1) and _way.size() > 1 and (at - _way[-1]).dot(_way[-1] - _way[-2]) < 0.0:
		_on_sword = false
		return
	_way.append(at)
	_metres.append(_metres[-1] + step)


## After the blade: the further it is ahead, the faster.
func _fly(delta: float) -> void:
	var fastest := last_speed if _is_last else (speed if _phase == Phase.CUT else leave_speed)
	for i in STEPS:
		var left := _metres[-1] - _come
		var step := minf(minf(left * chase, fastest) * delta / STEPS, left)
		if step <= 0.0:
			break
		_come += step
		_go_to(_place(_come), delta / STEPS)
	if _phase == Phase.CUT and _is_done():
		_on_sword = false
		if _is_last and _struck:
			_look.bite()
		leave(last_leave_time if _is_last else leave_time)
		if not _is_last and _way.size() > 1:
			_lead(_way[-1] + (_way[-1] - _way[-2]).normalized() * leave_speed * _left)


## True once it caught up with the blade after the cut, or its swing was broken off before it struck.
func _is_done() -> bool:
	if _swing_gone and not _struck:
		return true
	var is_over := not _on_sword or _read_to >= float(_path.t1)
	return is_over and _metres[-1] - _come <= leave_near


## time: the seconds it took.
func _go_to(at: Vector3, time: float) -> void:
	var way := at - global_position
	if way.length() < 0.01:
		return
	var flat := Vector3(way.x, 0.0, way.z)
	var before := Vector3(_flight.x, 0.0, _flight.z)
	var turns := before.signed_angle_to(flat, Vector3.UP) / time if not _is_last and not flat.is_zero_approx() and not before.is_zero_approx() else 0.0
	_turning = lerpf(_turning, clampf(turns, -7.0, 7.0), 0.2)
	_flight = way / time
	spine.add(at, way.normalized(), -clampf(_turning / 5.0, -1.0, 1.0) * deg_to_rad(lean))
	global_position = at
	_swept.append(_seen(at))


## A place of the blade, out of the ground and off the commander.
func _clear_of_fox(at: Vector3) -> Vector3:
	if _is_last:
		return at
	at.y = maxf(at.y, _stands.origin.y + least_height)
	var flat := Vector2(at.x - _stands.origin.x, at.z - _stands.origin.z)
	if flat.length() >= least_reach or flat.is_zero_approx():
		return at
	flat = flat.normalized() * least_reach
	return Vector3(_stands.origin.x + flat.x, at.y, _stands.origin.z + flat.y)


## So many metres along its way.
func _place(metres: float) -> Vector3:
	if _way.size() < 2:
		return _way[0]
	var i := clampi(_metres.bsearch(metres) - 1, 0, _metres.size() - 2)
	return _way[i].lerp(_way[i + 1], clampf(inverse_lerp(_metres[i], _metres[i + 1], metres), 0.0, 1.0))


#region Touch
func _seen(at: Vector3) -> Vector2:
	return Vector2(at.x - _stands.origin.x, at.z - _stands.origin.z)


## Calls a column of lightning down on whoever it has swept past and has not hurt yet.
func _touch() -> void:
	var radius := _weapon.get_param(&"bolt_radius")
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if not _is_prey(enemy) or _hurt.has(enemy.get_instance_id()):
			continue
		var at := enemy.get_flat_hit_point(_stands.origin) if enemy.is_boss() else enemy.global_position
		at.y = enemy.global_position.y
		if not _is_swept(_seen(at)):
			continue
		# One that stands well inside another's column needs none of its own.
		if _called.any(func(other: Vector3) -> bool: return other.distance_to(at) < radius * 0.8):
			continue
		_called.append(at)
		_bolts.call_down(at, radius, _caster.get_attack() * _weapon.get_param(&"bolt_damage_pct"), _caster.get_sword_dealt_mult(),
				_weapon.damage_type, _caster, _hurt)
	_tested = maxi(_swept.size() - 1, 0)


## True for a place it touched since the last look, or that lies between the commander and where it went by.
func _is_swept(at: Vector2) -> bool:
	for i in range(_tested, _swept.size() - 1):
		var a := _swept[i]
		var b := _swept[i + 1]
		if Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) <= body_radius:
			return true
		var turn := a.angle_to(b)
		if absf(turn) > deg_to_rad(OVERHEAD) or at.length() > maxf(a.length(), b.length()):
			continue
		var off := a.angle_to(at)
		if off * turn >= 0.0 and absf(off) <= absf(turn):
			return true
	return false


## enemy may be one that is gone from the field already.
func _is_prey(enemy: Variant) -> bool:
	return is_instance_valid(enemy) and not enemy.is_dead and enemy.can_be_targeted() \
			and enemy.in_hazard_room == (_caster.has_method(&"is_in_hazard_room") and _caster.call(&"is_in_hazard_room"))
#endregion
