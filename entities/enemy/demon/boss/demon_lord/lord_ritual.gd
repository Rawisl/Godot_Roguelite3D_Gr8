class_name LordRitual
extends RefCounted
## The rite of the Demon Lord: the gate, the drawing of souls and the shades of the four dragons. It lays out the
## beats of those moves on the lord; whatever they leave standing belongs to the lord.

const PORTAL := preload("res://systems/demon/demon_portal.tscn")
const DOUBLE := preload("res://entities/enemy/demon/boss/demon_lord/lord_double.tscn")
const CAGE := preload("res://entities/enemy/demon/boss/demon_lord/lord_cage.tscn")
const RIM := preload("res://entities/enemy/demon/boss/demon_lord/lord_rim.tscn")
const SOUL := preload("res://entities/enemy/demon/boss/demon_lord/lord_soul.tscn")
const DRAGON := preload("res://entities/enemy/demon/boss/demon_lord/lord_dragon.tscn")
const FALLING_EGG := preload("res://entities/enemy/demon/boss/demon_lord/lord_egg.tscn")
const EGG_SCENE := "res://entities/enemy/demon/boss/brood_queen/dragon_egg.tscn"
const LordSeal := preload("res://entities/enemy/demon/boss/demon_lord/lord_seal.gd")
## Colours of the dragon a shade stands for: of the sign under the lord and of what the shade leaves.
const SHADE_LOOKS: Dictionary[StringName, DemonFxLook] = {
	&"shade_black": preload("res://art/vfx/demon/looks/dragonfire.tres"),
	&"shade_shadow": preload("res://art/vfx/demon/looks/shadow.tres"),
	&"shade_chained": preload("res://art/vfx/demon/looks/chain.tres"),
	&"shade_brood": preload("res://art/vfx/demon/looks/brood.tres"),
}
const SOUL_LOOK := preload("res://art/vfx/demon/looks/void.tres")
## Metres across the sign under the lord, and the one behind the gate, which stands that far over the ground.
const SIGN_WIDTH := 6.0
const GATE_SIGN_WIDTH := 5.2
const GATE_HEIGHT := 1.6
const GATE_LANE := &"LaneCurve1"
## Metres an egg falls from.
const EGG_DROP := 12.0
## Metres the shade of the dragon flies at, and how far before the strip it starts.
const DRAGON_HEIGHT := 1.6
const DRAGON_LEAD := 5.0

var lord: DemonLord
## The false lords of the running move; empty when none is.
var doubles: Array[LordDouble] = []
var _seeking := false
## Units that came out of the gates.
var _gate_units: Array[Enemy] = []
## Eggs of the running move, taken back when it is cut short.
var _laid: Array[Node] = []
## The sign behind the gate that is open.
var _gate_seal: LordSeal


func _init(p_lord: DemonLord) -> void:
	lord = p_lord


## Lays out a move of the rite. False when it is not one.
func perform(m: DemonBossMove, _target: Node3D) -> bool:
	match m.id:
		&"open_gates": _open_gates(m)
		&"soul_drain": _drain(m)
		&"shade_black": _shade_black(m)
		&"shade_shadow": _shade_shadow(m)
		&"shade_chained": _shade_chained(m)
		&"shade_brood": _shade_brood(m)
		_:
			return false
	return true


## Whether a move belongs to the rite.
func is_rite(id: StringName) -> bool:
	return id == &"open_gates" or id == &"soul_drain" or SHADE_LOOKS.has(id)


func forget() -> void:
	doubles.clear()
	_laid.clear()
	_seeking = false


func drop_laid() -> void:
	for thing: Variant in _laid:
		lord.remove_thing(thing)
	_laid.clear()


## To the spot of the rite, then the pose and the bar of the wind-up. Returns when that begins.
func _begin(m: DemonBossMove) -> float:
	var start := lord.go_to_rite()
	lord.beat(start, func() -> void:
		var who := lord.hero()
		if who != null:
			lord.face(who.global_position)
		lord.take_pose(m.pose, m.windup)
		lord.show_cast(m.windup)
		_show_rite(m))
	return start


## Light in its hands and in the cracks of its breast, and a sign on the ground in the colours of what it calls.
func _show_rite(m: DemonBossMove) -> void:
	lord.show_windup(m, null)
	var seal := LordSeal.new()
	lord.lend(seal, lord.feet())
	seal.position.y = 0.08
	seal.open(_look_of(m), SIGN_WIDTH, m.windup + 0.3)


func _look_of(m: DemonBossMove) -> DemonFxLook:
	return SHADE_LOOKS.get(m.id, lord.look_of_fx())


