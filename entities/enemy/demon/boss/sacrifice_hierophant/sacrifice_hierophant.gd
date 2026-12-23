class_name SacrificeHierophant
extends DemonBoss
## A demon priest that feeds on sacrifice: of the demons round it, of the commander's blood, at last of its own.
## - it stands in its ring of sacrifice and lets the commander come; from the second stage on it walks the field and
##   takes the ring along; in the third it bleeds itself for the last rite
## - it uses up the demons near the commander, so clearing them takes its moves away (HierophantRites)
## What outlives the move that made it (orbs, the chain, the altar, the seal) is put down with place(), and goes when
## a move is cut or the boss dies.

const ORB := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/blood_orb.tscn")
const CHAIN := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/blood_chain.tscn")
const DROP := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/blood_drop.tscn")
const DRAIN := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/drain_ring.tscn")
const RiteRing := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/rite_ring.gd")
const THREAD := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/blood_thread.tscn")
## The moves the Dark Seals make stronger.
const SACRIFICES: Array[StringName] = [&"sacrifice_demon", &"call_offerlings", &"ring_of_sacrifice", &"last_rite"]
const ORB_RADIUS := 0.6
## Metres above its head the orbs hang while it calls them.
const ORB_HEIGHT := 4.4
## Metres a drop of blood falls from.
const DROP_HEIGHT := 12.0
## Game seconds the thread of one beat of the ring lasts: nearly to the next beat.
const DRAIN_THREAD := 0.55
## Metres of open floor round a place something is set down at.
const SPOT_ROOM := 1.0
## Metres the chain leaves between the boss and a commander it drags in.
const CHAIN_ROOM := 2.0
## Where energy gathers on its parts, each in the part's own space: its two hands, the blade, the heart in its chest.
const HAND_L := Vector3(-0.2, -1.9, 0.0)
const HAND_R := Vector3(0.2, -1.9, 0.0)
const BLADE := Vector3(0.75, 2.6, 0.9)
const HEART := Vector3(0.0, 0.7, 1.0)
## Metres above the ground the trail of the scythe runs at, and how deep it is.
const REAP_HEIGHT := 1.1
const REAP_BAND := 1.5

## A blow of the commander or a tower fell on the shell its altar gives it, from that side.
signal shell_struck(way: Vector3)

var rites := HierophantRites.new(self)
## The altar that shields it, null when none stands.
var altar: DemonProp
## The seal on the commander, null when none runs.
var seal: DeathSeal
## True while it bleeds itself for the last rite.
var bleeding := false

var _blood_owed := 0.0

@onready var _ring := %Ring as Node3D


func _ready() -> void:
	super()
	_ring.scale = Vector3(own().ring_radius * 2.0, 1.0, own().ring_radius * 2.0)


## The numbers of its own; plain defaults for one built without them.
func own() -> SacrificeHierophantData:
	var mine := data as SacrificeHierophantData
	return mine if mine != null else SacrificeHierophantData.new()


## What the Dark Seals make of a sacrifice.
func sacrifice_factor() -> float:
	return 1.0 + own().notch_bonus * clampi(notches, 0, own().notch_cap)


#region Choice
func _may_use(m: DemonBossMove, gap: float) -> bool:
	if not super(m, gap):
		return false
	match m.id:
		&"sacrifice_demon":
			return rites.find_victim() != null
		&"call_offerlings":
			return wants_blood() and rites.offerlings_alive() + m.count <= own().offering_most
		&"raise_altar":
			return not is_shielded()
		&"blood_chain":
			return not placed().any(func(thing: Node) -> bool: return thing is BloodChain)
		&"trade_lives":
			return rites.find_double() != null
		&"grasp_spots":
			return rites.has_spots()
		&"death_seal":
			return not is_sealing() and rites.demons_near(own().seal_reach).size() >= own().seal_demons
	return true


## In the first stage it keeps to its ring as long as the commander is within its reach.
func _walk_to(target: Node3D) -> void:
	if stage == 1 and _is_hero(target) and gap_to(target) <= own().stand_reach:
		_turn_toward_target(get_physics_process_delta_time())
		return
	super(target)


