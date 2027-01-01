class_name ThunderDragon
extends Node3D
## The dragon of lightning that comes with a swing of the lightning sword (DragonSwings). It flies with the sword: it comes out
## at the blade as the cut begins, chases it all the way round, and breaks up along the slash as the arm pulls the sword in. The
## way of the blade in the cut is the recorded one (SwordCut), so the body lies along the slash at any frame rate; after the
## cut it is that of the sword in the hand. The one of a last blow is bigger: as the sword goes into the ground it lunges on ahead with its
## jaws wide open, bites and is gone. With the last blow of the greatsword it breaks out of the storm over the commander (ThunderStorm),
## winds down round them while they hang in the air, and falls with them, who are seen inside it (dive), onto the place the blade strikes,
## calls a column on everybody its shock wave reaches, and goes straight on into the ground, where it leaves a hole (ThunderHole). Two may come down together (beside): one on either
## side of them, each with a loop of its own, so they never cross; each sends out a wave from where it goes in, and the second (is_twin) brings no columns of its own.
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
## Metres of its way it remembers, for each time it is bigger than the one of a plain swing at least so many.
const SPINE_LENGTH := 12.0
const SPINE_SHARE := 6.0
## Metres it goes ahead for each metre down into the ground.
const BURROW_LEAN := 0.1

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
@export_group("Out of the sky")
## How much bigger it is, and seconds it takes to break up once it is down.
@export var dive_size := 3.7
@export var dive_leave_time := 0.6
## Metres its head is ahead of the falling commander, and metres it goes on down into the ground.
@export var dive_lead := 0.5
@export var burrow := 18.0
## Seconds before it falls it begins to roar: the blow on the ground is loud, and comes soon after.
@export var roar_ahead := 0.25
## The way it winds down round the hanging commander: metres from their middle at the widest and at its end, turns, and metres over
## their middle its head waits for the fall.
@export var coil_radius := 3.6
@export var coil_end := 1.9
@export var coil_turns := 1.05
@export var coil_height := 1.5
## Share of the fall it takes to come from there down round them.
@export_range(0.05, 1.0) var coil_leave := 0.4
## Two that come together: metres beside the commander the middle of each one's loop is, how wide and how many turns that is, and
## metres it still goes ahead in the fall.
@export var pair_out := 5.7
@export var pair_loop := 1.9
@export var pair_turns := 0.9
@export var pair_ahead := 1.4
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
## The dive: the way of the falling commander (fall of the clip, in the model's space), the place the blade strikes there, and
## the share of the way it has come; -1 for the dragon of a cut.
var _fall_way: Dictionary = {}
var _strikes_at := Vector3.ZERO
var _fallen := -1.0
var _has_roared := false
var _is_twin := false
## The way from the commander to its side when two come together, a metre long; zero for one alone.
var _beside := Vector3.ZERO
## The eye of the storm it came out of, and the clip second it did.
var _sky := Vector3.ZERO
var _called_at := 0.0
## Share of the way down round the hanging commander it has come.
var _wound := 0.0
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
@onready var _hole_mark := $Hole as ThunderHole


func _ready() -> void:
	top_level = true
	spine.weave = 0.06
	spine.rise = 0.05
	spine.wave = 2.4
	spine.length = SPINE_LENGTH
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
	_fallen = -1.0
	_is_twin = false
	spine.length = SPINE_LENGTH
	_read_to = float(path.t0)
	_stands = fox.global_transform
	_on_sword = true
	_swing_gone = false
	_was_ahead = false
	_caster = caster
	_look.holder = caster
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


## Breaks out of the sky at that place and comes down with caster, whose model fox falls along way (fall of its clip, played by
## player), onto the place strikes_at its blade strikes, which is in the fox's space.
## Of two that come together each has a side, beside, and one is the twin.
func dive(fox: Node3D, player: AnimationPlayer, way: Dictionary, strikes_at: Vector3, sky: Vector3, weapon: WeaponData, caster: Node3D, beside := Vector3.ZERO, is_twin := false) -> void:
	_fox = fox
	_player = player
	_clip = StringName(player.current_animation) if player != null else &""
	_beside = beside
	_sky = sky + beside * pair_out
	_is_twin = is_twin
	_called_at = player.current_animation_position if player != null else float(way.t0) - 0.7
	_stands = fox.global_transform
	_on_sword = false
	_swing_gone = false
	_caster = caster
	_look.holder = caster
	_weapon = weapon
	_is_last = true
	_struck = false
	_age = 0.0
	_turning = 0.0
	_come = 0.0
	_swept.clear()
	_tested = 0
	_hurt = {}
	_called.clear()
	_phase = Phase.CUT
	_strikes_at = strikes_at
	_fall_way = way
	_fallen = 0.0
	_wound = 0.0
	_has_roared = false
	var at := _out_of_sky(0.0)
	_way = [at]
	_metres = [0.0]
	_flight = Vector3.DOWN
	spine.length = SPINE_SHARE * dive_size
	spine.begin(at, (_out_of_sky(0.05) - at).normalized())
	global_position = at
	_look.appear(dive_size, false, false)
	set_physics_process(true)


