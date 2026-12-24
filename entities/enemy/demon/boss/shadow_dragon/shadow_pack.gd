class_name ShadowPack
extends RefCounted
## Where each false copy of the Shadow Dragon goes, so that together they close the commander in instead of running after it
## in a heap. Every copy holds a side of its own round the commander, at least so many degrees from the next and from the
## true dragon: the sides ahead of a commander that runs come first, and the copy is sent to where it can be by the time the
## commander gets there. A copy only gives up its side for one that saves enough of the way, so they do not change to and fro. One that is left behind for good slips through the ground.
## Nothing here is a collision: it only says where to walk. The numbers are in ShadowDragonData.

## Degrees between two sides it looks at, and seconds between two times on the way of the commander.
const SIDE_STEP := 30
const TIME_STEP := 0.15
## Metres a side may be moved by to lie on open ground before it counts as walled off.
const WALLED := 1.4
## Faster than this, in metres a second, the commander did not run there: it was put there.
const JUMP_SPEED := 20.0
## How fast the way the commander runs is taken in, and the seconds ahead a side is tried for open ground.
const HEED := 6.0
const TRIED_AHEAD := 0.5

var _dragon: ShadowDragon
## Copy -> degrees of its side, 0 ahead of a commander that runs (else along +Z), and the place there.
var _sides: Dictionary[ShadowDouble, int] = {}
var _goals: Dictionary[ShadowDouble, Vector3] = {}
## Copy -> degrees of its side in the world, which stay what they are when the commander turns round.
var _bearings: Dictionary[ShadowDouble, float] = {}
var _running := Vector3.ZERO
var _was_at := Vector3.INF
var _to_think := 0.0
var _frame := -1
var _to_slip := 0.0


func _init(dragon: ShadowDragon) -> void:
	_dragon = dragon


## Every copy calls it on its tick; it thinks once for all of them.
func tick(delta: float) -> void:
	if _frame == Engine.get_physics_frames():
		return
	_frame = Engine.get_physics_frames()
	var who := _dragon.hero()
	if who == null:
		return
	_heed(who, delta)
	_to_think -= delta
	if _to_think <= 0.0:
		_to_think = _dragon.own().pack_think
		_share_out(who)
	_to_slip -= delta
	for copy in _sides:
		if copy.is_under():
			continue
		_goals[copy] = _place(copy, who, _sides[copy])
		if _to_slip <= 0.0 and copy.may_slip() and _is_left_behind(copy, who):
			_to_slip = _dragon.own().slip_gap
			copy.slip()


## Takes a copy out of the pack. It has to be told before the copy is freed: a freed key can neither be erased nor
## walked past, and the others would get no place any more.
func forget(copy: ShadowDouble) -> void:
	_sides.erase(copy)
	_goals.erase(copy)
	_bearings.erase(copy)


## Where a copy is to walk to; where it stands when it has no side yet.
func goal_of(copy: ShadowDouble) -> Vector3:
	return _goals.get(copy, copy.global_position)


## Which way a copy is pushed by those too near it, the true dragon among them: 0 with room round it to about 1.
func push_on(copy: ShadowDouble) -> Vector3:
	var push := Vector3.ZERO
	var room := _dragon.own().pack_room
	for other in _others(copy):
		var off := (copy.global_position - other.global_position) * Vector3(1.0, 0.0, 1.0)
		var gap := off.length()
		if gap >= room:
			continue
		# Two on one spot part along a way that is the same every time, not back and forth.
		var way := off / gap if gap > 0.05 else Vector3.FORWARD.rotated(Vector3.UP, float(copy.get_instance_id() % 7))
		push += way * (1.0 - gap / room)
	return push.limit_length(1.0)


func is_crowded(copy: ShadowDouble) -> bool:
	return _others(copy).any(func(other: Node3D) -> bool:
		return Vector2(copy.global_position.x - other.global_position.x, copy.global_position.z - other.global_position.z).length() < _dragon.own().pack_room * 0.75)


func _others(copy: ShadowDouble) -> Array[Node3D]:
	var others: Array[Node3D] = []
	for other in _dragon.copies():
		if other != copy and not other.is_under():
			others.append(other)
	if not _dragon.sunk:
		others.append(_dragon)
	return others