#region The gate
func may_open_gates(m: DemonBossMove) -> bool:
	return gate_units_alive() + m.count <= lord.own().gate_most


func gate_units_alive() -> int:
	var alive: Array[Enemy] = []
	for unit: Variant in _gate_units:
		if is_instance_valid(unit) and not (unit as Enemy).is_dead:
			alive.append(unit)
	_gate_units = alive
	return alive.size()


## Two at least, m.count at most, one after the other out of a portal at the far part of lane 1.
func _open_gates(m: DemonBossMove) -> void:
	var start := _begin(m)
	var lane := _gate_lane()
	var spots: Array[Vector3] = []
	lord.beat(start, func() -> void:
		spots.append(lord.floor_spot(_lane_point(lane)))
		var portal := PORTAL.instantiate() as DemonPortal
		# It serves no wave: it is only the door of this move.
		portal.wave = -1
		lord.lend(portal, spots[0])
		_set_gate_seal(portal, m.windup + m.gap * m.count + m.recover)
		EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.demon_portal", {})
		EventBus.sfx_requested.emit(&"film_portal", spots[0], -1))
	var count := 2 + lord.roll_index(maxi(m.count - 1, 1))
	for i in count:
		lord.beat(start + m.windup + m.gap * i, func() -> void: _let_out(spots[0], lane))
	lord.hold(start + m.windup + m.gap * count + m.recover)


## Behind the portal, its face turned the way the portal's is.
func _set_gate_seal(portal: DemonPortal, seconds: float) -> void:
	var out := (portal.get_node(^"Face") as Node3D).global_basis.z.normalized()
	_gate_seal = LordSeal.new()
	lord.lend(_gate_seal, portal.global_position)
	_gate_seal.global_position = portal.global_position + Vector3.UP * GATE_HEIGHT - out * 0.3
	_gate_seal.open(lord.look_of_fx(), GATE_SIGN_WIDTH, seconds)
	_gate_seal.stand(atan2(out.x, out.z))


func _let_out(at: Vector3, lane: Path3D) -> void:
	var rules := DemonRules.find(lord.get_tree())
	var kinds := lord.own().gate_units
	if rules == null or rules.waves() == null or kinds.is_empty():
		return
	var unit := lord.raise(rules.waves().get_enemy_scene(kinds[lord.roll_index(kinds.size())]), at)
	if unit == null:
		return
	if lane != null:
		unit.lane_path = lane
	_gate_units.append(unit)
	if is_instance_valid(_gate_seal):
		_gate_seal.pulse()
	lord.ripple(at + Vector3.UP * GATE_HEIGHT, 3.0, lord.look_of_fx())


func _gate_lane() -> Path3D:
	for node in lord.get_tree().get_nodes_in_group(&"lane_curve"):
		if node.name == GATE_LANE:
			return node as Path3D
	return lord.lane_path


func _lane_point(lane: Path3D) -> Vector3:
	if lane == null or lane.curve == null:
		return lord.feet()
	return lane.to_global(lane.curve.sample_baked(lane.curve.get_baked_length() * lord.own().gate_lane_share))
#endregion


#region Souls
func has_spots() -> bool:
	var rules := DemonRules.find(lord.get_tree())
	return rules != null and rules.nearest_spot(lord.global_position, lord.own().soul_reach) != null


## The black spots of the field fly to it one by one. The commander puts out those it walks over.
func _drain(m: DemonBossMove) -> void:
	var start := _begin(m)
	lord.beat(start, func() -> void:
		lord._each_tick = func(_delta: float) -> void: _sweep_spot())
	# They gather to one soul before its breast.
	lord.beat(start + m.windup, func() -> void:
		lord.charge_on("Body", m.gap * m.count + lord.own().soul_flight, 2.0, DemonLord.BREAST))
	for i in m.count:
		lord.beat(start + m.windup + m.gap * i, _draw_soul)
	lord.hold(start + m.windup + m.gap * m.count + lord.own().soul_flight + m.recover)


func _sweep_spot() -> void:
	var rules := DemonRules.find(lord.get_tree())
	var who := lord.hero()
	if rules == null or who == null:
		return
	var spot := rules.nearest_spot(who.global_position, lord.own().soul_sweep)
	if spot != null:
		rules.take_spot(spot)


