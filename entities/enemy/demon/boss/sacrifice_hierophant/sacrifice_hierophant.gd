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
## Metres a drop of blood falls from.
const DROP_HEIGHT := 9.0
## Game seconds the thread of one beat of the ring lasts: nearly to the next beat.
const DRAIN_THREAD := 0.55
## Metres of open floor round a place something is set down at.
const SPOT_ROOM := 1.0
## Metres the chain leaves between the boss and a commander it drags in.
const CHAIN_ROOM := 2.0
## Where energy gathers on its parts, each in the part's own space.
const PALM := Vector3(0.0, -0.3, 0.25)
const BLADE := Vector3(0.75, 2.6, 0.9)
## Metres above the ground the cut of the scythe runs at, how deep it is, and the degrees it dips to the front.
const REAP_HEIGHT := 1.5
const REAP_BAND := 1.9
const REAP_DIP := 5.0

## A blow of the commander or a tower fell on the shell its altar gives it, from that side.
signal shell_struck(way: Vector3)
## Its body turns to a cloud over so many game seconds, and out of one again.
signal melting(seconds: float)
signal forming(seconds: float)

var rites := HierophantRites.new(self)
## The altar that shields it, null when none stands.
var altar: DemonProp
## The seal on the commander, null when none runs.
var seal: DeathSeal
## True while it bleeds itself for the last rite.
var bleeding := false

var _blood_owed := 0.0
var _voice: HierophantVoice
var _feel: HierophantFeel
var _heart: Node3D

@onready var _ring := %Ring as Node3D


func _ready() -> void:
	super()
	_ring.scale = Vector3(own().ring_radius * 2.0, 1.0, own().ring_radius * 2.0)
	_feel = HierophantFeel.new(self, own().impacts)
	_voice = HierophantVoice.new()
	_voice.name = "HierophantVoice"
	get_parent().add_child.call_deferred(_voice)
	tree_exiting.connect(func() -> void:
		if is_instance_valid(_voice) and _voice.is_inside_tree():
			_voice.leave())


## The numbers of its own; plain defaults for one built without them.
func own() -> SacrificeHierophantData:
	var mine := data as SacrificeHierophantData
	return mine if mine != null else SacrificeHierophantData.new()


## A sound of its own at a point of the world, at its breast when none is given.
func sound(id: StringName, at: Vector3 = Vector3.INF, pitch: float = 1.0, louder: float = 0.0) -> void:
	if is_instance_valid(_voice) and _voice.is_inside_tree():
		_voice.play(id, at if at.is_finite() else heart().global_position, pitch, louder)


## Lets a blow be felt (see BossImpact): hit when the commander was hurt by it, share for one of a row that grows.
func feel(id: StringName, at: Vector3, hit: bool = false, share: float = 1.0) -> void:
	if _feel != null:
		_feel.play(id, at, hit, share)


## The basin of blood in its breast: whatever is drunk goes there, whatever it casts comes from there.
func heart() -> Node3D:
	if not is_instance_valid(_heart):
		_heart = find_child("Basin", true, false) as Node3D
	return _heart if _heart != null else self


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
	sound(&"stage")
	sound(&"heart_heavy")
	feel(&"stage", global_position, true)
	BloodWave.run(get_parent(), feet(), BloodWave.Kind.MIST, own().ring_radius * 1.4, 0.8, look_of_fx())


func perform(m: DemonBossMove, target: Node3D) -> void:
	_lay_out(m, target)
	# strike() shows the wind-up of the scythe itself.
	if m.id != &"blood_scythe":
		beat(0.0, func() -> void: show_windup(m, null))


## Nothing of the common magic hangs in its hands: each move shows its own gathering of blood (see the moves).
func show_windup(m: DemonBossMove, _area: DemonArea) -> void:
	var look := look_of_fx()
	match m.id:
		&"blood_scythe":
			sound(&"reap_windup")
			# The blood of its breast runs down its arm into the blade.
			var blade := find_child("Weapon", true, false) as Node3D
			if blade != null:
				keep(BloodSpray.gather(get_parent(), BloodSpray.Kind.DROP, blade.global_position + Vector3.UP * 1.5, 1.6, m.windup * 0.7, 10, look))
		&"sacrifice_demon":
			sound(&"whisper")
			sound(&"heart")
		&"blood_chain":
			sound(&"chain_cast")
		&"death_seal":
			sound(&"whisper")
		&"raise_altar", &"call_offerlings":
			sound(&"earth")
		&"grasp_spots":
			sound(&"void_crack")
		&"trade_lives":
			sound(&"trade_cast")
		&"last_rite":
			sound(&"heart_heavy", Vector3.INF, 0.8)
			sound(&"rite_absorb")