func _heed(who: Node3D, delta: float) -> void:
	var at := who.global_position * Vector3(1.0, 0.0, 1.0)
	if _was_at.is_finite() and delta > 0.0:
		var step := (at - _was_at) / delta
		if step.length() > JUMP_SPEED:
			_running = Vector3.ZERO
			_to_think = 0.0
		else:
			_running = _running.lerp(step, minf(1.0, delta * HEED))
	_was_at = at


func _is_running() -> bool:
	return _running.length() >= _dragon.own().pack_heeds_speed


## Which way side 0 lies.
func _ahead() -> Vector3:
	return _running.normalized() if _is_running() else Vector3.BACK


## Degrees of side 0 in the world.
func _heading() -> float:
	return rad_to_deg(atan2(_ahead().x, _ahead().z))


func _way(side: int) -> Vector3:
	return _ahead().rotated(Vector3.UP, deg_to_rad(side))


#region Sharing out
func _share_out(who: Node3D) -> void:
	var copies := _dragon.copies()
	for copy in _sides.keys():
		if not copies.has(copy):
			forget(copy)
	if copies.is_empty():
		return
	var sides := _pick_sides(who, copies)
	var ways: Array[PackedFloat32Array] = []
	for copy in copies:
		var row := PackedFloat32Array()
		for side in sides:
			row.append(_flat(copy.global_position - _place(copy, who, side)))
		ways.append(row)
	var best := _shortest(ways)
	# As they are now, each on the picked side nearest to its own, unless two would share one.
	var kept: Array[int] = []
	for copy in copies:
		var nearest := _nearest_side(sides, _bearings[copy] - _heading()) if _bearings.has(copy) else -1
		if nearest < 0 or kept.has(nearest):
			kept.clear()
			break
		kept.append(nearest)
	var picked := best
	if kept.size() == copies.size() and _whole(ways, kept) - _whole(ways, best) < _dragon.own().pack_loyalty * copies.size():
		picked = kept
	for i in copies.size():
		_sides[copies[i]] = sides[picked[i]]
		_bearings[copies[i]] = sides[picked[i]] + _heading()


## As many sides as there are copies, open ones first, those ahead of a commander that runs before the others, each far
## enough from the rest and from the true dragon. Where walls leave too few they come closer together.
func _pick_sides(who: Node3D, copies: Array[ShadowDouble]) -> Array[int]:
	var number := copies.size()
	var wanted: Array[int] = []
	if _is_running():
		# Both ends of its way first: whoever is behind heads it off as it turns back.
		wanted.assign([0, 180])
		for k in range(1, 180 / SIDE_STEP):
			wanted.append(k * SIDE_STEP)
			wanted.append(-k * SIDE_STEP)
	else:
		# Round one that stands: shared evenly with the dragon, beginning across from it.
		var share := 360.0 / (number + 1)
		for k in number:
			wanted.append(roundi(_dragon_side(who) + share * (k + 1)))
		for k in 360 / SIDE_STEP:
			wanted.append(k * SIDE_STEP)
	var centre := who.global_position * Vector3(1.0, 0.0, 1.0) + _running * TRIED_AHEAD
	var open: Array[int] = []
	for side in wanted:
		var at := centre + _way(side) * _reach()
		if _flat(_dragon.floor_spot(at) - at) <= WALLED:
			open.append(side)
	var picked: Array[int] = []
	var apart: float = minf(_dragon.own().pack_apart_deg, 360.0 / (number + 1))
	for least: float in [apart, apart * 0.6, 0.0]:
		for side in open if least > 0.0 else wanted:
			if picked.size() == number:
				return picked
			var is_free := picked.all(func(other: int) -> bool: return _between(side, other) >= maxf(least - 0.5, 1.0))
			if is_free and (least <= 0.0 or _dragon.sunk or _between(side, _dragon_side(who)) >= least - 0.5):
				picked.append(side)
	return picked


