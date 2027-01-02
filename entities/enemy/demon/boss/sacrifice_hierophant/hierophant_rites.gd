class_name HierophantRites
extends RefCounted
## The moves of the Sacrifice Hierophant that use the field round it: demons it blows up, calls or trades places with,
## the altar, the black spots, the seal of death and the last rite. It lays out the beats of those moves on the
## priest; whatever they put down belongs to the priest.

## Loaded with the boss and not with this script: their scripts know it, and a scene loses its script when that one
## loads first.
const SEAL_PATH := "res://entities/enemy/demon/boss/sacrifice_hierophant/death_seal.tscn"
const PULSE_PATH := "res://entities/enemy/demon/boss/sacrifice_hierophant/blood_pulse.tscn"
const MARK := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/victim_mark.tscn")
const OFFERLING := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/ring_offerling.tscn")
const HAND := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/shadow_hand.tscn")
const RiteRing := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/rite_ring.gd")
const GroundRiser := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/ground_riser.gd")
const CIRCLE := preload("res://art/materials/demon_hierophant_circle.tres")
const ROOTS := preload("res://art/materials/hierophant_roots.tres")
const VOID_LOOK := preload("res://art/vfx/demon/looks/void_blood.tres")
## The most black spots one call wakes.
const MOST_HANDS := 10
## Signs round the seal of death.
const SEAL_SIGNS := 8
## Game seconds a hand grips before it sinks again.
const HAND_STAYS := 0.55
## Metres off the priest's own height a demon may stand at: one on a pillar is out of its reach.
const LEVEL_GROUND := 0.8
## Metres round an offerling's place that are marked before it rises.
const RISE_RADIUS := 0.8
## Metres under the ground an offerling comes up from, and the game seconds it takes.
const OFFERLING_DEPTH := 2.0
const RISE_TIME := 0.75
## Metres of the circles that are drawn where it calls something up.
const CALL_CIRCLE := 1.45
const ALTAR_CIRCLE := 2.6
## Metres a hand stands back from the middle of its spot, to come down on it, and the depth it comes from.
const HAND_BACK := 1.15
const HAND_DEPTH := 3.6
## Width and height of the clouds a trade of places is carried in, round the priest and round the demon, how far their
## ways bow out, and the game seconds a cloud takes to close, to cross over and to open.
const PRIEST_CLOUD := Vector2(5.4, 6.4)
const DEMON_CLOUD := Vector2(2.8, 3.0)
const CLOUD_BOW := 3.0
const CLOUD_CLOSE := 0.2
const CLOUD_CROSS := 0.36
const CLOUD_OPEN := 0.42

var priest: SacrificeHierophant
var _offerlings: Array[Enemy] = []
var _seal_scene := load(SEAL_PATH) as PackedScene
var _pulse_scene := load(PULSE_PATH) as PackedScene


func _init(p_priest: SacrificeHierophant) -> void:
	priest = p_priest


## Lays out one of these moves. False when it is not one.
func perform(m: DemonBossMove, _target: Node3D) -> bool:
	match m.id:
		&"sacrifice_demon": _sacrifice(m)
		&"call_offerlings": _call_offerlings(m)
		&"raise_altar": _raise_altar(m)
		&"trade_lives": _trade(m)
		&"grasp_spots": _grasp(m)
		&"death_seal": _lay_seal(m)
		&"last_rite": _last_rite(m)
		_:
			return false
	return true


#region The demons of the field
## The ordinary demons that fight now: no boss, nothing a boss put down, no Living Altar, none still on its way in.
func demons() -> Array[Enemy]:
	var found: Array[Enemy] = []
	for node in priest.get_tree().get_nodes_in_group(&"enemy"):
		var unit := node as Enemy
		if unit == null or unit.is_dead or unit.is_boss() or unit is DemonProp or unit.is_in_group(DemonRules.LIVING_ALTAR):
			continue
		if unit.spawn_grace or unit.is_in_spawn_zone or unit.in_hazard_room or unit.current_state == Enums.EnemyState.SPAWN:
			continue
		found.append(unit)
	return found


## Those within reach metres of the commander.
func demons_near(reach: float) -> Array[Enemy]:
	var who := priest.hero()
	if who == null:
		return []
	return demons().filter(func(unit: Enemy) -> bool: return unit._flat_distance_to(who) <= reach)


## The demon nearest to the commander, to be blown up beside it. An offerling is worth more alive.
func find_victim() -> Enemy:
	return _nearest(demons_near(priest.own().victim_reach), priest.hero())