func _lay_out(m: DemonBossMove, target: Node3D) -> void:
	if rites.perform(m, target):
		return
	match m.id:
		&"blood_orbs": _throw_orbs(m, target)
		&"blood_chain": _cast_chain(m, target)
		&"ring_of_sacrifice": _drain(m)
		&"blood_rain": _rain(m, target)
		_: super.perform(m, target)


func show_hit(m: DemonBossMove, area: DemonArea) -> void:
	if m.id != &"blood_scythe":
		return
	sound(&"reap_swing", area.origin + area.way * 2.0)
	# From its right to its left, as the arm goes.
	BloodSlash.cut(get_parent(), area.origin + Vector3.UP * REAP_HEIGHT, area.way, area.reach, area.arc_deg, look_of_fx(), 0.17, REAP_BAND, REAP_DIP)


func land(area: DemonArea, m: DemonBossMove, power: float = 1.0) -> bool:
	var bled := super(area, m, power)
	feel(m.id, area.origin + (area.way * area.reach * 0.5 if area.shape == DemonArea.Shape.CONE else Vector3.ZERO), bled)
	return bled


## What a blow of blood throws up, a different thing for each move. The common spikes and cracks are not used.
func burst(area: DemonArea) -> void:
	var look := look_of_fx()
	var world := get_parent()
	var at := area.origin
	match move.id if move != null else &"":
		&"blood_scythe":
			# The far half of the cut stands up behind the blade.
			BloodSpikes.over(world, area, look, 1.35, 0.75, 0.17)
			for i in 4:
				var where := area.point_at(randf_range(0.5, 0.95), (i - 1.5) * 0.55)
				BloodPuddle.lay(world, where, randf_range(0.7, 1.2), look)
				BloodSplash.crown(world, where, randf_range(1.2, 2.0), look)
			for i in 3:
				BloodSpray.throw(world, BloodSpray.Kind.MIST, area.point_at(0.6, (i - 1) * 0.6) + Vector3.UP * 0.5, area.way, 2, look, 2.0, 40.0, 0.6)
			AbyssFlash.light(world, at + area.way * area.reach * 0.6 + Vector3.UP * 1.4, look, 7.0, 2.2, 0.28)
			sound(&"clot_break", at + area.way * area.reach * 0.6)
		&"blood_rain":
			BloodSpikes.crown(world, at, area.reach * 0.5, look, 0.7, 6)
			BloodSplash.crown(world, at, area.reach * 1.25, look)
			BloodWave.run(world, at, BloodWave.Kind.THIN, area.reach, 0.36, look)
			BloodSpray.throw(world, BloodSpray.Kind.MIST, at + Vector3.UP * 0.4, Vector3.UP, 2, look, 1.2, 80.0, 0.4)
			BloodPuddle.lay(world, at, area.reach * 0.62, look)
			BloodSpray.throw(world, BloodSpray.Kind.DROP, at + Vector3.UP * 0.3, Vector3.UP, 8, look, 6.0, 55.0, 0.3)
			sound(&"rain_hit", at)
		&"sacrifice_demon":
			var middle := at + Vector3.UP * 1.2
			BloodSpray.throw(world, BloodSpray.Kind.FLESH, middle, Vector3.UP, 10, look, 8.0, 70.0, 0.3)
			BloodSpray.throw(world, BloodSpray.Kind.DROP, middle, Vector3.UP, 20, look, 7.5, 85.0, 0.3)
			BloodSpray.throw(world, BloodSpray.Kind.MIST, middle, Vector3.UP, 6, look, 2.4, 90.0, 0.5)
			BloodSplash.burst(world, middle, area.reach * 0.95, look, 0.6)
			BloodSplash.crown(world, at, area.reach * 0.9, look, 0.7)
			BloodWave.run(world, at, BloodWave.Kind.THORN, area.reach, 0.36, look)
			BloodPuddle.lay(world, at, area.reach * 0.6, look, 2.8)
			AbyssFlash.light(world, middle, look, 9.0, 3.5, 0.35)
			sound(&"body_burst", at)
		&"trade_lives":
			BloodWave.run(world, at, BloodWave.Kind.SURGE, area.reach, 0.42, look, 0.0, false, 0.9)
			BloodWave.run(world, at, BloodWave.Kind.THIN, area.reach, 0.3, look)
			BloodSpray.throw(world, BloodSpray.Kind.DROP, at + Vector3.UP * 0.4, Vector3.UP, 18, look, 7.0, 70.0, 1.0)
			for i in 3:
				BloodSplash.crown(world, at + Vector3.BACK.rotated(Vector3.UP, TAU * i / 3.0) * area.reach * 0.5, area.reach * randf_range(0.7, 1.0), look)
			BloodSpray.throw(world, BloodSpray.Kind.MIST, at + Vector3.UP * 0.6, Vector3.UP, 5, look, 2.2, 80.0, 1.2)
			BloodPuddle.lay(world, at, area.reach * 0.7, look, 2.6)
			AbyssFlash.light(world, at + Vector3.UP * 1.6, look, 9.0, 3.0, 0.35)
			sound(&"thick_burst", at)
		&"raise_altar":
			BloodSplash.crown(world, at, 2.4, look, 0.7)
			BloodSpray.throw(world, BloodSpray.Kind.FLESH, at + Vector3.UP * 0.2, Vector3.UP, 12, look, 6.0, 45.0, 1.0)
			BloodSpray.throw(world, BloodSpray.Kind.MIST, at + Vector3.UP * 0.3, Vector3.UP, 5, look, 1.6, 80.0, 1.0)
		&"call_offerlings":
			BloodSpray.throw(world, BloodSpray.Kind.FLESH, at + Vector3.UP * 0.1, Vector3.UP, 7, look, 5.0, 40.0, 0.5)
			BloodSpray.throw(world, BloodSpray.Kind.DROP, at + Vector3.UP * 0.1, Vector3.UP, 5, look, 4.5, 50.0, 0.4)
			BloodSplash.crown(world, at, 1.5, look)
			BloodSpray.throw(world, BloodSpray.Kind.MIST, at + Vector3.UP * 0.3, Vector3.UP, 2, look, 1.0, 80.0, 0.5)
		_:
			throw_up(area, 1.0)