## Degrees of the side the true dragon is on.
func _dragon_side(who: Node3D) -> float:
	var to := (_dragon.global_position - who.global_position) * Vector3(1.0, 0.0, 1.0)
	return rad_to_deg(_ahead().signed_angle_to(to, Vector3.UP)) if to.length_squared() > 0.01 else 180.0


static func _between(a: float, b: float) -> float:
	return absf(wrapf(a - b, -180.0, 180.0))


static func _nearest_side(sides: Array[int], side: float) -> int:
	var best := 0
	for i in sides.size():
		if _between(sides[i], side) < _between(sides[best], side):
			best = i
	return best


## Which side each copy takes for the least way in all: tried one after the other, there are five of them at most.
func _shortest(ways: Array[PackedFloat32Array]) -> Array[int]:
	var found := {"least": INF, "picked": [] as Array[int]}
	_try(ways, [], 0.0, found)
	return found.picked


func _try(ways: Array[PackedFloat32Array], taken: Array[int], so_far: float, found: Dictionary) -> void:
	if so_far >= found.least:
		return
	if taken.size() == ways.size():
		found.least = so_far
		found.picked = taken.duplicate()
		return
	for i in ways.size():
		if not taken.has(i):
			taken.append(i)
			_try(ways, taken, so_far + ways[taken.size() - 1][i], found)
			taken.pop_back()


static func _whole(ways: Array[PackedFloat32Array], picked: Array[int]) -> float:
	var sum := 0.0
	for i in picked.size():
		sum += ways[i][picked[i]]
	return sum
#endregion


#region Heading off
## Metres from the commander a copy stands at, a little inside the reach of its bite.
func _reach() -> float:
	return _dragon.own().attack_range * 0.88


## The place on a side of the commander, where the commander will be by the time the copy can be there. Behind it there is
## nothing to head off: those sides go with the commander.
func _place(copy: ShadowDouble, who: Node3D, side: int) -> Vector3:
	var here := who.global_position * Vector3(1.0, 0.0, 1.0)
	var off := _way(side) * _reach()
	if not _is_running():
		return _dragon.floor_spot(here + off)
	var speed := maxf(copy.pace(), 0.1)
	var seconds := 0.0
	var most := _dragon.own().pack_lead_time
	while seconds < most and _flat(here + _running * seconds + off - copy.global_position) > speed * seconds:
		seconds += TIME_STEP
	var ahead := 0.5 + 0.5 * cos(deg_to_rad(side))
	return _dragon.floor_spot(here + _running * minf(seconds, most) * ahead + off)


## The commander runs, and this copy, which should be ahead of it, cannot get there on foot any more.
func _is_left_behind(copy: ShadowDouble, who: Node3D) -> bool:
	if not _is_running() or cos(deg_to_rad(_sides[copy])) < 0.4:
		return false
	var to := (copy.global_position - who.global_position) * Vector3(1.0, 0.0, 1.0)
	if to.dot(_ahead()) > 0.0 and to.length() < _dragon.own().slip_ahead * 1.5:
		return false
	var seconds := _dragon.own().pack_lead_time
	var there := who.global_position + _running * seconds + _way(_sides[copy]) * _reach()
	return _flat(there - copy.global_position) > copy.pace() * seconds


## Where a copy that slips comes up: ahead on the way the commander runs, clear of the others.
func ahead_for(copy: ShadowDouble) -> Vector3:
	var who := _dragon.hero()
	if who == null:
		return copy.global_position
	var numbers := _dragon.own()
	var here := who.global_position * Vector3(1.0, 0.0, 1.0)
	var best := copy.global_position
	var most := -INF
	for side: int in [0, 20, -20, 40, -40]:
		# It has to be past where the commander is by the time the copy is up.
		var far := numbers.slip_ahead + _running.length() * numbers.slip_warning
		var spot := _dragon.floor_spot(here + _way(side) * far)
		var room := numbers.pack_room
		for other in _others(copy):
			room = minf(room, _flat(other.global_position - spot))
		var worth := room - absf(_flat(spot - here) - far) - absf(side) * 0.03
		if worth > most:
			most = worth
			best = spot
	return best


static func _flat(way: Vector3) -> float:
	return Vector2(way.x, way.z).length()
#endregion