## The demon to trade places with: the one nearest to the commander that stands on open floor away from the priest.
func find_double() -> Enemy:
	var fit := demons().filter(func(unit: Enemy) -> bool:
		var gap := priest._flat_distance_to(unit)
		if gap < priest.own().trade_least or gap > priest.own().trade_reach:
			return false
		var at := unit.global_position * Vector3(1.0, 0.0, 1.0)
		return absf(unit.global_position.y - priest.global_position.y) < LEVEL_GROUND \
				and DemonBoss._flat_length(priest.floor_spot(at) - at) < 0.6)
	return _nearest(fit, priest.hero())


func _nearest(units: Array[Enemy], to: Node3D) -> Enemy:
	var best: Enemy = null
	if to == null:
		return best
	for unit in units:
		if unit is RingOfferling:
			continue
		if best == null or unit._flat_distance_to(to) < best._flat_distance_to(to):
			best = unit
	return best


func _is_there(unit: Variant) -> bool:
	return is_instance_valid(unit) and not (unit as Enemy).is_dead


func mark_unit(unit: Node3D, metres: float, seconds: float) -> void:
	var ring := MARK.instantiate() as VictimMark
	priest.place(ring, unit.global_position)
	ring.follow(unit, metres, seconds)


## A circle goes with the demon it points at, and bursts with it. Slain in time, nothing bursts.
func _sacrifice(m: DemonBossMove) -> void:
	var chosen: Array[Enemy] = [find_victim()]
	priest.beat(0.0, func() -> void:
		priest.take_pose(m.pose, m.windup)
		if chosen[0] == null:
			return
		priest.face(chosen[0].global_position)
		mark_unit(chosen[0], m.size, m.windup)
		# Its life already runs to the priest, faster and faster, and it shows on it.
		priest.tie_thread(chosen[0], priest, m.windup, true)
		var offering := BloodOffering.new()
		priest.place(offering, chosen[0].global_position)
		offering.take(chosen[0], m.windup, priest.look_of_fx())
		priest.sound(&"vein_link", chosen[0].global_position))
	priest.beat(m.windup * 0.6, func() -> void:
		if _is_there(chosen[0]):
			priest.sound(&"squeeze", chosen[0].global_position))
	priest.beat(m.windup, func() -> void:
		priest.show_blow()
		if not _is_there(chosen[0]):
			return
		var at := chosen[0].global_position * Vector3(1.0, 0.0, 1.0)
		if not chosen[0].cull(&"SACRIFICED"):
			return
		priest.blast(DemonArea.circle(at, m.size), m, priest.sacrifice_factor())
		# What burst is drawn together again and runs back into the breast that asked for it.
		priest.drink_from(at, 0.75, 0.42, 4)
		BloodSpray.gather(priest.get_parent(), BloodSpray.Kind.DROP, at + Vector3.UP, m.size * 0.8, 0.5, 14, priest.look_of_fx())
		priest.sound(&"absorb")
		var rules := DemonRules.find(priest.get_tree())
		if rules != null:
			rules.drop_spot(at))
	priest.beat(m.windup + 0.45, func() -> void:
		if _is_there(chosen[0]):
			return
		priest.sound(&"heart_heavy")
		BloodWave.run(priest.get_parent(), priest.heart().global_position, BloodWave.Kind.THIN, 1.9, 0.4, priest.look_of_fx()))
	priest.hold(m.windup + m.recover)


