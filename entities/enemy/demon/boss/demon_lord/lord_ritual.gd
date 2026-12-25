class_name LordRitual
extends RefCounted
## The rite of the Demon Lord: the gate, the drawing of souls and the shades of the four dragons. It lays out the
## beats of those moves on the lord; whatever they leave standing belongs to the lord.

## Loaded with the boss and not with this script: their scripts know it, and a scene loses its script when that one
## loads first.
const DOUBLE_PATH := "res://entities/enemy/demon/boss/demon_lord/lord_double.tscn"
const CAGE_PATH := "res://entities/enemy/demon/boss/demon_lord/lord_cage.tscn"
const PORTAL := preload("res://systems/demon/demon_portal.tscn")
const RIM := preload("res://entities/enemy/demon/boss/demon_lord/lord_rim.tscn")
const SOUL := preload("res://entities/enemy/demon/boss/demon_lord/lord_soul.tscn")
const DRAGON := preload("res://entities/enemy/demon/boss/demon_lord/lord_dragon.tscn")
const FALLING_EGG := preload("res://entities/enemy/demon/boss/demon_lord/lord_egg.tscn")
const EGG_SCENE := "res://entities/enemy/demon/boss/brood_queen/dragon_egg.tscn"
const LordSeal := preload("res://entities/enemy/demon/boss/demon_lord/lord_seal.gd")
## Colours of the dragon a shade stands for: of the sign under the lord and of what the shade leaves.
const SHADE_LOOKS: Dictionary[StringName, DemonFxLook] = {
	&"shade_black": preload("res://art/vfx/demon/looks/lord_dragonfire.tres"),
	&"shade_shadow": preload("res://art/vfx/demon/looks/lord_shadow.tres"),
	&"shade_chained": preload("res://art/vfx/demon/looks/lord_chain.tres"),
	&"shade_brood": preload("res://art/vfx/demon/looks/lord_brood.tres"),
}
const BROOD_LOOK := preload("res://art/vfx/demon/looks/lord_brood.tres")
## Metres across and up the tear of the gate, seconds it takes to shut, and how much of the light of the sign behind it
## each demon takes along.
const GATE_SIZE := Vector2(3.6, 4.6)
const GATE_SHUT := 0.4
const GATE_DIMS := 0.18
## Metres across the sign under the lord, and the one behind the gate, which stands that far over the ground.
const SIGN_WIDTH := 6.0
const GATE_SIGN_WIDTH := 5.2
const GATE_HEIGHT := 2.2
const GATE_LANE := &"LaneCurve1"
## What it is heard to call with.
const CAST_SOUNDS: Dictionary[StringName, StringName] = {
	&"open_gates": &"gate_cast", &"soul_drain": &"drain_cast", &"shade_black": &"dragon_cast", &"shade_shadow": &"double_cast",
	&"shade_chained": &"chains_cast", &"shade_brood": &"brood_cast",
}
## Metres an egg falls from.
const EGG_DROP := 12.0
## Metres up the sign it falls through lies: in the picture still.
const SIGN_HEIGHT := 7.0
## Metres the shade of the dragon flies at, and how far before the strip it starts.
const DRAGON_HEIGHT := 1.6
const DRAGON_LEAD := 5.0

var lord: DemonLord
## The false lords of the running move; empty when none is.
var doubles: Array[LordDouble] = []
var _double_scene := load(DOUBLE_PATH) as PackedScene
var _cage_scene := load(CAGE_PATH) as PackedScene
var _seeking := false
## Units that came out of the gates.
var _gate_units: Array[Enemy] = []
## Eggs of the running move, taken back when it is cut short.
var _laid: Array[Node] = []
## The sign behind the gate that is open, and the tear in it.
var _gate_seal: LordSeal
var _gate: AbyssPortal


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
		_show_rite(m)
		lord.sound(CAST_SOUNDS.get(m.id, &"gate_cast"), lord.feet()))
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
		lord.fx.root_hands(m.windup)
		EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.demon_portal", {})
		lord.sound(&"gate_open", spots[0]))
	lord.beat(start + m.windup, lord.show_blow)
	var count := 2 + lord.roll_index(maxi(m.count - 1, 1))
	for i in count:
		lord.beat(start + m.windup + m.gap * i, func() -> void: _let_out(spots[0], lane))
	lord.beat(start + m.windup + m.gap * count + maxf(m.recover - GATE_SHUT, 0.0), func() -> void:
		if is_instance_valid(_gate):
			_gate.shut()
			lord.sound(&"gate_close", spots[0]))
	lord.hold(start + m.windup + m.gap * count + m.recover)