func _on_stage(_new_stage: int) -> void:
	EventBus.sfx_requested.emit(&"war_horn", global_position, -1)
	EventBus.screen_shake_requested.emit(0.7, &"boss")


func perform(m: DemonBossMove, target: Node3D) -> void:
	_lay_out(m, target)
	# strike() shows the wind-up of the scythe itself.
	if m.id != &"blood_scythe":
		beat(0.0, func() -> void: show_windup(m, null))


func _lay_out(m: DemonBossMove, target: Node3D) -> void:
	if rites.perform(m, target):
		return
	match m.id:
		&"blood_orbs": _throw_orbs(m, target)
		&"blood_chain": _cast_chain(m, target)
		&"ring_of_sacrifice": _drain(m)
		&"blood_rain": _rain(m, target)
		_: super.perform(m, target)


func show_windup(m: DemonBossMove, _area: DemonArea) -> void:
	match m.id:
		&"blood_scythe":
			charge_on("Weapon", m.windup, 1.5, BLADE)
		&"sacrifice_demon", &"blood_chain", &"death_seal":
			charge_on("ArmL", m.windup, 1.3, HAND_L)
		&"last_rite":
			charge_on("Body", m.windup, 2.4, HEART)
		_:
			charge_on("ArmL", m.windup, 1.0, HAND_L)
			charge_on("ArmR", m.windup, 1.0, HAND_R)


func show_hit(m: DemonBossMove, area: DemonArea) -> void:
	if m.id != &"blood_scythe":
		return
	# From its right to its left, as the arm goes.
	DemonSweep.arc(get_parent(), area.origin + Vector3.UP * REAP_HEIGHT, area.way, area.reach, -area.arc_deg, look_of_fx(), 0.16, REAP_BAND)
#endregion


#region Its own blood magic
## Three orbs gather over it, then go after the target one by one.
func _throw_orbs(m: DemonBossMove, target: Node3D) -> void:
	var orbs: Array[BloodOrb] = []
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		for i in m.count:
			var orb := ORB.instantiate() as BloodOrb
			orb.whirl_way = 1.0 if i % 2 == 0 else -1.0
			place(orb, feet())
			var side := _facing().cross(Vector3.UP) * (i - (m.count - 1) * 0.5) * 1.5
			orb.gather(feet() + side + Vector3.UP * ORB_HEIGHT, m.windup)
			orbs.append(orb))
	for i in m.count:
		beat(m.windup + m.gap * i, func() -> void:
			if not is_instance_valid(target) or not is_instance_valid(orbs[i]):
				return
			show_blow()
			EventBus.sfx_requested.emit(&"enemy_siege", global_position, -1)
			var blow := strike_of(m.power)
			spare_towers(blow)
			orbs[i].hunt(target, self, m.size, blow))
	hold(m.windup + m.gap * m.count + m.recover)


## A thread runs out to the commander; if it is still near as the thread gets there it is tied for some seconds.
func _cast_chain(m: DemonBossMove, target: Node3D) -> void:
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		var chain := CHAIN.instantiate() as BloodChain
		place(chain, feet())
		chain.cast(self, target, m))
	beat(m.windup, func() -> void:
		show_blow()
		EventBus.sfx_requested.emit(&"enemy_siege", global_position, -1))
	hold(m.windup + m.recover)


## What the chain does each time the commander is past its end. True when it bled.
func yank(who: Node3D, m: DemonBossMove) -> bool:
	if not blast_hero(who, m, 1.0):
		return false
	var way := clampf(_flat_distance_to(who) - m.size + 1.0, 0.0, _flat_distance_to(who) - CHAIN_ROOM)
	if way > 0.0:
		who.call(&"apply_pull", global_position, way * 2.0 / PULL_TIME, PULL_TIME)
	return true


## The ring round it burns: on every beat whoever stands inside bleeds, and the boss takes as much for itself.
func _drain(m: DemonBossMove) -> void:
	var ground: Array[DemonArea] = []
	var rings: Array[RiteRing] = []
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		ground.append(DemonArea.circle(feet(), m.size))
		mark(ground[0], m.windup))
	beat(m.windup, func() -> void:
		_marks.erase(ground[0])
		var ring := DRAIN.instantiate() as RiteRing
		rings.append(ring)
		place(ring, feet())
		ring.global_position.y = 0.06
		ring.open(m.size, INF)
		show_blow()
		take_pose(m.pose, 0.3)
		_sound_blow())
	for i in floori(m.duration / m.gap):
		beat(m.windup + m.gap * i, func() -> void: _drain_beat(ground[0], m))
	beat(m.windup + m.duration, func() -> void: rings[0].close())
	hold(m.windup + m.duration + m.recover)