## It and a demon melt to two clouds that cross over to each other's place; the ground where the priest comes out is hit.
## Slain in time, it stays where it is.
func _trade(m: DemonBossMove) -> void:
	var chosen: Array[Enemy] = [find_double()]
	priest.beat(0.0, func() -> void:
		priest.take_pose(m.pose, m.windup)
		if chosen[0] == null:
			return
		mark_unit(chosen[0], m.size, m.windup)
		mark_unit(priest, m.size, m.windup)
		priest.tie_thread(priest, chosen[0], m.windup - CLOUD_CROSS, true))
	priest.beat(maxf(m.windup - CLOUD_CROSS - CLOUD_CLOSE, 0.0), func() -> void:
		if not _is_there(chosen[0]):
			return
		var from := priest.feet()
		var to := chosen[0].global_position * Vector3(1.0, 0.0, 1.0)
		var look := priest.look_of_fx()
		priest.melt(CLOUD_CLOSE * 1.3)
		priest.keep(BloodCloud.carry(priest.get_parent(), from, to, PRIEST_CLOUD, CLOUD_CLOSE, CLOUD_CROSS, CLOUD_OPEN, CLOUD_BOW, look))
		var small := BloodCloud.carry(priest.get_parent(), to, from, DEMON_CLOUD, CLOUD_CLOSE, CLOUD_CROSS, CLOUD_OPEN, CLOUD_BOW, look)
		small.hide_in_it(chosen[0].get_node_or_null(^"Model") as Node3D)
		priest.keep(small))
	priest.beat(m.windup, func() -> void:
		priest.show_blow()
		# Its breast is there first, then the rest of it.
		priest.take_shape(0.5)
		if not _is_there(chosen[0]):
			return
		var from := priest.global_position
		var to := priest.floor_spot(chosen[0].global_position)
		chosen[0].global_position = Vector3(from.x, chosen[0].global_position.y, from.z)
		priest.global_position = Vector3(to.x, from.y, to.z)
		priest.reset_physics_interpolation()
		chosen[0].reset_physics_interpolation()
		var who := priest.hero()
		if who != null:
			priest.face(who.global_position)
		priest.blast(DemonArea.circle(priest.feet(), m.size), m)
		# Where it stood only a thin ring is left, and closes: nothing is hit there.
		var left := Vector3(from.x, 0.0, from.z)
		BloodWave.run(priest.get_parent(), left, BloodWave.Kind.THIN, m.size * 0.8, 0.7, priest.look_of_fx(), 0.0, true)
		BloodSpray.throw(priest.get_parent(), BloodSpray.Kind.MIST, left + Vector3.UP * 0.3, Vector3.UP, 4, priest.look_of_fx(), 1.2, 80.0, 0.8))
	priest.hold(m.windup + m.recover)
#endregion


#region Offerlings and the altar
func offerlings_alive() -> int:
	var alive: Array[Enemy] = []
	for unit: Variant in _offerlings:
		if _is_there(unit):
			alive.append(unit)
	_offerlings = alive
	return alive.size()


## Its blood runs over the ground and draws three circles; hands feel about in them; then those they belong to come up.
func _call_offerlings(m: DemonBossMove) -> void:
	var spots: Array[Vector3] = []
	var turn := priest._ai_roll() * TAU
	priest.beat(0.0, func() -> void:
		priest.take_pose(m.pose, m.windup)
		for i in m.count:
			spots.append(priest.open_spot(priest.feet(), priest.own().offering_distance, turn + TAU * i / m.count))
			priest.mark(DemonArea.circle(spots[i], RISE_RADIUS), m.windup)
			var circle := priest.lay_circle(spots[i], CALL_CIRCLE, m.windup + 1.0, CIRCLE, 0.2)
			circle.write(CALL_CIRCLE, m.windup * 0.7, m.windup + 1.0)
			priest.tie_thread(priest, circle, m.windup + 0.45)
			var hands := BuriedHands.new()
			priest.place(hands, spots[i])
			hands.reach(CALL_CIRCLE * 0.7, m.windup * 1.1))
	priest.beat(m.windup, func() -> void:
		priest._marks.clear()
		priest.show_blow()
		for spot in spots:
			_raise_offerling(spot)
		priest.feel(m.id, false, priest.feet()))
	priest.hold(m.windup + m.recover)


func _raise_offerling(at: Vector3) -> void:
	var unit := priest.raise(OFFERLING, at) as RingOfferling
	if unit == null:
		return
	unit.keeper = priest
	unit.touch = priest.own().offering_touch
	unit.offered.connect(_on_offered)
	_offerlings.append(unit)
	GroundRiser.lift(unit.get_node(^"Model").get_child(0) as Node3D, OFFERLING_DEPTH, RISE_TIME)
	priest.burst(DemonArea.circle(unit.global_position * Vector3(1.0, 0.0, 1.0), RISE_RADIUS))
	priest.sound(&"corpse_rise", unit.global_position)
	priest.sound(&"corpse_breath", unit.global_position)


## One reached the ring and died there.
func _on_offered(at: Vector3) -> void:
	priest.heal_core(roundi(priest.max_core_hp * priest.own().offering_heal * priest.sacrifice_factor()))
	priest.sound(&"absorb")
	priest.drink_from(at, 0.7, 0.34, 2)