func _draw_soul() -> void:
	var rules := DemonRules.find(lord.get_tree())
	var spot := rules.nearest_spot(lord.global_position, lord.own().soul_reach) if rules != null else null
	if spot == null:
		return
	var from := spot.global_position
	if not rules.take_spot(spot):
		return
	var soul := SOUL.instantiate() as LordGhost
	lord.lend(soul, from)
	soul.fly(from + Vector3.UP * 0.5, lord.breast(), 0.0, lord.own().soul_flight)
	var smoke := DemonBeam.link(lord.get_parent(), soul, lord, SOUL_LOOK, lord.own().soul_flight, 0.3)
	smoke.set_lifts(Vector3.ZERO, lord.breast() - lord.global_position)
	lord.keep(smoke)
	lord.beat(lord.move_time + lord.own().soul_flight, func() -> void:
		lord.heal_core(roundi(lord.max_core_hp * lord.own().soul_heal))
		lord.ripple(lord.breast(), 2.6, lord.look_of_fx()))
#endregion


#region Shades
## The Black Dragon's shade passes low over a marked strip through the commander; its fire blinds who it hits.
func _shade_black(m: DemonBossMove) -> void:
	var start := _begin(m)
	var strip: Array[DemonArea] = []
	lord.beat(start, func() -> void:
		strip.append(dragon_strip(m))
		lord.mark(strip[0], m.windup)
		var ghost := DRAGON.instantiate() as LordGhost
		lord.lend(ghost, strip[0].origin)
		var lead := strip[0].way * DRAGON_LEAD
		var up := Vector3.UP * DRAGON_HEIGHT
		# It is over the strip as the parts of it are hit.
		var pace := m.duration / strip[0].reach
		ghost.fly(strip[0].origin - lead + up, strip[0].origin + strip[0].way * strip[0].reach + lead + up,
				m.windup - DRAGON_LEAD * pace, m.duration + 2.0 * DRAGON_LEAD * pace))
	lord.beat(start + m.windup, func() -> void:
		lord._marks.erase(strip[0])
		lord.show_blow()
		lord._sound_blow()
		DemonSweep.cut(lord.get_parent(), strip[0].origin + Vector3.UP * 0.3, strip[0].way, strip[0].reach, strip[0].width,
				_look_of(m), m.duration).linger(0.4))
	lord.run_strip(start + m.windup, m.duration, m, strip)
	lord.hold(start + m.windup + m.duration + m.recover)


## A strip with the commander in its middle that leaves the barrier alone; at worst it runs past it sideways.
func dragon_strip(m: DemonBossMove) -> DemonArea:
	var who := lord.hero()
	var middle := who.global_position * Vector3(1.0, 0.0, 1.0) if who != null else lord.feet() + lord._facing() * 6.0
	var way := Vector3.FORWARD.rotated(Vector3.UP, lord._ai_roll() * TAU)
	for i in 12:
		var strip := DemonArea.line(middle - way * m.size * 0.5, way, m.size, m.width)
		if _clears_barrier(strip):
			return strip
		way = way.rotated(Vector3.UP, PI / 12.0)
	var out := middle.normalized() if middle.length_squared() > 0.01 else Vector3.RIGHT
	way = out.cross(Vector3.UP)
	middle += out * maxf(m.width * 0.5 + 0.6 - lord.barrier_gap(middle), 0.0)
	return DemonArea.line(middle - way * m.size * 0.5, way, m.size, m.width)


func _clears_barrier(strip: DemonArea) -> bool:
	for i in 11:
		if lord.barrier_gap(strip.origin + strip.way * strip.reach * i / 10.0) <= strip.width * 0.5 + 0.5:
			return false
	return true


## Four lords round the commander, one of them true: the one with the other rim. It stands open while the false ones
## strike; a hit on it, or the last false one gone, ends it.
func _shade_shadow(m: DemonBossMove) -> void:
	var start := lord.go_to_rite()
	var spots: Array[Vector3] = []
	var true_one := lord.roll_index(m.count + 1)
	lord.beat(start, func() -> void:
		spots.append_array(_double_spots(m.count + 1))
		lord.take_pose(m.pose, m.windup)
		lord.show_cast(m.windup)
		_show_rite(m)
		for at in spots:
			lord.mark(DemonArea.circle(at, m.size), m.windup))
	lord.slide(start + m.windup, 0.05, func() -> Vector3: return spots[true_one])
	lord.beat(start + m.windup, func() -> void:
		lord._marks.clear()
		lord.show_blow()
		for i in spots.size():
			lord.burst(DemonArea.circle(spots[i], m.size))
			if i != true_one:
				_set_double(spots[i], doubles.size()))
	lord.beat(start + m.windup + 0.05, func() -> void:
		lord.rite = spots[true_one]
		var rim := RIM.instantiate() as Node3D
		lord.lend(rim, lord.feet())
		rim.global_position = lord.feet() + Vector3.UP * 0.06
		var who := lord.hero()
		if who != null:
			lord.face(who.global_position)
		lord.take_pose(&"guard", 0.3)
		_seeking = true
		lord._each_tick = func(_delta: float) -> void: _watch_doubles(m))
	lord.hold(start + m.windup + m.duration)