#endregion


#region Its own blood magic
## The three drops round it rise and turn to orbs, fed by threads out of its breast; then they go after the target one by
## one.
func _throw_orbs(m: DemonBossMove, target: Node3D) -> void:
	var orbs: Array[BloodOrb] = []
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		sound(&"orb_cast")
		for i in m.count:
			var orb := ORB.instantiate() as BloodOrb
			orb.whirl_way = 1.0 if i % 2 == 0 else -1.0
			place(orb, feet())
			var row := SacrificeHierophantModel.ORB_ROW
			var side := _facing().cross(Vector3.UP) * (i - (m.count - 1) * 0.5) * row.x
			orb.gather(feet() + side + _facing() * row.z + Vector3.UP * row.y, m.windup)
			tie_thread(self, orb, m.windup * 0.9)
			orbs.append(orb))
	for i in m.count:
		beat(m.windup + m.gap * i, func() -> void:
			if not is_instance_valid(target) or not is_instance_valid(orbs[i]):
				return
			show_blow()
			sound(&"orb_launch", orbs[i].global_position, 1.0 - 0.06 * i)
			BloodSpray.throw(get_parent(), BloodSpray.Kind.DROP, orbs[i].global_position, _facing(), 7, look_of_fx(), 6.0, 35.0, 0.3)
			var blow := strike_of(m.power)
			spare_towers(blow)
			orbs[i].hunt(target, self, m.size, blow))
	hold(m.windup + m.gap * m.count + m.recover)


## A drop runs out to the commander and draws a thread behind it; if the commander is still near as it gets there it is
## tied for some seconds.
func _cast_chain(m: DemonBossMove, target: Node3D) -> void:
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		rites.mark_unit(target, 1.3, m.windup)
		var chain := CHAIN.instantiate() as BloodChain
		place(chain, feet())
		chain.cast(self, target, m))
	beat(m.windup, func() -> void:
		show_blow()
		sound(&"chain_taut"))
	hold(m.windup + m.recover)