func _raise_altar(m: DemonBossMove) -> void:
	var spots: Array[DemonArea] = []
	# To one side of the line between it and the commander, not in the way of the fight.
	var side := PI * 0.5 * (1.0 if priest._ai_roll() < 0.5 else -1.0)
	priest.beat(0.0, func() -> void:
		priest.take_pose(m.pose, m.windup)
		var turn := priest.rotation.y + PI + side
		spots.append(DemonArea.circle(priest.open_spot(priest.feet(), priest.own().altar_distance, turn), m.size))
		priest.mark(spots[0], m.windup)
		# Veins run out under the place like roots, and all its blood to the middle.
		priest.lay_circle(spots[0].origin, ALTAR_CIRCLE, m.windup + 1.4, ROOTS, 0.3).write(ALTAR_CIRCLE, m.windup * 0.8, m.windup + 1.4)
		BloodSpray.gather(priest.get_parent(), BloodSpray.Kind.DROP, spots[0].origin + Vector3.UP * 0.2, ALTAR_CIRCLE, m.windup * 0.8, 14, priest.look_of_fx(), true))
	priest.beat(m.windup, func() -> void:
		priest._marks.clear()
		priest.land(spots[0], m)
		priest.sound(&"altar_rise", spots[0].origin)
		if priest.own().altar_scene == null:
			return
		priest.altar = priest.own().altar_scene.instantiate() as DemonProp
		priest.place(priest.altar, spots[0].origin)
		priest.altar.broken.connect(_on_altar_broken.bind(priest.altar))
		var link := priest._thread_scene.instantiate() as BloodThread
		priest.place(link, spots[0].origin)
		link.tie(priest.altar, priest, INF, priest.look_of_fx())
		# Under the altar itself, to go with it.
		var circle := priest.DRAIN.instantiate() as RiteRing
		circle.name = "Circle"
		circle.material_override = CIRCLE
		priest.altar.add_child(circle)
		circle.position.y = 0.055
		circle.open(ALTAR_CIRCLE * 0.66, INF, 0.4))
	# It stands: the shield closes over the priest.
	priest.beat(m.windup + minf(m.recover, 0.85), func() -> void:
		if not priest.is_shielded():
			return
		priest.sound(&"shield_form")
		BloodWave.run(priest.get_parent(), spots[0].origin, BloodWave.Kind.THIN, ALTAR_CIRCLE, 0.45, priest.look_of_fx()))
	priest.hold(m.windup + m.recover)


func _on_altar_broken(which: DemonProp) -> void:
	var at := which.global_position * Vector3(1.0, 0.0, 1.0)
	priest.throw_up(DemonArea.circle(at, 1.6), 1.0)
	BloodSpray.throw(priest.get_parent(), BloodSpray.Kind.FLESH, at + Vector3.UP, Vector3.UP, 12, priest.look_of_fx(), 7.0, 70.0, 0.6)
	priest.sound(&"body_burst", at)
	priest.feel(&"altar_broken", true, at)
#endregion


#region Black spots
func has_spots() -> bool:
	var rules := DemonRules.find(priest.get_tree())
	var who := priest.hero()
	return rules != null and who != null and rules.nearest_spot(who.global_position, priest.own().spot_reach) != null


## Every black spot near the commander is used up: a hand comes out of it and takes hold of whoever stands there.
func _grasp(m: DemonBossMove) -> void:
	var areas: Array[DemonArea] = []
	priest.beat(0.0, func() -> void:
		priest.take_pose(m.pose, m.windup)
		for at in _take_spots():
			areas.append(DemonArea.circle(at, m.size))
			priest.mark(areas[-1], m.windup)
			var portal := priest.keep(BloodPortal.tear(priest.get_parent(), at, m.size, m.windup * 0.5, m.windup + HAND_STAYS + 0.55)) as BloodPortal
			var hand := HAND.instantiate() as BloodMover
			# Each from a side of its own, so that they do not come down as one.
			var turn := portal.rotation.y
			var back := Vector3(sin(turn), 0.0, cos(turn)) * HAND_BACK
			hand.rotation.y = turn
			priest.place(hand, at - back)
			hand.go(at - back + Vector3.DOWN * HAND_DEPTH, at - back, m.windup * 0.3, m.windup * 0.7)
			hand.linger = HAND_STAYS
			BloodSpray.gather(priest.get_parent(), BloodSpray.Kind.SOUL, at + Vector3.UP * 0.2, m.size, m.windup * 0.6, 8, VOID_LOOK, true)
		if not areas.is_empty():
			priest.sound(&"void_emerge", areas[0].origin))
	priest.beat(m.windup, func() -> void:
		priest._marks.clear()
		priest.show_blow()
		var before := Heroes.hp_of_all(priest.get_tree())
		var blow := priest.strike_of(m.power)
		for area in areas:
			blow.spared.append_array(blow.land_in(priest.get_tree(), area))
			BloodWave.run(priest.get_parent(), area.origin, BloodWave.Kind.THIN, area.reach * 1.15, 0.36, VOID_LOOK)
			DemonDust.puff(priest.get_parent(), area, VOID_LOOK, 0.8)
		if not areas.is_empty():
			priest.sound(&"void_slam", areas[0].origin)
		var held := Heroes.wounded_since(before)
		for who in held:
			priest._afflict(who, m)
		if not areas.is_empty():
			priest.feel(m.id, not held.is_empty(), held[0].global_position if not held.is_empty() else areas[0].origin))
	priest.beat(m.windup + HAND_STAYS, func() -> void:
		if not areas.is_empty():
			priest.sound(&"void_close", areas[0].origin))
	priest.hold(m.windup + m.recover)


