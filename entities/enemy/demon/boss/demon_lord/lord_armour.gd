class_name LordArmour
extends RefCounted
## The first stage of the Demon Lord. Plain blows do little to its armour, and the less the more plates it still wears. After
## each of its own blows one plate cracks, always the same one for the same move, and stays open for a while as the lord fights
## on: struck from that side the armour takes far more, and with enough of that the plate flies off. The ring under it (LordCompass) shows the side. A blow that strikes a stone
## pillar leaves its sword stuck, with every side open.

enum Flank { FRONT, RIGHT, BACK, LEFT }

const SIDES := 4
## The side each move leaves open. When that plate is gone it is the next one clockwise.
const OPENS: Dictionary[StringName, Flank] = {
	&"great_cleave": Flank.BACK, &"wide_sweep": Flank.RIGHT, &"armour_stomp": Flank.FRONT, &"lord_chain": Flank.LEFT, &"lord_charge": Flank.BACK,
	&"hammer_quake": Flank.LEFT, &"twin_blows": Flank.RIGHT,
}
## Seconds after its sword has gone into a pillar it hangs on to it there.
const STUCK_AFTER := 0.4
## Metres its body keeps from a pillar it runs into.
const NOSE := 1.0
## Degrees before it that hammer and sword strike together.
const BOTH_ARC := 100.0

var lord: DemonLord
## Per side: game seconds it stays open, what it began with, damage it has taken while open, and whether its plate is gone.
var left: Array[float] = [0.0, 0.0, 0.0, 0.0]
var whole: Array[float] = [1.0, 1.0, 1.0, 1.0]
var worn: Array[float] = [0.0, 0.0, 0.0, 0.0]
var lost: Array[bool] = [false, false, false, false]
var compass: LordCompass
var _is_filmed := false


func _init(p_lord: DemonLord) -> void:
	lord = p_lord


func is_worn() -> bool:
	return lord.current_phase == Enums.BossPhase.ARMORED


#region Sides
## The side of the lord a point lies on.
func side_of(point: Vector3) -> Flank:
	var best := Flank.FRONT
	var least := INF
	for side in SIDES:
		var off := off_side(point, side)
		if off < least:
			least = off
			best = side as Flank
	return best


## Radians between the way to a point and the middle of a side.
func off_side(point: Vector3, side: int) -> float:
	var way := (point - lord.global_position) * Vector3(1.0, 0.0, 1.0)
	return way.angle_to(middle_of(side)) if way.length_squared() > 0.0001 else PI


## The way out through the middle of a side.
func middle_of(side: int) -> Vector3:
	return lord._facing().rotated(Vector3.UP, -PI * 0.5 * side)


## The open side a point lies on, -1 when it is on none.
func open_side_at(point: Vector3) -> int:
	var best := -1
	var least := deg_to_rad(lord.own().open_arc_deg) * 0.5
	for side in SIDES:
		if left[side] > 0.0 and off_side(point, side) <= least:
			best = side
			least = off_side(point, side)
	return best


func is_open() -> bool:
	return left.any(func(seconds: float) -> bool: return seconds > 0.0)


## The side that opens after a move, -1 when all plates are gone.
func side_after(id: StringName) -> int:
	var first: int = OPENS.get(id, Flank.FRONT)
	for i in SIDES:
		if not lost[(first + i) % SIDES]:
			return (first + i) % SIDES
	return -1


func plates_left() -> int:
	return lost.count(false)


## Opens sides for some seconds, and no others.
func open(sides: Array[int], seconds: float) -> void:
	left.fill(0.0)
	for side in sides:
		left[side] = seconds
		whole[side] = seconds
	_show_open()
	if sides.is_empty():
		return
	lord.sound(&"side_open", lord.breast())


func close() -> void:
	left.fill(0.0)
	_show_open()


func _show_open() -> void:
	var sides: Array[int] = []
	for side in SIDES:
		if left[side] > 0.0:
			sides.append(side)
	lord.model().crack_sides(sides)
#endregion


#region Damage
## What the armour lets through of a hit: far more by an open side, which nobody but the commander finds, and elsewhere the
## more the fewer plates are left.
func share_of(info: DamageInfo) -> float:
	var numbers := lord.own()
	if not is_worn():
		return 1.0
	var from := _commander_of(info)
	if from != null and open_side_at(from.global_position) >= 0:
		return numbers.open_share
	return lerpf(numbers.bare_share, numbers.closed_share, plates_left() / float(SIDES))


func _commander_of(info: DamageInfo) -> Node3D:
	return lord.hero() if info != null and info.is_from_commander() else null


## A hit has gone through. Enough of them on an open side tear its plate off.
func note_hit(dealt: int, info: DamageInfo) -> void:
	var from := _commander_of(info)
	if dealt <= 0 or from == null or not is_worn():
		return
	var side := open_side_at(from.global_position)
	if side < 0:
		return
	worn[side] += dealt
	if worn[side] >= lord.max_armor_hp * lord.own().plate_worth:
		tear_off(side)