func _drain_beat(ground: DemonArea, m: DemonBossMove) -> void:
	var who := hero()
	var before := _hero_hp(who)
	var blow := strike_of(m.power * sacrifice_factor())
	blow.is_dot = true
	blow.land_in(get_tree(), ground)
	var taken := before - _hero_hp(who)
	if taken <= 0:
		return
	tie_thread(who, self, DRAIN_THREAD)
	heal_core(taken)


## Marked circles over and round the target, each with a drop on its way down to it.
func _rain(m: DemonBossMove, target: Node3D) -> void:
	beat(0.0, func() -> void: take_pose(m.pose, m.windup))
	var turn := _ai_roll() * TAU
	for i in m.count:
		var start := m.gap * i
		var marked: Array[DemonArea] = []
		beat(start, func() -> void:
			var at := aim_point(target)
			# Every third drop is meant for where the commander stands by then, the others for where it may run to.
			if i % 3 != 0:
				at += Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * i / m.count) * own().rain_ring
			marked.append(DemonArea.circle(floor_spot(at), m.size))
			mark(marked[0], m.windup)
			var drop := DROP.instantiate() as BloodMover
			place(drop, marked[0].origin)
			drop.go(marked[0].origin + Vector3.UP * DROP_HEIGHT, marked[0].origin, m.windup * 0.5, m.windup * 0.5))
		beat(start + m.windup, func() -> void:
			_marks.erase(marked[0])
			blast(marked[0], m))
	beat(m.windup, show_blow)
	hold(m.windup + m.gap * (m.count - 1) + m.recover)
#endregion


#region Helpers
## A blow that is not thrown by its arms: it leaves the pose of the running move alone. True when the commander bled.
func blast(area: DemonArea, m: DemonBossMove, factor: float = 1.0) -> bool:
	var who := hero()
	var before := _hero_hp(who)
	var blow := strike_of(m.power * factor)
	blow.push = m.push
	blow.land_in(get_tree(), area)
	burst(area)
	EventBus.sfx_requested.emit(&"enemy_siege", area.origin, -1)
	shake_by(m)
	var bled := who != null and _hero_hp(who) < before
	if bled:
		_afflict(who, m)
	return bled


## Hurts the commander alone, wherever it stands. True when it bled.
func blast_hero(who: Node3D, m: DemonBossMove, factor: float) -> bool:
	var before := _hero_hp(who)
	var blow := strike_of(m.power * factor)
	spare_towers(blow)
	blow.spared.append(get_tree().get_first_node_in_group(&"fortress") as Node3D)
	blow.land(get_tree(), who.global_position * Vector3(1.0, 0.0, 1.0), 0.3)
	return _hero_hp(who) < before


func spare_towers(blow: DemonStrike) -> void:
	for node in get_tree().get_nodes_in_group(&"tower"):
		blow.spared.append(node as Node3D)


func tie_thread(from: Node3D, to: Node3D, seconds: float) -> void:
	var thread := THREAD.instantiate() as BloodThread
	place(thread, feet())
	thread.tie(from, to, seconds, look_of_fx())


## A stream of life from a point to its chest, with nobody left at the point.
func drink_from(at: Vector3, seconds: float, thickness: float) -> void:
	var source := Node3D.new()
	get_parent().add_child(source)
	source.global_position = at
	var stream := DemonBeam.link(get_parent(), source, self, look_of_fx(), seconds, thickness)
	stream.set_lifts(Vector3.UP, Vector3.UP * BloodThread.PRIEST_HEIGHT)
	# The stream keeps the point.
	source.queue_free()


## burst() for something that goes off on its own, whatever move runs by then.
func throw_up(area: DemonArea, strength: float) -> void:
	var spikes := BURST.instantiate() as DemonBurst
	get_parent().add_child(spikes)
	spikes.burst(area, boss().blow_material, look_of_fx(), strength)