func _take_spots() -> Array[Vector3]:
	var found: Array[Vector3] = []
	var rules := DemonRules.find(priest.get_tree())
	var who := priest.hero()
	while rules != null and who != null and found.size() < MOST_HANDS:
		var spot := rules.nearest_spot(who.global_position, priest.own().spot_reach)
		if spot == null:
			break
		found.append(spot.global_position * Vector3(1.0, 0.0, 1.0))
		rules.take_spot(spot)
	return found
#endregion


#region The seal and the last rite
func _lay_seal(m: DemonBossMove) -> void:
	priest.beat(0.0, func() -> void:
		priest.take_pose(m.pose, m.windup)
		var who := priest.hero()
		if who == null:
			return
		priest.seal = _seal_scene.instantiate() as DeathSeal
		priest.place(priest.seal, who.global_position)
		priest.seal.lay(priest, who, m)
		EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.death_seal",
				{"kills": priest.own().seal_kills, "hits": priest.own().seal_hits})
		priest.tie_thread(priest, who, m.windup))
	for i in SEAL_SIGNS:
		priest.beat(m.windup * i / SEAL_SIGNS, func() -> void:
			if priest.is_sealing():
				priest.sound(&"seal_sign", priest.seal.global_position, 0.8 + 0.06 * i))
	priest.beat(m.windup, func() -> void:
		priest.show_blow()
		EventBus.sfx_requested.emit(&"war_horn", priest.global_position, -1))
	priest.hold(m.windup + m.recover)


## Pulse after pulse out of its own blood, each heavier than the one before. Each shows its first band during the wind-up.
func _last_rite(m: DemonBossMove) -> void:
	priest.beat(0.0, func() -> void:
		priest.bleeding = true
		priest.take_pose(m.pose, m.windup)
		# Whatever blood is near is drawn into its breast.
		BloodSpray.gather(priest.get_parent(), BloodSpray.Kind.DROP, priest.heart().global_position, 4.5, m.windup * 0.9, 26, priest.look_of_fx())
		BloodSpray.gather(priest.get_parent(), BloodSpray.Kind.DUST, priest.feet() + Vector3.UP * 0.6, 5.0, m.windup, 14, priest.look_of_fx(), true)
		var circle := priest.lay_circle(priest.feet(), priest.own().ring_radius, m.windup + m.gap * (m.hits - 1) + 0.6, CIRCLE, 0.4)
		circle.write(priest.own().ring_radius, m.windup * 0.8, m.windup + m.gap * (m.hits - 1) + 0.6))
	priest.beat(m.windup * 0.5, func() -> void: priest.sound(&"heart_heavy", Vector3.INF, 0.7))
	for i in m.hits:
		priest.beat(m.gap * i, func() -> void:
			var pulse := _pulse_scene.instantiate() as BloodPulse
			priest.place(pulse, priest.feet())
			pulse.start(priest, m, m.windup, i * (BloodPulse.KINDS - 1) / maxi(m.hits - 1, 1)))
		priest.beat(m.windup + m.gap * i, func() -> void:
			priest.show_blow()
			_let_go_pulse(m, i))
	priest.hold(m.windup + m.gap * (m.hits - 1) + m.recover)


func _let_go_pulse(m: DemonBossMove, i: int) -> void:
	var last := i == m.hits - 1
	priest.feel(&"rite_last" if last else &"rite_pulse", last, priest.feet(), 1.0 + 0.14 * i)
	priest.sound(&"rite_final" if last else &"rite_pulse", Vector3.INF, 1.0 - 0.07 * i, 1.5 * i)
	var look := priest.look_of_fx()
	var heart := priest.heart().global_position
	BloodSpray.throw(priest.get_parent(), BloodSpray.Kind.DROP, heart, Vector3.UP, 8 + 4 * i, look, 7.0 + i, 70.0, 0.3)
	BloodWave.run(priest.get_parent(), heart, BloodWave.Kind.THIN if i < 2 else BloodWave.Kind.THORN, 1.8 + 0.5 * i, 0.35, look)
#endregion