## What the chain does each time the commander is past its end. True when it bled.
func yank(who: Node3D, m: DemonBossMove) -> bool:
	if not blast_hero(who, m, 1.0):
		return false
	feel(&"chain_yank", who.global_position, true)
	var way := clampf(_flat_distance_to(who) - m.size + 1.0, 0.0, _flat_distance_to(who) - CHAIN_ROOM)
	if way > 0.0:
		who.call(&"apply_pull", global_position, way * 2.0 / PULL_TIME, PULL_TIME)
	return true


## The ring round it is drawn sign by sign, then it drinks: on every beat whoever stands inside bleeds, and the boss takes
## as much for itself. Blood runs in over the ground and winds up round it.
func _drain(m: DemonBossMove) -> void:
	var ground: Array[DemonArea] = []
	var rings: Array[RiteRing] = []
	var columns: Array[BloodColumn] = []
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		ground.append(DemonArea.circle(feet(), m.size))
		mark(ground[0], m.windup)
		var ring := DRAIN.instantiate() as RiteRing
		rings.append(ring)
		place(ring, feet())
		ring.global_position.y = 0.06
		ring.write(m.size, m.windup)
		sound(&"chant")
		sound(&"heart"))
	beat(m.windup, func() -> void:
		_marks.erase(ground[0])
		show_blow()
		sound(&"drain")
		columns.append(keep(BloodColumn.rise(get_parent(), feet(), 2.5, 1.9, m.duration + 0.3, look_of_fx(), 0.62)) as BloodColumn)
		keep(BloodSpray.gather(get_parent(), BloodSpray.Kind.DROP, feet() + Vector3.UP * 0.4, m.size, m.duration, 26, look_of_fx(), true))
		keep(BloodSpray.gather(get_parent(), BloodSpray.Kind.DUST, feet() + Vector3.UP * 0.5, m.size, m.duration, 18, look_of_fx(), true)))
	for i in floori(m.duration / m.gap):
		beat(m.windup + m.gap * i, func() -> void:
			rings[0].knock()
			feel(&"drain_beat", feet(), false, 1.0 + 0.06 * i)
			sound(&"heart", Vector3.INF, 1.0 + 0.03 * i)
			_drain_beat(ground[0], m))
	beat(m.windup + m.duration, func() -> void:
		rings[0].close()
		if is_instance_valid(columns[0]):
			columns[0].swell(1.3, 4.6)
			columns[0].let_go()
		# All of it goes up into its breast at once, from the three stones of the rim.
		for i in 3:
			drink_from(feet() + Vector3.BACK.rotated(Vector3.UP, TAU * i / 3.0) * m.size * 0.9, 0.5, 0.4, 2)
		BloodPuddle.lay(get_parent(), feet(), 2.2, look_of_fx(), 1.6)
		sound(&"absorb")
		sound(&"heart_heavy")
		feel(m.id, feet()))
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


## Marked circles over and round the target. Over each a circle is drawn in the air and a drop swells under it; they come
## down one after another.
func _rain(m: DemonBossMove, target: Node3D) -> void:
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		sound(&"rain_charge"))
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
			drop.go(marked[0].origin + Vector3.UP * DROP_HEIGHT, marked[0].origin, m.windup * 0.62, m.windup * 0.38))
		beat(start + m.windup * 0.62, func() -> void: sound(&"rain_fall", marked[0].origin, 1.0 + 0.02 * i))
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
	var bled := who != null and _hero_hp(who) < before
	feel(m.id, area.origin, bled)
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


func tie_thread(from: Node3D, to: Node3D, seconds: float, tightens: bool = false) -> void:
	var thread := THREAD.instantiate() as BloodThread
	place(thread, feet())
	thread.tie(from, to, seconds, look_of_fx(), tightens)


## Something of a move that is only seen: it goes when the move is cut or the boss dies.
func keep(thing: Node) -> Node:
	if thing != null and not thing is BloodSpray:
		_things.append(thing)
	return thing