## Behind the portal, its face turned the way the portal's is.
func _set_gate_seal(portal: DemonPortal, seconds: float) -> void:
	var out := (portal.get_node(^"Face") as Node3D).global_basis.z.normalized()
	_gate_seal = LordSeal.new()
	lord.lend(_gate_seal, portal.global_position)
	_gate_seal.global_position = portal.global_position + Vector3.UP * GATE_HEIGHT - out * 0.3
	_gate_seal.open(lord.look_of_fx(), GATE_SIGN_WIDTH, seconds)
	_gate_seal.stand(atan2(out.x, out.z))
	# Its own tear in place of a warden's gate, which it still is for the wave.
	for plain in portal.get_children():
		if plain is Node3D:
			(plain as Node3D).hide()
	_gate = AbyssPortal.tear(lord.get_parent(), portal.global_position + Vector3.UP * GATE_HEIGHT, atan2(out.x, out.z), GATE_SIZE, LordFx.MAGIC, _open_time())
	lord.keep(_gate)


## Seconds the tear takes to stand open.
func _open_time() -> float:
	return lord.move.windup if lord.move != null else 1.0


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
		_gate_seal.dim(GATE_DIMS)
	if is_instance_valid(_gate):
		_gate.pulse()
	AbyssShock.roll(lord.get_parent(), at + Vector3.UP * 0.05, 2.6, LordFx.MAGIC, 0.5, 0.4)
	AbyssSparks.gather(lord.get_parent(), at + Vector3.UP * GATE_HEIGHT, 2.6, 0.45, 10, LordFx.MAGIC)
	lord.sound(&"gate_spawn", at)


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
		lord.show_blow()
		lord.charge_on("Body", m.gap * m.count + lord.own().soul_flight, 2.0, LordFx.BREAST))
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
	soul.fly(from + Vector3.UP * 0.7, lord.breast(), 0.0, lord.own().soul_flight)
	lord.fx.soul_leaves(from)
	lord.sound(&"soul_fly", from)
	# What it gives back: a dark red stream from the soul into the core.
	var blood := DemonBeam.link(lord.get_parent(), soul, lord, lord.look_of_fx(), lord.own().soul_flight, 0.16)
	blood.set_lifts(Vector3.ZERO, lord.breast() - lord.global_position)
	lord.keep(blood)
	lord.beat(lord.move_time + lord.own().soul_flight, func() -> void:
		lord.heal_core(roundi(lord.max_core_hp * lord.own().soul_heal))
		lord.fx.soul_arrives())
#endregion


#region Shades
## The Black Dragon's shade passes low over a marked strip through the commander; its fire blinds who it hits.
func _shade_black(m: DemonBossMove) -> void:
	var start := _begin(m)
	var strip: Array[DemonArea] = []
	lord.beat(start, func() -> void:
		strip.append(dragon_strip(m))
		lord.mark(strip[0], m.windup)
		_stand_dragon_sign(m.windup + m.duration)
		var ghost := DRAGON.instantiate() as LordGhost
		lord.lend(ghost, strip[0].origin)
		var lead := strip[0].way * DRAGON_LEAD
		var up := Vector3.UP * DRAGON_HEIGHT
		# It is over the strip as the parts of it are hit.
		var pace := m.duration / strip[0].reach
		ghost.fly(strip[0].origin - lead + up, strip[0].origin + strip[0].way * strip[0].reach + lead + up,
				m.windup - DRAGON_LEAD * pace, m.duration + 2.0 * DRAGON_LEAD * pace)
		_dress_dragon(ghost))
	lord.beat(start + m.windup, func() -> void:
		lord._marks.erase(strip[0])
		lord.show_blow()
		lord.feel(&"dragon_pass", false, strip[0].origin + strip[0].way * strip[0].reach * 0.5)
		lord.sound(&"dragon_pass", strip[0].origin + strip[0].way * strip[0].reach * 0.5)
		lord.fx.fire_behind(strip[0], m.duration, m.pool_seconds, LordFx.DRAGON, 2.2))
	lord.beat(start + m.windup + m.duration, func() -> void:
		lord.sound(&"dragon_end", strip[0].origin + strip[0].way * strip[0].reach))
	lord.run_strip(start + m.windup, m.duration, m, strip)
	lord.hold(start + m.windup + m.duration + m.recover)