## Shakes the screen as hard as the move says, for a blow that _sound_blow() does not sound.
func shake_by(m: DemonBossMove) -> void:
	if m.shake > 0.0:
		EventBus.screen_shake_requested.emit(m.shake, &"boss")


## A circle of its magic on the ground, gone after its time.
func lay_circle(at: Vector3, metres: float, seconds: float, material: Material, grow: float = 0.25) -> void:
	var ring := DRAIN.instantiate() as RiteRing
	ring.name = "Circle"
	ring.material_override = material
	place(ring, at)
	ring.global_position.y = 0.055
	ring.open(metres, seconds, grow)


func remove_thing(thing: Node) -> void:
	if thing is Enemy:
		(thing as Enemy).cull(&"BOSS_GONE")
	else:
		thing.queue_free()


## Open ground that many metres from a point and in sight of it, with some room round it, looked for all the way
## round from a turn on.
func open_spot(middle: Vector3, distance: float, turn: float) -> Vector3:
	for i in 12:
		var way := Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * i / 12.0)
		var at := (middle + way * distance) * Vector3(1.0, 0.0, 1.0)
		var spot := floor_spot(at)
		if _flat_length(spot - at) < 0.3 and _has_room(spot, way) and _is_in_sight(middle, spot):
			return spot
	return floor_spot(middle + Vector3.FORWARD.rotated(Vector3.UP, turn) * distance)


func _has_room(spot: Vector3, way: Vector3) -> bool:
	for side: Vector3 in [way, way.cross(Vector3.UP), -way.cross(Vector3.UP)]:
		var edge := spot + side * SPOT_ROOM
		if _flat_length(floor_spot(edge) - edge) > 0.3:
			return false
	return true


func _is_in_sight(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from * Vector3(1.0, 0.0, 1.0) + Vector3.UP, to + Vector3.UP, Tower.SHOT_BLOCKER_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
#endregion


#region Blood given and taken
## Whether an offering would do it any good. Nothing mends its armour, so not while that is up.
func wants_blood() -> bool:
	return current_phase == Enums.BossPhase.EXPOSED and current_core_hp < max_core_hp


## Gives back HP to the core, never past its maximum. The armour does not grow again.
func heal_core(amount: int) -> void:
	if is_dead or not wants_blood():
		return
	_set_core(mini(max_core_hp, current_core_hp + amount))


func _set_core(amount: int) -> void:
	current_core_hp = amount
	health.hp = current_core_hp
	health.hp_changed.emit(health.hp, health.max_hp)
	EventBus.boss_hp_changed.emit(current_armor_hp, current_core_hp, _get_phase_name())


## Its own blood for the last rite, a little every tick, and never the last of it.
func _bleed(delta: float) -> void:
	if current_phase != Enums.BossPhase.EXPOSED:
		return
	var whole := max_armor_hp + max_core_hp
	_blood_owed += own().rite_bleed * whole * delta
	var drops := floori(_blood_owed)
	_blood_owed -= drops
	var least := maxi(1, ceili(own().rite_floor * whole))
	if drops > 0 and current_core_hp > least:
		_set_core(maxi(least, current_core_hp - drops))


func is_shielded() -> bool:
	return is_instance_valid(altar) and not altar.is_dead


func is_sealing() -> bool:
	return is_instance_valid(seal) and not seal.is_queued_for_deletion()


func get_taken_mult(info: DamageInfo = null) -> float:
	return super(info) * (own().shield_taken if is_shielded() else 1.0)


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	var dealt := super(damage_input, p_damage_type)
	var info := damage_input as DamageInfo
	if dealt > 0 and is_shielded():
		shell_struck.emit(info.hit_direction if info != null else Vector3.ZERO)
	if dealt > 0 and is_sealing() and info != null and info.is_from_commander() and not info.is_dot:
		seal.count_hit()
	return dealt


func _tick_move(delta: float) -> void:
	super(delta)
	if move != null and bleeding:
		_bleed(delta)


func _after_move(_done: DemonBossMove) -> void:
	bleeding = false


func _on_cut(cut: DemonBossMove) -> void:
	super(cut)
	bleeding = false
	for thing in placed():
		remove_thing(thing)
#endregion
