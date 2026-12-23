class_name HierophantRites
extends RefCounted
## The moves of the Sacrifice Hierophant that use the field round it: demons it blows up, calls or trades places with,
## the altar, the black spots, the seal of death and the last rite. It lays out the beats of those moves on the
## priest; whatever they put down belongs to the priest.

const MARK := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/victim_mark.tscn")
const OFFERLING := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/ring_offerling.tscn")
const HAND := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/shadow_hand.tscn")
const SEAL := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/death_seal.tscn")
const PULSE := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/blood_pulse.tscn")
const BloodBloom := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/blood_bloom.gd")
const RiteRing := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/rite_ring.gd")
const GroundRiser := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/ground_riser.gd")
const CIRCLE := preload("res://art/materials/demon_hierophant_circle.tres")
const SPOT := preload("res://art/materials/demon_hierophant_spot.tres")
## The most black spots one call wakes.
const MOST_HANDS := 10
## Game seconds a hand grips before it sinks again.
const HAND_STAYS := 0.6
## Metres off the priest's own height a demon may stand at: one on a pillar is out of its reach.
const LEVEL_GROUND := 0.8
## Metres round an offerling's place that are marked before it rises.
const RISE_RADIUS := 0.8
## Metres under the ground an offerling and the altar come up from, and the game seconds it takes them.
const OFFERLING_DEPTH := 1.8
const ALTAR_DEPTH := 2.8
const RISE_TIME := 0.45
## Metres of the circle that lights under what it called.
const CALL_CIRCLE := 1.3
const ALTAR_CIRCLE := 1.7
## Width and height of the clouds that hide a trade of places, round the priest and round the demon.
const PRIEST_CLOUD := Vector2(6.5, 8.5)
const DEMON_CLOUD := Vector2(3.4, 4.2)

var priest: SacrificeHierophant
var _offerlings: Array[Enemy] = []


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


func _mark_unit(unit: Node3D, metres: float, seconds: float) -> void:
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
		_mark_unit(chosen[0], m.size, m.windup)
		# Its life already runs to the priest, and draws together into a core.
		priest.tie_thread(chosen[0], priest, m.windup)
		priest._charges.append(DemonCharge.gather(chosen[0], m.windup, priest.look_of_fx(), 2.0, Vector3.UP * 1.2)))
	priest.beat(m.windup, func() -> void:
		priest.show_blow()
		if not _is_there(chosen[0]):
			return
		var at := chosen[0].global_position * Vector3(1.0, 0.0, 1.0)
		if not chosen[0].cull(&"SACRIFICED"):
			return
		priest.blast(DemonArea.circle(at, m.size), m, priest.sacrifice_factor())
		priest.drink_from(at, 0.6, 0.55)
		var rules := DemonRules.find(priest.get_tree())
		if rules != null:
			rules.drop_spot(at))
	priest.hold(m.windup + m.recover)


## It and a demon take each other's place; the ground where it comes out is hit. Slain in time, it stays where it is.
func _trade(m: DemonBossMove) -> void:
	var chosen: Array[Enemy] = [find_double()]
	priest.beat(0.0, func() -> void:
		priest.take_pose(m.pose, m.windup)
		if chosen[0] == null:
			return
		_mark_unit(chosen[0], m.size, m.windup)
		_mark_unit(priest, m.size, m.windup)
		priest.tie_thread(priest, chosen[0], m.windup))
	priest.beat(maxf(m.windup - BloodBloom.closing_time(), 0.0), func() -> void:
		if not _is_there(chosen[0]):
			return
		_cloud_over(priest.feet(), PRIEST_CLOUD)
		_cloud_over(chosen[0].global_position, DEMON_CLOUD))
	priest.beat(m.windup, func() -> void:
		priest.show_blow()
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
		# Where it stood only a low ring is left: nothing is hit there.
		var ring := BloodBloom.waves(m.size, 1, priest.look_of_fx())
		priest.get_parent().add_child(ring)
		ring.global_position = Vector3(from.x, 0.1, from.z))
	priest.hold(m.windup + m.recover)


## Closes over a body just before it is moved.
func _cloud_over(at: Vector3, size: Vector2) -> void:
	var cloud := BloodBloom.cloud(size, priest.look_of_fx())
	priest.place(cloud, at)
	cloud.position.y = size.y * 0.45
#endregion


#region Offerlings and the altar
func offerlings_alive() -> int:
	var alive: Array[Enemy] = []
	for unit: Variant in _offerlings:
		if _is_there(unit):
			alive.append(unit)
	_offerlings = alive
	return alive.size()