## The great sign behind its back the dragon is called through.
func _stand_dragon_sign(seconds: float) -> void:
	var out := lord._facing()
	var seal := LordSeal.new()
	lord.lend(seal, lord.feet())
	seal.global_position = lord.feet() - out * 1.8 + Vector3.UP * 4.2
	seal.open(LordFx.MAGIC, 8.0, seconds)
	seal.stand(atan2(out.x, out.z))


## Violet fire and embers come off its tail, and it goes to splinters at the far end.
func _dress_dragon(ghost: LordGhost) -> void:
	ghost.breaking(LordFx.DRAGON)
	AbyssSparks.gather(lord.get_parent(), ghost.global_position + Vector3.UP, 4.0, 0.6, 22, LordFx.DRAGON)
	for kind: AbyssSparks.Kind in [AbyssSparks.Kind.EMBER, AbyssSparks.Kind.SMOKE]:
		var trail := AbyssSparks.stream(ghost, kind, 26 if kind == AbyssSparks.Kind.EMBER else 14, LordFx.DRAGON)
		trail.position = Vector3(0.0, 1.0, -3.0)
		trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		trail.emission_sphere_radius = 1.2
		trail.initial_velocity_max = 2.0
		trail.flow(true)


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
		lord.sound(&"double_cast", lord.feet())
		for at in spots:
			lord.mark(DemonArea.circle(at, m.size), m.windup)
			AbyssSparks.gather(lord.get_parent(), at + Vector3.UP * 2.6, 2.8, m.windup, 12, _look_of(m)))
	lord.slide(start + m.windup, 0.05, func() -> Vector3: return spots[true_one])
	lord.beat(start + m.windup, func() -> void:
		lord._marks.clear()
		lord.show_blow()
		for i in spots.size():
			_come_out(spots[i])
			lord.beat(lord.move_time + 0.09 * i, func() -> void:
				lord.sound(&"double_appear" if i != true_one else &"double_true", spots[i]))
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


## Smoke drawn together into a body.
func _come_out(at: Vector3) -> void:
	var colours := _look_of(lord.move)
	AbyssShock.roll(lord.get_parent(), at + Vector3.UP * 0.05, 2.8, colours, 0.6, 0.4)
	AbyssSparks.throw(lord.get_parent(), AbyssSparks.Kind.SMOKE, at + Vector3.UP * 2.0, Vector3.UP, 9, colours, 2.0, 80.0, 1.3)
	AbyssSparks.throw(lord.get_parent(), AbyssSparks.Kind.CHIP, at + Vector3.UP * 2.6, Vector3.UP, 8, colours, 5.0, 80.0, 0.8)


func _set_double(at: Vector3, index: int) -> void:
	var false_lord := _double_scene.instantiate() as LordDouble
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
	for false_lord: Variant in doubles:
		if is_instance_valid(false_lord) and not (false_lord as LordDouble).is_dead:
			(false_lord as LordDouble).vanish()
	lord.sound(&"double_vanish", lord.feet())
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
		var cage := _cage_scene.instantiate() as LordCage
		cage.setup(lord, m)
		lord.lend(cage, middle)
		lord.fx.blade_comes_first()
		cage.opened.connect(func() -> void: lord.finish_in(m.recover)))
	lord.beat(start + m.windup, func() -> void:
		lord._marks.clear()
		lord.show_blow()
		lord.sound(&"chains_fall", lord.feet()))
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
			_call_egg(falling, spots[0].origin, m)
			if i > 0:
				lord.take_pose(m.pose, m.windup - m.gap))
		lord.beat(from + m.windup, func() -> void:
			if spots.is_empty():
				return
			lord._marks.erase(spots[0])
			lord.land(spots[0], m)
			_lay_egg(spots[0].origin))
	lord.hold(start + m.windup + m.gap * m.count + m.recover)


## A sign in the sky it falls through, and fire after it.
func _call_egg(falling: LordGhost, at: Vector3, m: DemonBossMove) -> void:
	var seal := LordSeal.new()
	lord.lend(seal, at)
	seal.position.y = SIGN_HEIGHT
	seal.open(BROOD_LOOK, 3.6, m.windup * 0.75)
	lord.fx.egg_falls(falling, m.windup * 0.5)


func _lay_egg(at: Vector3) -> void:
	# Loaded as it is needed: the queen's own scene, nothing of this boss.
	var egg := (load(EGG_SCENE) as PackedScene).instantiate() as DragonEgg
	egg.layer = lord
	lord.place(egg, at)
	_laid.append(egg)


func _eggs_left() -> int:
	return lord.placed().filter(func(thing: Node) -> bool: return thing is DragonEgg).size()
#endregion