func _set_double(at: Vector3, index: int) -> void:
	var false_lord := DOUBLE.instantiate() as LordDouble
	false_lord.layer = lord
	false_lord.wait = 0.6 + 0.8 * index
	lord.lend(false_lord, at)
	doubles.append(false_lord)


func _double_spots(count: int) -> Array[Vector3]:
	var who := lord.hero()
	var middle := who.global_position if who != null else lord.feet()
	var turn := lord._ai_roll() * TAU
	var spots: Array[Vector3] = []
	for i in count:
		var way := Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * i / count)
		spots.append(lord.floor_spot(middle + way * lord.own().double_ring))
	return spots


func _watch_doubles(m: DemonBossMove) -> void:
	if not _seeking:
		return
	for false_lord: Variant in doubles:
		if is_instance_valid(false_lord) and not (false_lord as LordDouble).is_dead:
			return
	_end_seeking(m.recover)


func on_lord_hit() -> void:
	if _seeking:
		_end_seeking(lord.move.recover)


func _end_seeking(pause: float) -> void:
	_seeking = false
	doubles.clear()
	lord.finish_in(pause)


## Chains from four corners shut a cage round the ground the commander stands on. Outside in time: nothing shuts.
## Cutting one chain opens it, and so does its time.
func _shade_chained(m: DemonBossMove) -> void:
	var start := _begin(m)
	var bolt := lord.own().cage_bolt
	lord.beat(start, func() -> void:
		var who := lord.hero()
		var middle := lord.floor_spot(who.global_position if who != null else lord.feet() + lord._facing() * 5.0)
		lord.mark(DemonArea.circle(middle, m.size), m.windup)
		var cage := CAGE.instantiate() as LordCage
		cage.setup(lord, m)
		lord.lend(cage, middle)
		cage.opened.connect(func() -> void: lord.finish_in(m.recover)))
	lord.beat(start + m.windup, func() -> void:
		lord._marks.clear()
		lord.show_blow()
		lord._sound_blow())
	for i in m.count:
		lord.strike(start + m.windup + m.gap * (i + 0.5), bolt, func() -> DemonArea:
			var who := lord.hero()
			return DemonArea.circle(lord.aim_point(who), bolt.size))
	lord.hold(start + m.windup + m.duration)


## Eggs come down round the commander, each on its own circle.
func _shade_brood(m: DemonBossMove) -> void:
	var start := _begin(m)
	var turn := lord._ai_roll() * TAU
	for i in m.count:
		var spots: Array[DemonArea] = []
		var from := start + m.gap * i
		lord.beat(from, func() -> void:
			if _eggs_left() >= lord.own().egg_most:
				return
			var who := lord.hero()
			var middle := who.global_position if who != null else lord.feet()
			var way := Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * i / m.count)
			spots.append(DemonArea.circle(lord.floor_spot(middle + way * lord.own().egg_ring), m.size))
			lord.mark(spots[0], m.windup)
			var falling := FALLING_EGG.instantiate() as LordGhost
			lord.lend(falling, spots[0].origin)
			falling.fly(spots[0].origin + Vector3.UP * EGG_DROP, spots[0].origin, m.windup * 0.5, m.windup * 0.5)
			# A tail of fire over it, unseen as long as the egg is.
			var tail := DemonBeam.link(falling, falling, falling, _look_of(m), m.windup, 0.7)
			tail.set_lifts(Vector3.UP * 4.0, Vector3.UP * 0.8))
		lord.beat(from + m.windup, func() -> void:
			if spots.is_empty():
				return
			lord._marks.erase(spots[0])
			lord.land(spots[0], m)
			lord.ripple(spots[0].origin + Vector3.UP * 0.8, 3.2, _look_of(m))
			_lay_egg(spots[0].origin))
	lord.hold(start + m.windup + m.gap * m.count + m.recover)


func _lay_egg(at: Vector3) -> void:
	# Loaded as it is needed: the queen's own scene, nothing of this boss.
	var egg := (load(EGG_SCENE) as PackedScene).instantiate() as DragonEgg
	egg.layer = lord
	lord.place(egg, at)
	_laid.append(egg)


func _eggs_left() -> int:
	return lord.placed().filter(func(thing: Node) -> bool: return thing is DragonEgg).size()
#endregion