func tear_off(side: int) -> void:
	if lost[side]:
		return
	lost[side] = true
	left[side] = 0.0
	var at := lord.global_position + middle_of(side) * 1.4 + Vector3.UP * 2.6
	lord.model().shed_side(side)
	lord.fx.plate_goes(at, middle_of(side))
	lord.feel(&"plate_off", true, at)
	lord.sound(&"plate_off", at)
	_show_open()
	lord.take_damage(DamageInfo.true_damage(maxi(1, roundi(lord.max_armor_hp * lord.own().plate_loss))))
	# Only the rest after a blow is cut short, never the next blow.
	if is_worn() and lord.move != null and lord._beats.is_empty() and not is_open():
		lord.finish_in(lord.own().torn_pause)
#endregion


#region Moves
## Lays out a move of this stage. False when it is not one.
func perform(m: DemonBossMove, target: Node3D) -> bool:
	match m.id:
		&"great_cleave":
			lord.strike(0.0, m, func() -> DemonArea: return lord.ground_of(m, target), func(area: DemonArea, _bled: bool) -> void:
				if _break_pillars(area):
					_stick(&"kneel")
				else:
					_spend(m))
		&"wide_sweep", &"armour_stomp":
			lord.strike(0.0, m, func() -> DemonArea: return ground_of(m, target), func(_area: DemonArea, _bled: bool) -> void: _spend(m))
		&"lord_chain":
			lord.strike(0.0, m, func() -> DemonArea: return lord._chain_ground(m, target), func(area: DemonArea, bled: bool) -> void:
				lord._show_chain(area, lord.hero() if bled else null)
				_pull_down(area, m)
				_spend(m))
		&"lord_charge":
			_charge(m, target)
		&"hammer_quake":
			_quake(m, target)
		&"twin_blows":
			_twin_blows(m, target)
		_:
			return false
	return true


## The sweep goes all the way round and leaves the ground at its feet alone.
func ground_of(m: DemonBossMove, target: Node3D) -> DemonArea:
	if m.id != &"wide_sweep":
		return lord.ground_of(m, target)
	if is_instance_valid(target):
		lord.face(target.global_position)
	return DemonArea.ring(lord.feet(), lord.own().sweep_hole, m.size)


## The side of a blow is open after it.
func _spend(m: DemonBossMove) -> void:
	var side := side_after(m.id)
	if side < 0 or not is_worn():
		return
	open([side], lord.own().open_seconds)
	lord.hold(lord.move_time + lord.own().spent_seconds)


## The hammer comes down three times, and each time the ground gives further out: after the first, near it is the safe place.
func _quake(m: DemonBossMove, target: Node3D) -> void:
	var rings := lord.own().quake_rings
	var start := 0.0
	var windup := m.windup
	for i in rings.size():
		var ground: Array[DemonArea] = []
		lord.beat(start, func() -> void:
			if i == 0:
				lord.face(lord.aim_point(target))
			ground.append(DemonArea.circle(lord.feet(), rings[0]) if i == 0 else DemonArea.ring(lord.feet(), rings[i - 1], rings[i]))
			lord.mark(ground[0], windup)
			lord.take_pose(m.pose, windup)
			lord.fx.hammer_fire(windup)
			lord.sound(&"hammer_windup", lord.feet(), 1.2 / windup))
		lord.beat(start + windup, func() -> void:
			lord._marks.erase(ground[0])
			lord.land(ground[0], m)
			lord.fx.quake(ground[0], i)
			if i == rings.size() - 1:
				_spend(m))
		start += windup + m.gap
		windup = m.windup * lord.own().next_blow
	lord.hold(start - m.gap + m.recover)


## Hammer over all that is on its left, sword over all that is on its right, and both together before it. It does not turn.
func _twin_blows(m: DemonBossMove, target: Node3D) -> void:
	var ahead: Array[Vector3] = []
	var start := 0.0
	var windup := m.windup
	for i in 3:
		var ground: Array[DemonArea] = []
		lord.beat(start, func() -> void:
			if i == 0:
				lord.face(lord.aim_point(target))
				ahead.append(lord._facing())
			var right := ahead[0].cross(Vector3.UP)
			ground.append(DemonArea.cone(lord.feet(), [-right, right, ahead[0]][i], m.size, m.arc_deg if i < 2 else BOTH_ARC))
			lord.mark(ground[0], windup)
			lord.take_pose([&"hammer_swing", &"sword_swing", &"both"][i], windup)
			if i != 1:
				lord.fx.hammer_fire(windup)
			if i != 0:
				lord.fx.sword_fire(windup, 1.1, true)
			lord.sound(&"hammer_windup" if i != 1 else &"sword_windup_light", lord.feet(), 1.0 / windup))
		lord.beat(start + windup, func() -> void:
			lord._marks.erase(ground[0])
			lord.land(ground[0], m, 1.0 if i < 2 else 1.3)
			lord.fx.twin_blow(ground[0], i)
			if i == 2:
				_spend(m))
		start += windup + m.gap
		windup = m.windup * lord.own().next_blow
	lord.hold(start - m.gap + m.recover)