## True while it comes down out of the sky, or has.
func is_diving() -> bool:
	return _fallen >= 0.0


## Its head on the way from the sky down round the hanging commander, share of that way; it ends behind them, over their shoulder.
func _out_of_sky(share: float) -> Vector3:
	if not _beside.is_zero_approx():
		return _out_of_sky_beside(share)
	var middle := _rider(0.0)
	var out := lerpf(0.4, coil_radius, sin(share * PI * 0.62)) if share < 0.8 else lerpf(lerpf(0.4, coil_radius, sin(0.8 * PI * 0.62)), coil_end, smoothstep(0.8, 1.0, share))
	var way := (-_stands.basis.z.normalized()).rotated(Vector3.UP, (1.0 - share) * coil_turns * TAU)
	var high := lerpf(_sky.y, middle.y + coil_height, 1.0 - pow(1.0 - share, 1.6))
	var axis := Vector3(_sky.x, 0.0, _sky.z).lerp(Vector3(middle.x, 0.0, middle.z), smoothstep(0.0, 0.7, share))
	return axis + way * out + Vector3.UP * high


## That of one of two: a loop of its own beside them, the mirror image of the other one's, which ends next to them.
func _out_of_sky_beside(share: float) -> Vector3:
	var middle := _rider(0.0) + _beside * pair_out
	var turn := (PI - (1.0 - share) * pair_turns * TAU) * (-1.0 if _is_twin else 1.0)
	var out := pair_loop * lerpf(0.2, 1.0, smoothstep(0.0, 0.45, share))
	var high := lerpf(_sky.y, middle.y + coil_height, 1.0 - pow(1.0 - share, 1.6))
	var axis := Vector3(_sky.x, 0.0, _sky.z).lerp(Vector3(middle.x, 0.0, middle.z), smoothstep(0.0, 0.7, share))
	return axis + _beside.rotated(Vector3.UP, turn) * out + Vector3.UP * high


## The middle of the falling commander, share of the way down.
func _rider(share := _fallen) -> Vector3:
	var places: PackedVector3Array = _fall_way.at
	var i := clampf(share, 0.0, 1.0) * (places.size() - 1)
	return _stands * places[floori(i)].lerp(places[ceili(i)], i - floorf(i))


## Its head so much of the way down: under the commander, and at the end straight down into the ground before them.
func _down_to(share: float) -> Vector3:
	if not _beside.is_zero_approx():
		return _down_beside(share)
	var at := _rider(share)
	# What it still goes ahead it goes early, so that it comes down upright.
	at = at.lerp(_hole(), 1.0 - pow(1.0 - share, 2.5))
	at.y = lerpf(_rider(share).y - dive_lead, _hole().y, pow(share, 3.0))
	return _out_of_sky(1.0).lerp(at, smoothstep(0.0, coil_leave, share))


## That of one of two: out of its loop and straight down on its own side of them.
func _down_beside(share: float) -> Vector3:
	var at := _out_of_sky(1.0).lerp(_hole(), 1.0 - pow(1.0 - share, 2.5))
	at.y = lerpf(_rider(share).y + coil_height, _hole().y, smoothstep(0.0, 1.0, share))
	return at


## The place on the ground it goes in at: between the commander and the place the blade strikes, or for one of two on its side.
func _hole() -> Vector3:
	var ground := _stands * _strikes_at
	var at := ground.lerp(_rider(1.0), 0.45)
	if not _beside.is_zero_approx():
		at = _out_of_sky(1.0) + _ahead() * pair_ahead
	return Vector3(at.x, ground.y, at.z)


## The way over the ground it goes as it begins to fall, a metre long.
func _ahead() -> Vector3:
	if _beside.is_zero_approx():
		return _stands.basis.z.normalized()
	return Vector3.UP.cross(_beside) * (1.0 if _is_twin else -1.0)