## Streams of blood that run from a point back into its breast, with nobody left at the point.
func drink_from(at: Vector3, seconds: float, thickness: float, streams: int = 1) -> void:
	var source := Node3D.new()
	get_parent().add_child(source)
	source.global_position = at
	for i in streams:
		var stream := BloodThread.spin(get_parent(), source, heart(), look_of_fx(), seconds + 0.08 * i, thickness * (1.0 - 0.22 * i))
		stream.set_lifts(Vector3.UP * (0.5 + 0.7 * i) + Vector3(sin(i * 2.4), 0.0, cos(i * 2.4)) * 0.5 * i, Vector3.UP * BloodThread.HEART_LIFT)
		stream.flow_speed = 13.0
		ShaderParams.set_param(stream, &"tension", 0.25)
	# The streams keep the point.
	source.queue_free()


## Something of blood goes off by itself, whatever move runs by then.
func throw_up(area: DemonArea, strength: float) -> void:
	var look := look_of_fx()
	BloodSpikes.crown(get_parent(), area.origin, area.reach * 0.7, look, 1.0 * strength, 9)
	BloodSplash.crown(get_parent(), area.origin, area.reach * 1.5, look, 0.65)
	BloodSplash.burst(get_parent(), area.origin + Vector3.UP * 0.9, area.reach, look)
	AbyssFlash.light(get_parent(), area.origin + Vector3.UP * 1.5, look, 8.0, 2.6 * strength, 0.32)
	BloodSpray.throw(get_parent(), BloodSpray.Kind.CLOT, area.origin + Vector3.UP * 0.5, Vector3.UP, roundi(12 * strength), look, 7.5, 70.0, 0.4)
	BloodSpray.throw(get_parent(), BloodSpray.Kind.DROP, area.origin + Vector3.UP * 0.5, Vector3.UP, roundi(12 * strength), look, 6.5, 60.0, 0.4)
	BloodPuddle.lay(get_parent(), area.origin, area.reach * 0.7, look, 2.0)


## Every blow of its own has its own sound, and is felt by its own numbers (feel()).
func _sound_blow() -> void:
	pass


## A circle of its magic on the ground, gone after its time.
func lay_circle(at: Vector3, metres: float, seconds: float, material: Material, grow: float = 0.25) -> RiteRing:
	var ring := DRAIN.instantiate() as RiteRing
	ring.name = "Circle"
	ring.material_override = material
	place(ring, at)
	ring.global_position.y = 0.055
	ring.open(metres, seconds, grow)
	return ring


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
		sound(&"shield_hit")
	if dealt > 0 and is_sealing() and info != null and info.is_from_commander() and not info.is_dot:
		seal.count_hit()
	return dealt


func _tick_move(delta: float) -> void:
	super(delta)
	if move != null and bleeding:
		_bleed(delta)


func _after_move(_done: DemonBossMove) -> void:
	bleeding = false


## It melts and its cloud sets out for a place; take_shape() where it gets there.
func melt(seconds: float) -> void:
	melting.emit(seconds)
	sound(&"trade_melt")


func take_shape(seconds: float) -> void:
	forming.emit(seconds)
	sound(&"trade_form")


func _on_cut(cut: DemonBossMove) -> void:
	super(cut)
	bleeding = false
	for thing in placed():
		remove_thing(thing)
	forming.emit(0.15)
#endregion


#region Its end
## What it gave to others is done to it: its heart misses, the scythe falls from its hand, and the dead it stood on come up
## round it and take it down into its own blood. The blood stands up once more where it was.
func _play_death_anim() -> void:
	var model := find_children("*", "SacrificeHierophantModel", true, false)
	if model.is_empty() or not is_inside_tree():
		super()
		return
	var body := model[0] as SacrificeHierophantModel
	var look := look_of_fx()
	var world := get_parent()
	var at := feet()
	_ring.hide()
	body.fall()
	sound(&"death_cry")
	sound(&"heart_heavy")
	feel(&"death_blow", at, true)
	BloodSplash.burst(world, heart().global_position, 2.6, look, 0.7)
	BloodSpray.throw(world, BloodSpray.Kind.DROP, heart().global_position, Vector3.UP + _facing() * 0.6, 26, look, 8.0, 55.0, 0.3)
	AbyssFlash.light(world, heart().global_position + _facing(), look, 11.0, 4.0, 0.5)
	var end := create_tween()
	end.tween_callback(_drop_scythe.bind(body)).set_delay(0.22)
	end.tween_callback(func() -> void:
		sound(&"heart_heavy", Vector3.INF, 0.85)
		BloodPuddle.lay(world, at, 3.9, look, 7.5, 1.7)
		var hands := BuriedHands.new()
		world.add_child(hands)
		hands.global_position = at
		hands.drag_down(1.75, 2.5, 9, 1.75)
		sound(&"earth", at)).set_delay(0.4)
	var gone := 0.62
	for i in HierophantPoses.DEATH_PULLS.size():
		var when := HierophantPoses.DEATH_PULLS[i]
		end.tween_callback(_pulled_down.bind(at, i)).set_delay(when - gone)
		gone = when
	end.tween_callback(func() -> void: sound(&"heart", at + Vector3.UP, 0.62)).set_delay(2.5 - gone)
	end.tween_callback(_last_of_it.bind(at)).set_delay(HierophantPoses.DEATH_GONE - 2.5)
	end.tween_callback(queue_free).set_delay(0.12)