## Its sword is fast in the stone: every side is open.
func _stick(stuck_pose: StringName) -> void:
	if not is_worn():
		return
	var sides: Array[int] = []
	for side in SIDES:
		if not lost[side]:
			sides.append(side)
	open(sides, lord.own().stuck_seconds)
	lord.hold(lord.move_time + lord.own().stuck_seconds)
	lord.beat(lord.move_time + STUCK_AFTER, func() -> void: lord.take_pose(stuck_pose, 0.3))
	lord.feel(&"sword_stuck", true, lord.global_position)
	lord.sound(&"sword_stuck", lord.feet() + lord._facing() * 2.0)


## The pillars a blow strikes fall along it. True when there was one.
func _break_pillars(area: DemonArea) -> bool:
	var struck := StonePillars.struck_by(lord.get_tree(), area)
	for pillar in struck:
		lord.break_pillar(pillar, area.way)
	return not struck.is_empty()


## A chain that a pillar stopped pulls it over toward the lord.
func _pull_down(area: DemonArea, m: DemonBossMove) -> void:
	if area.reach > m.size - 0.5:
		return
	var beyond := DemonArea.line(area.origin, area.way, area.reach + lord.ROCK_ROOM + 0.6, area.width)
	for pillar in StonePillars.struck_by(lord.get_tree(), beyond):
		lord.break_pillar(pillar, -area.way)


## Shoots forward behind the point of its sword, through the commander and on. The first pillar in its way stops the sword,
## and falls.
func _charge(m: DemonBossMove, target: Node3D) -> void:
	var strip: Array[DemonArea] = []
	var stone: Array[Node3D] = []
	lord.beat(0.0, func() -> void:
		lord.face(lord.aim_point(target))
		strip.append(_charge_strip(m, stone))
		lord.mark(strip[0], m.windup)
		lord.take_pose(m.pose, m.windup)
		lord.show_windup(m, strip[0]))
	lord.beat(m.windup, func() -> void:
		lord._marks.erase(strip[0])
		lord._pass_through()
		lord.show_blow()
		lord.fx.fire_behind(strip[0], m.duration, 0.5, lord.look_of_fx(), 1.3)
		lord.fx.lunges(strip[0], m.duration)
		lord.feel(&"lunge", true, lord.global_position)
		lord.sound(&"lunge", lord.global_position))
	lord.slide(m.windup, m.duration, func() -> Vector3: return lord.floor_spot(strip[0].origin + strip[0].way * strip[0].reach))
	lord.run_strip(m.windup, m.duration, m, strip)
	lord.beat(m.windup + m.duration, func() -> void:
		lord._stand_firm()
		if stone.is_empty() or not lord.break_pillar(stone[0], strip[0].way):
			_spend(m)
			return
		_stick(&"impaled"))
	lord.hold(m.windup + m.duration + m.recover)


## As far as open ground goes, or up to a pillar, which is put into stone.
func _charge_strip(m: DemonBossMove, stone: Array[Node3D]) -> DemonArea:
	var way := lord._facing()
	var from := lord.feet()
	var run := maxf(lord.clear_way(way, m.size), 1.0)
	for pillar in StonePillars.struck_by(lord.get_tree(), DemonArea.line(from, way, m.size, m.width * 0.6)):
		var gap := maxf((pillar.global_position - from).dot(way) - StonePillars.radius_of(pillar) - NOSE, 1.0)
		if gap <= run + lord.ROCK_ROOM:
			stone.append(pillar)
			run = gap
		break
	return DemonArea.line(from, way, run, m.width)
#endregion


#region The ring
## Every tick of the fight.
func tick(delta: float) -> void:
	if not is_worn():
		if is_open():
			close()
		return
	var shut := false
	for side in SIDES:
		if left[side] > 0.0:
			left[side] = maxf(left[side] - delta, 0.0)
			shut = shut or left[side] <= 0.0
	if shut:
		_show_open()


## Every picture.
func show(delta: float) -> void:
	var is_seen := is_worn() and not _is_filmed and not lord.is_dead and lord.current_state != Enums.EnemyState.SPAWN
	if not is_seen:
		if is_instance_valid(compass):
			compass.queue_free()
			compass = null
		return
	if compass == null:
		compass = LordCompass.new()
		lord.add_child(compass)
		compass.set_up(lord.own().compass_radius, lord.own().open_arc_deg)
	var who := lord.hero()
	var shares := Vector4.ZERO
	var gone := Vector4.ZERO
	for side in SIDES:
		shares[side] = left[side] / maxf(whole[side], 0.01)
		gone[side] = 1.0 if lost[side] else 0.0
	compass.tell(shares, gone, who != null and open_side_at(who.global_position) >= 0, delta)


func film(on: bool) -> void:
	_is_filmed = on
	show(0.0)
#endregion