func _fall(delta: float) -> void:
	if not _struck and _player != null and _player.current_animation != _clip:
		leave(last_leave_time)
		return
	_stands = _fox.global_transform
	var now := _player.current_animation_position if _player != null else _called_at + _age
	if not _has_roared and now >= float(_fall_way.t0) - roar_ahead:
		_has_roared = true
		_look.roar(_is_twin)
	if now < float(_fall_way.t0):
		var share := clampf(inverse_lerp(_called_at, float(_fall_way.t0), now), 0.0, 1.0)
		for i in STEPS:
			_go_to(_out_of_sky(lerpf(_wound, share, (i + 1.0) / STEPS)), delta / STEPS)
		_wound = share
		return
	var before := _fallen
	_fallen = maxf(before, clampf(inverse_lerp(float(_fall_way.t0), float(_fall_way.t1), now), 0.0, 1.0))
	for i in STEPS:
		_go_to(_down_to(lerpf(before, _fallen, (i + 1.0) / STEPS)), delta / STEPS)
	_look.hold_inside(_rider())
	if _fallen < 1.0:
		return
	_burrow_from(_hole())


## On into the ground, the body after it, all through the same hole. It leans a little, so its back stays where it was.
func _burrow_from(hole: Vector3) -> void:
	_hole_mark.open(hole)
	leave(dive_leave_time)
	_way = [global_position]
	_metres = [0.0]
	_come = 0.0
	_lead(global_position + (Vector3.DOWN + _ahead() * BURROW_LEAN).normalized() * burrow)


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
	if _fallen < 0.0:
		_shock.send(_caster.global_position, _weapon, _caster)
		return
	var at := _fox.global_transform * _strikes_at
	at.y = _caster.global_position.y
	if not _beside.is_zero_approx():
		# Each of the two sends out one of its own from where it went in.
		var hole := _hole()
		_shock.send(Vector3(hole.x, at.y, hole.z), _weapon, _caster, &"twin")
	else:
		_shock.send(at, _weapon, _caster, &"heaven")
	if not _is_twin:
		_strike_all(at, _weapon.get_param(&"heaven_radius"))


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
	if _fallen >= 0.0 and _phase == Phase.CUT:
		_fall(delta)
	else:
		if _fallen < 0.0:
			_watch_blade()
		_fly(delta)
	_look.fly((global_position - before) / delta)
	if _struck and _fallen < 0.0:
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
	var fastest := burrow / dive_leave_time if _fallen >= 0.0 else last_speed if _is_last else (speed if _phase == Phase.CUT else leave_speed)
	for i in STEPS:
		var left := _metres[-1] - _come
		var step := minf(minf(left * chase, fastest) * delta / STEPS, left)
		if step <= 0.0:
			break
		_come += step
		_go_to(_place(_come), delta / STEPS)
	if _fallen < 0.0 and _phase == Phase.CUT and _is_done():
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
		if not ThunderBolts.is_prey(enemy, _caster) or _hurt.has(enemy.get_instance_id()):
			continue
		var at := _foot_of(enemy)
		if _is_swept(_seen(at)):
			_call_column(at, radius)
	_tested = maxi(_swept.size() - 1, 0)


## A column on everybody within radius of there, each as the front of the shock wave comes past it.
func _strike_all(middle: Vector3, radius: float) -> void:
	var feet: Array[Vector3] = []
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if ThunderBolts.is_prey(enemy, _caster) and sqrt(enemy.flat_hit_distance_sq(middle)) <= radius:
			feet.append(_foot_of(enemy))
	feet.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(middle) < b.distance_squared_to(middle))
	for at in feet:
		if _called.size() >= ThunderColumns.MOST:
			return
		_call_column(at, _weapon.get_param(&"bolt_radius"), _shock.arrives(at.distance_to(middle)))


func _foot_of(enemy: Enemy) -> Vector3:
	var at := enemy.get_flat_hit_point(_stands.origin) if enemy.is_boss() else enemy.global_position
	return Vector3(at.x, enemy.global_position.y, at.z)


func _call_column(at: Vector3, radius: float, wait := 0.0) -> void:
	# One that stands well inside another's column needs none of its own.
	if _called.any(func(other: Vector3) -> bool: return other.distance_to(at) < radius * 0.8):
		return
	_called.append(at)
	_bolts.call_down(at, radius, _caster.get_sword_attack(_weapon) * _weapon.get_param(&"bolt_damage_pct"), _caster.get_sword_dealt_mult(),
			_weapon.damage_type, _caster, _hurt, wait)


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
#endregion