func _drop_scythe(body: SacrificeHierophantModel) -> void:
	var scythe := FallenScythe.new()
	get_parent().add_child(scythe)
	scythe.drop(body.let_go_of_scythe(), _facing().cross(Vector3.UP) * -1.0 + _facing() * 0.4, 2.7)
	scythe.struck.connect(func(where: Vector3) -> void:
		sound(&"scythe_fall", where)
		feel(&"scythe_fall", where)
		DemonDust.puff_at(get_parent(), where, look_of_fx(), 6, 0.9))


## One pull of those below.
func _pulled_down(at: Vector3, i: int) -> void:
	var look := look_of_fx()
	var world := get_parent()
	sound(&"death_drag", at + Vector3.UP, 1.0 - 0.09 * i, 1.5 * i)
	feel(&"death_pull", at, false, 1.0 + 0.16 * i)
	for k in 4:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * (k + 0.3 * i) / 4.0)
		BloodSplash.crown(world, at + out * randf_range(0.9, 1.6), randf_range(1.6, 2.4), look, 0.6)
	BloodWave.run(world, at, BloodWave.Kind.THIN, 3.4 + 0.5 * i, 0.6, look)
	BloodSpray.throw(world, BloodSpray.Kind.DROP, at + Vector3.UP * 0.6, Vector3.UP, 14, look, 7.0, 50.0, 1.0)
	BloodSpray.throw(world, BloodSpray.Kind.MIST, at + Vector3.UP * 0.8, Vector3.UP, 4, look, 1.6, 80.0, 1.2)


## It has gone under: the pool closes, holds its breath, and all it ever drank comes up at once.
func _last_of_it(at: Vector3) -> void:
	var look := look_of_fx()
	var world := get_parent()
	sound(&"death_burst", at + Vector3.UP * 2.0)
	feel(&"death_last", at, true)
	AbyssFlash.light(world, at + Vector3.UP * 2.5, look, 18.0, 8.0, 0.8)
	BloodColumn.rise(world, at, 1.5, 7.5, 1.15, look, 0.45)
	BloodSplash.crown(world, at, 6.0, look, 1.0)
	for i in 6:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 6.0 + 0.3)
		BloodSplash.crown(world, at + out * 1.7, randf_range(2.6, 3.8), look, 0.85)
	BloodWave.run(world, at, BloodWave.Kind.SURGE, 5.5, 0.65, look, 0.0, false, 1.3)
	BloodWave.run(world, at, BloodWave.Kind.THORN, 6.5, 0.6, look, 0.05)
	BloodWave.run(world, at, BloodWave.Kind.MIST, 7.5, 1.4, look, 0.12)
	BloodSpray.throw(world, BloodSpray.Kind.DROP, at + Vector3.UP, Vector3.UP, 46, look, 14.0, 42.0, 0.8)
	BloodSpray.throw(world, BloodSpray.Kind.FLESH, at + Vector3.UP, Vector3.UP, 16, look, 11.0, 50.0, 0.8)
	BloodSpray.throw(world, BloodSpray.Kind.MIST, at + Vector3.UP * 1.5, Vector3.UP, 14, look, 3.4, 80.0, 1.6)
	for i in 5:
		BloodPuddle.lay(world, at + Vector3.BACK.rotated(Vector3.UP, TAU * i / 5.0) * randf_range(4.2, 6.0), randf_range(0.6, 1.2), look, 4.0)
#endregion