func _call_offerlings(m: DemonBossMove) -> void:
	var spots: Array[Vector3] = []
	var turn := priest._ai_roll() * TAU
	priest.beat(0.0, func() -> void:
		priest.take_pose(m.pose, m.windup)
		for i in m.count:
			spots.append(priest.open_spot(priest.feet(), priest.own().offering_distance, turn + TAU * i / m.count))
			priest.mark(DemonArea.circle(spots[i], RISE_RADIUS), m.windup))
	priest.beat(m.windup, func() -> void:
		priest._marks.clear()
		priest.show_blow()
		priest._sound_blow()
		for spot in spots:
			_raise_offerling(spot))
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
	priest.lay_circle(unit.global_position, CALL_CIRCLE, 1.0, CIRCLE)
	priest.burst(DemonArea.circle(unit.global_position * Vector3(1.0, 0.0, 1.0), RISE_RADIUS))


## One reached the ring and died there.
func _on_offered(at: Vector3) -> void:
	priest.heal_core(roundi(priest.max_core_hp * priest.own().offering_heal * priest.sacrifice_factor()))
	EventBus.sfx_requested.emit(&"heal_start", priest.global_position, -1)
	priest.drink_from(at, 0.7, 0.4)


func _raise_altar(m: DemonBossMove) -> void:
	var spots: Array[DemonArea] = []
	# To one side of the line between it and the commander, not in the way of the fight.
	var side := PI * 0.5 * (1.0 if priest._ai_roll() < 0.5 else -1.0)
	priest.beat(0.0, func() -> void:
		priest.take_pose(m.pose, m.windup)
		var turn := priest.rotation.y + PI + side
		spots.append(DemonArea.circle(priest.open_spot(priest.feet(), priest.own().altar_distance, turn), m.size))
		priest.mark(spots[0], m.windup))
	priest.beat(m.windup, func() -> void:
		priest._marks.clear()
		priest.land(spots[0], m)
		if priest.own().altar_scene == null:
			return
		priest.altar = priest.own().altar_scene.instantiate() as DemonProp
		priest.place(priest.altar, spots[0].origin)
		priest.altar.broken.connect(_on_altar_broken.bind(priest.altar))
		var link := priest.THREAD.instantiate() as BloodThread
		priest.place(link, spots[0].origin)
		link.tie(priest.altar, priest, INF, priest.look_of_fx())
		GroundRiser.lift(priest.altar.get_node(^"Model").get_child(0) as Node3D, ALTAR_DEPTH, RISE_TIME)
		# Under the altar itself, to go with it.
		var circle := priest.DRAIN.instantiate() as RiteRing
		circle.name = "Circle"
		circle.material_override = CIRCLE
		priest.altar.add_child(circle)
		circle.position.y = 0.055
		circle.open(ALTAR_CIRCLE, INF, RISE_TIME))
	priest.hold(m.windup + m.recover)


func _on_altar_broken(which: DemonProp) -> void:
	priest.throw_up(DemonArea.circle(which.global_position * Vector3(1.0, 0.0, 1.0), 1.4), 1.0)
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
			var hand := HAND.instantiate() as BloodMover
			priest.place(hand, at)
			hand.go(at + Vector3.DOWN * 2.6, at, m.windup * 0.85, m.windup * 0.15)
			hand.linger = HAND_STAYS
			priest.lay_circle(at, m.size, m.windup + HAND_STAYS + hand.sink_time, SPOT, m.windup * 0.7))
	priest.beat(m.windup, func() -> void:
		priest._marks.clear()
		priest.show_blow()
		priest._sound_blow()
		var who := priest.hero()
		var before := priest._hero_hp(who)
		var blow := priest.strike_of(m.power)
		for area in areas:
			blow.spared.append_array(blow.land_in(priest.get_tree(), area))
			DemonImpact.play(priest.get_parent(), area, priest.look_of_fx(), m.strength)
		if who != null and priest._hero_hp(who) < before:
			priest._afflict(who, m))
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
		priest.seal = SEAL.instantiate() as DeathSeal
		priest.place(priest.seal, who.global_position)
		priest.seal.lay(priest, who, m)
		EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.death_seal",
				{"kills": priest.own().seal_kills, "hits": priest.own().seal_hits})
		priest.tie_thread(priest, who, m.windup))
	priest.beat(m.windup, func() -> void:
		priest.show_blow()
		EventBus.sfx_requested.emit(&"war_horn", priest.global_position, -1))
	priest.hold(m.windup + m.recover)


## Pulse after pulse out of its own blood. Each shows its first band during the wind-up.
func _last_rite(m: DemonBossMove) -> void:
	priest.beat(0.0, func() -> void:
		priest.bleeding = true
		priest.take_pose(m.pose, m.windup))
	for i in m.hits:
		priest.beat(m.gap * i, func() -> void:
			var pulse := PULSE.instantiate() as BloodPulse
			priest.place(pulse, priest.feet())
			pulse.start(priest, m, m.windup))
	priest.beat(m.windup, func() -> void:
		priest.show_blow()
		priest.shake_by(m))
	priest.hold(m.windup + m.gap * (m.hits - 1) + m.recover)
#endregion
