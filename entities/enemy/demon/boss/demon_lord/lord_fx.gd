class_name LordFx
extends RefCounted
## What the moves of the Demon Lord look like, put together from the abyss kit (art/vfx/abyss/): the lord calls windup()
## and hit(), the rest is for moves with beats of their own. Crimson is the lord's strength and its blows, violet is the
## abyss: the rite, its wings and the crystal it forces out of the ground. Everything here is only a picture.

const BladeGlow := preload("res://entities/enemy/demon/boss/abyss_duelist/blade_glow.gd")
const LordSeal := preload("res://entities/enemy/demon/boss/demon_lord/lord_seal.gd")
const LordRuin := preload("res://entities/enemy/demon/boss/demon_lord/lord_ruin.gd")
const MAGIC := preload("res://art/vfx/demon/looks/lord_magic.tres")
const SPIKES := preload("res://art/vfx/demon/looks/lord_spikes.tres")
const WINGS := preload("res://art/vfx/demon/looks/lord_void.tres")
const CHAINS := preload("res://art/vfx/demon/looks/lord_chain.tres")
const DRAGON := preload("res://art/vfx/demon/looks/lord_dragonfire.tres")
const WING_POOL := preload("res://art/materials/demon_lord_wing_fire.tres")
## Pools of the wings and of the dragon burn violet, the lord's own crimson.
const VIOLET_POOLS: Array[StringName] = [&"wing_glide", &"shade_black"]

## Hilt and point of its greatsword, each fist, its breast and the edge of its left wing, each in the space of its part.
const HILT := Vector3(-0.05, -0.1, 0.4)
const POINT := Vector3(-0.4, -0.9, 4.75)
const ELBOW_L := Vector3(0.0, -0.2, 0.05)
const FIST_L := Vector3(-0.13, -1.24, 0.31)
const FIST_R := Vector3(0.11, -1.15, 0.37)
const BREAST := Vector3(0.0, 1.1, 1.1)
const WING_ROOT := Vector3(0.2, 0.3, 0.0)
const WING_TIP := Vector3(6.1, 1.4, -1.2)
## Metres over the ground a trail is drawn at the height of its arm.
const SWEEP_HEIGHT := 1.8
## Metres from its feet to each fist as they come down, to the side and ahead, and to its sword as it is planted.
const FIST_SIDE := 1.1
const FIST_AHEAD := 2.6
const SWORD_AHEAD := 2.2
## Seconds before a blow lands its fire is drawn in: the arm is on its way by then (DemonLordModel.THROW_LEAD).
const LEAD := 0.09
## A blow in the lord's chain is thicker and brighter, not fuller.
const COMBO_WEIGHT := 1.2

var lord: DemonLord
var _fires: Dictionary[String, AbyssBladeFire] = {}
var _wing_trails: Array[AbyssTrail] = []
var _wake: Array[AbyssSparks] = []
var _dash_fire: AbyssBlaze
var _bolts := 0


func _init(p_lord: DemonLord) -> void:
	lord = p_lord


func level() -> Node:
	return lord.get_parent()


func look() -> DemonFxLook:
	return lord.look_of_fx()


#region Wind-ups
## Where the energy of a move gathers. area may be null for a move that marks its ground some other way.
func windup(m: DemonBossMove, _area: DemonArea) -> void:
	match m.id:
		&"great_cleave":
			sword_fire(m.windup, 1.4, true)
			lord.sound(&"sword_windup", lord.feet(), 1.1 / m.windup)
		&"wide_sweep":
			sword_fire(m.windup, 0.8, true, 0.5)
			AbyssSparks.gather(level(), lord.feet() + Vector3.UP * 1.6 - lord._facing() * 1.5, 2.6, m.windup, 14, look())
			lord.sound(&"sword_windup_light", lord.feet(), 0.9 / m.windup)
		&"armour_stomp":
			fists(m, look())
			lord.sound(&"fists_windup", lord.feet(), 0.85 / m.windup)
		&"pounce", &"ruin_landing":
			fists(m, WINGS)
			lord.sound(&"fists_windup", lord.feet(), 0.85 / m.windup)
		&"lord_chain":
			_coil(m.windup)
			lord.sound(&"chain_windup", lord.feet(), 1.0 / m.windup)
		&"cage_bolt":
			hand_fire("ForeL", FIST_L, m.windup, 0.9, CHAINS)
			lord.charge_on("ForeL", m.windup, 1.4, FIST_L)
		&"throne_of_fire":
			sword_fire(m.windup, 1.5, true)
			sign_under(look(), 7.5, m.windup + 0.35)
			lord.sound(&"plant_windup", lord.feet(), 1.5 / m.windup)
		&"wing_glide", &"black_apocalypse":
			_light_wings(m.windup)
			AbyssSparks.gather(level(), lord.feet() + Vector3.UP * 4.5 - lord._facing(), 4.5, m.windup, 24, WINGS)
			if m.id == &"wing_glide":
				lord.sound(&"wing_windup", lord.feet(), 0.9 / m.windup)
		_:
			lord.charge_on("ForeL", m.windup, 1.5, FIST_L)
			lord.charge_on("ForeR", m.windup, 1.5, FIST_R)
	# The cracks of its breast light up as it calls.
	if lord.ritual.is_rite(m.id):
		lord.charge_on("Body", m.windup, 1.4, BREAST)


## The greatsword catches fire, drawn into the steel in the last moment and let go with the blow.
func sword_fire(seconds: float, strength: float, runs_up: bool, from: float = 0.0) -> void:
	var fire := _fire_of("Weapon", HILT, POINT, false)
	if fire != null:
		fire.catching_from(from).charge(maxf(seconds - LEAD, 0.05), strength * _weight(), runs_up)


## Fire over one forearm and fist.
func hand_fire(part_name: String, fist: Vector3, seconds: float, strength: float, colours: DemonFxLook) -> void:
	var fire := _fire_of(part_name, ELBOW_L, fist * 1.15, true)
	if fire == null:
		return
	fire.wear(colours)
	fire.charge(maxf(seconds - LEAD, 0.05), strength)


## Both fists alight, and a small sign on the ground where each will come down.
func fists(m: DemonBossMove, colours: DemonFxLook) -> void:
	hand_fire("ForeL", FIST_L, m.windup, 1.1, colours)
	hand_fire("ForeR", FIST_R, m.windup, 1.1, colours)
	lord.charge_on("ForeL", m.windup, 1.7, FIST_L)
	lord.charge_on("ForeR", m.windup, 1.7, FIST_R)
	for at in fist_spots():
		var seal := LordSeal.new()
		lord.lend(seal, at)
		seal.position.y = 0.1
		seal.open(look(), 2.6, m.windup)
		lord.keep(seal)


## Rings of embers wound round the wrist that will throw.
func _coil(seconds: float) -> void:
	hand_fire("ForeL", FIST_L, seconds, 0.9, look())
	lord.charge_on("ForeL", seconds, 1.6, FIST_L)
	var hand := part("ForeL")
	if hand == null:
		return
	for i in 2:
		var ring := LordSeal.new()
		hand.add_child(ring)
		ring.open(look(), (1.7 - 0.5 * i) / hand.global_basis.get_scale().x, seconds)
		ring.turn_speed = 7.0 - 3.0 * i
		ring.position = FIST_L * (0.95 - 0.3 * i)
		lord.keep(ring)


func _light_wings(seconds: float) -> void:
	for side: String in ["L", "R"]:
		var wing := part("Wing" + side)
		if wing == null:
			continue
		var mirror := Vector3(1.0 if side == "L" else -1.0, 1.0, 1.0)
		var glow := BladeGlow.new()
		wing.add_child(glow)
		glow.run(WING_ROOT * mirror, WING_TIP * mirror, seconds, WINGS, 0.55)
		lord.keep(glow)


## A sign that turns on the ground under it.
func sign_under(colours: DemonFxLook, width: float, seconds: float) -> LordSeal:
	var seal := LordSeal.new()
	lord.lend(seal, lord.feet())
	seal.position.y = 0.08
	seal.open(colours, width, seconds)
	lord.keep(seal)
	return seal
#endregion


#region Blows
func hit(m: DemonBossMove, area: DemonArea) -> void:
	match m.id:
		&"great_cleave":
			_cleave(area)
		&"wide_sweep":
			_sweep(area)
		&"armour_stomp":
			pound(look(), area.reach, 1.0)
			# What slows whoever stood there: dust and dull light that crawls out low over the ground.
			_creep(area)
			lord.sound(&"fists_impact", area.origin)
		&"throne_of_fire":
			_plant(area, m.pool_seconds)
		&"pounce":
			pound(WINGS, area.reach * 1.2, 1.35)
			lord.sound(&"pounce_impact", area.origin)
		&"cage_bolt":
			_bolt(area)
		&"shade_brood":
			egg_lands(area.origin)


## The sword comes down through the air, and its force runs on along the ground, which splits after it.
func _cleave(area: DemonArea) -> void:
	var much := _weight()
	var way := area.way
	AbyssBlade.sweep(level(), area.origin + Vector3.UP * 1.9 + way * 0.8, way, area.reach * 0.55, 125.0, look(), area.reach * 0.21, 0.7 * much, 90.0,
			0.12, 42.0).linger(0.32).with_embers(18, 10.0)
	AbyssBlade.thrust(level(), area.origin + way * 1.6 + Vector3.UP * 0.35, way, area.reach - 1.6, area.width * 0.72, look(), 1.0 * much, 0.15) \
			.after(0.04).linger(0.34).with_embers(18, 13.0).with_chips(10, 11.0)
	AbyssRupture.along(level(), area.origin + way * 1.4, way, area.reach - 1.6, look(), 1.2, 0.16).with_stones(12, 18) \
			.with_crystals(10, way, 2.0).crystals_of(SPIKES).with_embers(18, 8).smoulder(1.8)
	AbyssFlash.light(level(), area.origin + way * 5.0 + Vector3.UP * 1.5, look(), 11.0, 5.0)
	lord.sound(&"cleave_impact", area.origin + way * 5.0)


## One great sickle at the height of its waist. The dust it drives before it goes out in a fan.
func _sweep(area: DemonArea) -> void:
	var over := area.origin + Vector3.UP * SWEEP_HEIGHT
	AbyssBlade.sweep(level(), over, area.way, area.reach, area.arc_deg, look(), 2.5, 0.85 * _weight(), 4.0, 0.17).linger(0.3) \
			.with_embers(26, 10.0).with_chips(22, 11.0)
	AbyssScar.arc(level(), area.origin, area.way, area.reach * 0.88, area.arc_deg * 0.95, look(), 0.9, 0.17).with_dust(8, 8).smoulder(0.7)
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for i in 12:
		var out := area.way.rotated(Vector3.UP, deg_to_rad(area.arc_deg) * ((i + 0.5) / 12.0 - 0.5))
		points.append(area.origin + out * area.reach * 0.8 + Vector3.UP * 0.25)
		ways.append((out + Vector3.UP * 0.2).normalized())
	AbyssSparks.throw_from(level(), AbyssSparks.Kind.SMOKE, points, ways, 16, look(), 6.0, 12.0)
	lord.sound(&"sweep_end", area.origin)


## Where its two fists come down.
func fist_spots() -> Array[Vector3]:
	var ahead := lord.feet() + lord._facing() * FIST_AHEAD
	var side := lord._facing().cross(Vector3.UP) * FIST_SIDE
	return [ahead - side, ahead + side]


## Two points of contact, one under each fist: each breaks the ground and sends off a wave of its own.
func pound(colours: DemonFxLook, reach: float, weight: float) -> void:
	for at in fist_spots():
		AbyssShock.roll(level(), at + Vector3.UP * 0.05, reach * 0.72, colours, 0.9 * weight, 0.42)
		AbyssRupture.burst(level(), at, reach * 0.55, 6, look(), weight).with_stones(7, 10).with_crystals(6, Vector3.ZERO, 1.9 * weight) \
				.crystals_of(SPIKES).smoulder(1.5)
		AbyssSparks.throw(level(), AbyssSparks.Kind.SMOKE, at + Vector3.UP * 0.2, Vector3.UP, 7, colours, 3.5, 70.0, 0.4)
		AbyssSparks.throw(level(), AbyssSparks.Kind.EMBER, at + Vector3.UP * 0.2, Vector3.UP, 12, colours, 11.0, 60.0, 0.3)
	AbyssFlash.light(level(), lord.feet() + lord._facing() * FIST_AHEAD + Vector3.UP * 1.2, colours, 10.0, 5.0 * weight)


func _creep(area: DemonArea) -> void:
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for i in 12:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 12.0)
		points.append(area.origin + out * area.reach * 0.55 + Vector3.UP * 0.1)
		ways.append(out)
	AbyssSparks.throw_from(level(), AbyssSparks.Kind.SMOKE, points, ways, 14, look(), 4.0, 10.0)
	AbyssShock.roll(level(), area.origin + Vector3.UP * 0.03, area.reach, look(), 0.3, 0.6)


## The sword goes in, the ground splits from it, and fire runs out to a wall round the lord with one way through.
func _plant(area: DemonArea, burns: float) -> void:
	var at := area.origin + lord._facing() * SWORD_AHEAD
	AbyssFlash.light(level(), at + Vector3.UP * 2.0, look(), 13.0, 6.0, 0.45)
	AbyssFire.rise(level(), at, 3.2, 0.9, look(), 0.6)
	AbyssRupture.burst(level(), at, 3.4, 8, look(), 1.2).with_stones(9, 14).with_embers(14, 5).smoulder(burns)
	AbyssShock.roll(level(), area.origin + Vector3.UP * 0.05, area.reach, look(), 0.8, 0.45)
	# Cracks along the fire, each end to end with the next.
	var starts: Array = []
	var count := 9
	for i in count:
		var turn := deg_to_rad(area.arc_deg) * ((i + 0.5) / count - 0.5)
		var out := area.way.rotated(Vector3.UP, turn)
		starts.append([area.origin + out * area.reach * 0.82, out.cross(Vector3.DOWN), area.reach * 0.48])
	AbyssRupture.from_places(level(), starts, look(), 0.9).smoulder(burns)
	lord.sound(&"plant_impact", at)


## Each of the blows inside the cage lands harder than the one before, with a sound of its own.
func _bolt(area: DemonArea) -> void:
	var weight := 0.75 + 0.2 * _bolts
	AbyssShock.roll(level(), area.origin + Vector3.UP * 0.05, area.reach * 1.3, CHAINS, 0.7 * weight, 0.35)
	AbyssRupture.burst(level(), area.origin, area.reach, 5 + _bolts, CHAINS, weight).with_stones(4 + _bolts, 7 + 3 * _bolts).smoulder(0.8)
	AbyssSparks.throw(level(), AbyssSparks.Kind.EMBER, area.origin + Vector3.UP * 0.3, Vector3.UP, 14 + 5 * _bolts, CHAINS, 11.0, 60.0, 0.3)
	AbyssFlash.light(level(), area.origin + Vector3.UP, CHAINS, 8.0, 4.0 * weight, 0.25)
	lord.sound([&"cage_bolt_1", &"cage_bolt_2", &"cage_bolt_3"][mini(_bolts, 2)], area.origin)
	_bolts += 1


## The chain has the commander: drawn tight, light running back along it to the hand.
func chain_catches(caught: Node3D) -> void:
	var taut := DemonBeam.link(level(), caught, lord, look(), DemonBoss.PULL_TIME, 0.34)
	taut.wind(preload("res://art/materials/abyss_soft_stream.tres"), look())
	taut.set_lifts(Vector3.UP, Vector3.UP * 2.4)
	taut.flow_speed = 14.0
	lord.keep(taut)
	var at := caught.global_position + Vector3.UP
	lord.ripple(at, 2.8, look())
	AbyssSparks.throw(level(), AbyssSparks.Kind.EMBER, at, lord.feet() - at, 18, look(), 13.0, 40.0)
	lord.sound(&"chain_hit", at)


func chain_misses(at: Vector3) -> void:
	AbyssRupture.burst(level(), at, 1.3, 5, look(), 0.6).with_stones(4, 6).smoulder(0.8)
	AbyssShock.roll(level(), at * Vector3(1.0, 0.0, 1.0) + Vector3.UP * 0.05, 1.8, look(), 0.45, 0.3)
	AbyssSparks.throw(level(), AbyssSparks.Kind.SMOKE, at, Vector3.UP, 7, look(), 2.5, 50.0, 0.4)
	lord.sound(&"chain_miss", at)
#endregion


#region Fire on the ground
## Stands fire on a pool the lord leaves, in the colours of what laid it.
func burn(pool: DemonPool, area: DemonArea, m: DemonBossMove, seconds: float) -> void:
	if VIOLET_POOLS.has(m.id):
		pool.material_override = WING_POOL
	if is_instance_valid(_dash_fire):
		# It has been burning since the dash went over it.
		lord.let_be(_dash_fire)
		_dash_fire = null
		return
	if area.shape == DemonArea.Shape.CONE:
		AbyssBlaze.sector(level(), area.origin, area.way, area.reach, area.arc_deg, look(), seconds)
		lord.sound(&"throne_fire", area.origin)
		return
	AbyssBlaze.strip(level(), area.origin + area.way * 1.2, area.way, area.reach - 1.4, area.width * 0.75, look(), seconds)


## Fire that catches along a strip behind something that passes over it in `seconds`.
func fire_behind(area: DemonArea, seconds: float, burns: float, colours: DemonFxLook, tall: float) -> void:
	_dash_fire = AbyssBlaze.strip(level(), area.origin, area.way, area.reach, area.width * 0.8, colours, seconds + burns, seconds, tall)
	lord.keep(_dash_fire)
#endregion


#region Wings
## One beat of its wings: dust and violet smoke driven out behind it.
func take_off(back: bool) -> void:
	var at := lord.feet()
	AbyssShock.roll(level(), at + Vector3.UP * 0.05, 4.2, WINGS, 0.8, 0.4)
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for i in 12:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 12.0)
		if back:
			out = -lord._facing().rotated(Vector3.UP, (i / 11.0 - 0.5) * 1.6)
		points.append(at + out * 1.4 + Vector3.UP * 0.3)
		ways.append((out + Vector3.UP * 0.25).normalized())
	AbyssSparks.throw_from(level(), AbyssSparks.Kind.SMOKE, points, ways, 18, WINGS, 7.0, 14.0)
	AbyssSparks.throw_from(level(), AbyssSparks.Kind.EMBER, points, ways, 12, WINGS, 10.0, 20.0)
	lord.sound(&"wing_beat", at)


## The edges of its wings draw a sheet of light through the air while this is on.
func trail_wings(on: bool) -> void:
	if on and _wing_trails.is_empty():
		for side: String in ["L", "R"]:
			var wing := part("Wing" + side)
			if wing == null:
				return
			var trail := AbyssTrail.new()
			trail.add_to_group(DarkVeil.SHOWN_GROUP)
			trail.add_to_group(HitReactionManager.NO_FLASH_GROUP)
			wing.add_child(trail)
			trail.wear(WINGS)
			_wing_trails.append(trail)
	for trail in _wing_trails:
		trail.draw(on)


## Black smoke and violet embers roll off it in the air.
func trail_smoke(on: bool) -> void:
	if on and _wake.is_empty():
		for kind: AbyssSparks.Kind in [AbyssSparks.Kind.MOTE, AbyssSparks.Kind.SMOKE]:
			var stream := AbyssSparks.stream(lord.get_node(^"Model"), kind, 18 if kind == AbyssSparks.Kind.MOTE else 12, WINGS)
			stream.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			stream.emission_sphere_radius = 1.2
			stream.position = Vector3.UP * 3.0
			stream.initial_velocity_max = 1.6
			_wake.append(stream)
	for stream in _wake:
		stream.flow(on)


## The wings close behind the dash.
func close_wings() -> void:
	AbyssBlade.sweep(level(), lord.feet() + Vector3.UP * SWEEP_HEIGHT, lord._facing(), 4.8, 210.0, WINGS, 1.9, 0.6, 5.0, 0.15).linger(0.3) \
			.with_embers(20, 9.0)
	AbyssSparks.throw(level(), AbyssSparks.Kind.SMOKE, lord.feet() + Vector3.UP * 0.4, lord._facing(), 10, WINGS, 5.0, 50.0, 0.8)
	lord.sound(&"wing_close", lord.feet())


func tick(delta: float) -> void:
	for i in _wing_trails.size():
		var wing := _wing_trails[i].get_parent() as Node3D
		var mirror := Vector3(1.0 if i == 0 else -1.0, 1.0, 1.0)
		_wing_trails[i].follow(wing.to_global(WING_ROOT.lerp(WING_TIP, 0.55) * mirror), wing.to_global(WING_TIP * mirror), delta)
#endregion


#region Rite
## Violet threads run from its hands down into the ground.
func root_hands(seconds: float) -> void:
	for piece: Array in [["ForeL", FIST_L, -1.0], ["ForeR", FIST_R, 1.0]]:
		var hand := part(piece[0])
		if hand == null:
			continue
		var foot := Node3D.new()
		lord.lend(foot, lord.feet() + lord._facing() * 1.6 + lord._facing().cross(Vector3.UP) * 2.4 * piece[2])
		var thread := DemonBeam.link(level(), hand, foot, MAGIC, seconds, 0.22)
		thread.wind(preload("res://art/materials/abyss_soft_stream.tres"), MAGIC)
		# As good as at the fist: the arm hardly turns while it holds the gate.
		thread.set_lifts(hand.global_basis * (piece[1] as Vector3), Vector3.UP * 0.05)
		lord.keep(thread)


func soul_leaves(at: Vector3) -> void:
	AbyssSparks.throw(level(), AbyssSparks.Kind.MOTE, at + Vector3.UP * 0.3, Vector3.UP, 8, WINGS, 2.0, 60.0, 0.5)
	AbyssSparks.throw(level(), AbyssSparks.Kind.SMOKE, at + Vector3.UP * 0.2, Vector3.UP, 4, WINGS, 1.2, 40.0, 0.4)


## Pressed to one point of light and gone into its breast; the beat of it runs through the whole body.
func soul_arrives() -> void:
	var at := lord.breast()
	lord.ripple(at, 5.0, look())
	AbyssSparks.gather(level(), at, 1.6, 0.25, 8, look())
	lord.model().feed_core(0.35)
	lord.sound(&"soul_absorb", at)


func egg_falls(egg: Node3D, seconds: float) -> void:
	var tail := AbyssFire.bed(9, preload("res://art/materials/abyss_soft_blade_fire.tres"), true)
	tail.name = "FireTail"
	egg.add_child(tail)
	for i in 9:
		var out := Vector3.BACK.rotated(Vector3.UP, i * 2.4)
		AbyssFire.set_tongue(tail, i, Vector3.UP * (0.7 + 0.18 * i) + out * 0.4 * (1.0 - i / 9.0), Vector3.UP, out, 2.6 - 0.12 * i, 0.9, 1.0 - i * 0.07)
	LordRitual.BROOD_LOOK.paint(tail)
	for kind: AbyssSparks.Kind in [AbyssSparks.Kind.EMBER, AbyssSparks.Kind.SMOKE]:
		var trail := AbyssSparks.stream(egg, kind, 16 if kind == AbyssSparks.Kind.EMBER else 6, LordRitual.BROOD_LOOK)
		trail.position = Vector3.UP
		trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		trail.emission_sphere_radius = 0.4
		trail.initial_velocity_max = 1.5
		trail.flow(true)
	lord.sound(&"egg_fall", egg.global_position, 0.6 / maxf(seconds, 0.1))


func egg_lands(at: Vector3) -> void:
	var colours := LordRitual.BROOD_LOOK
	AbyssShock.roll(level(), at + Vector3.UP * 0.05, 3.0, colours, 0.6, 0.4)
	AbyssRupture.burst(level(), at, 1.6, 5, colours, 0.7).with_stones(4, 7).smoulder(0.9)
	# Low, and drawn in round the shell as it dies: the egg must be seen.
	AbyssFire.rise(level(), at, 1.1, 1.0, colours, 0.55)
	AbyssSparks.throw(level(), AbyssSparks.Kind.SMOKE, at + Vector3.UP * 0.15, Vector3.RIGHT, 6, colours, 3.0, 180.0, 0.6)
	lord.sound(&"egg_land", at)


func bolts_fallen() -> int:
	return _bolts


func blade_comes_first() -> void:
	_bolts = 0
#endregion


#region Its last move
func net(spots: Array[Array], m: DemonBossMove) -> void:
	var ruin := LordRuin.new()
	level().add_child(ruin)
	ruin.spread(spots, m.size, m.windup, lord.own().ruin_stagger, look())
	lord.keep(ruin)


## All circles of one layer burst at once: one broken ground and one crop of crystal for the lot, leaning out from the
## middle of the net.
func ruin_bursts(areas: Array[DemonArea], middle: Vector3) -> void:
	if areas.is_empty():
		return
	var starts: Array = []
	var points := PackedVector3Array()
	for area in areas:
		var out := (area.origin - middle) * Vector3(1.0, 0.0, 1.0)
		out = out.normalized() if out.length_squared() > 0.1 else Vector3.BACK
		for i in 3:
			starts.append([area.origin, out.rotated(Vector3.UP, TAU * i / 3.0), area.reach * 0.85])
		points.append(area.origin)
	var ground := AbyssRupture.from_places(level(), starts, look(), 1.0).with_stones(mini(areas.size() * 2, 16), mini(areas.size() * 3, 30)).smoulder(0.8)
	ground.crystals_of(SPIKES)
	for i in areas.size():
		var out := (areas[i].origin - middle) * Vector3(1.0, 0.0, 1.0)
		out = out.normalized() if out.length_squared() > 0.1 else Vector3.ZERO
		ground.with_cluster(areas[i].origin + out * 0.4, (Vector3.UP + out * 0.35).normalized(), randf_range(1.9, 2.6), 0.02 + 0.02 * (i % 3))
	var ways := PackedVector3Array()
	for point in points:
		ways.append(Vector3.UP)
	AbyssSparks.throw_from(level(), AbyssSparks.Kind.SMOKE, points, ways, mini(areas.size() * 2, 20), SPIKES, 4.0, 45.0)
	AbyssSparks.throw_from(level(), AbyssSparks.Kind.EMBER, points, ways, mini(areas.size() * 3, 30), SPIKES, 11.0, 45.0)
	lord.sound(&"ruin_blast", middle)


## It comes down after a wave; the last time everything it has left goes into the ground.
func ruin_lands(is_last: bool) -> void:
	pound(WINGS, 7.5 if is_last else 5.0, 1.6 if is_last else 1.2)
	lord.sound(&"ruin_last" if is_last else &"pounce_impact", lord.feet())
	if not is_last:
		return
	AbyssShock.roll(level(), lord.feet() + Vector3.UP * 0.05, 14.0, WINGS, 1.3, 0.7)
	AbyssRupture.burst(level(), lord.feet(), 7.0, 11, look(), 1.3).with_stones(14, 24).with_crystals(26, Vector3.ZERO, 2.4).crystals_of(SPIKES) \
			.with_embers(24, 8).smoulder(2.4)
	AbyssFlash.light(level(), lord.feet() + Vector3.UP * 3.0, look(), 20.0, 8.0, 0.7)
	lord.model().feed_core(0.7)


## What is left of its power is drawn back into its breast.
func power_returns(seconds: float) -> void:
	AbyssSparks.gather(level(), lord.breast(), 6.0, seconds, 34, look())
	lord.sound(&"power_return", lord.feet())
#endregion


#region Stages
## Its armour gives way: light in the cracks (DemonLordModel.strain), and embers forced out of them.
func armour_cracks(seconds: float) -> void:
	var heart := lord.feet() + Vector3.UP * 3.6
	AbyssSparks.throw(level(), AbyssSparks.Kind.CHIP, heart, Vector3.UP, 24, look(), 9.0, 80.0, 1.2)
	AbyssSparks.throw(level(), AbyssSparks.Kind.EMBER, heart, Vector3.UP, 22, look(), 9.0, 85.0, 1.0)
	AbyssFlash.light(level(), heart, look(), 10.0, 5.0, 0.35)
	AbyssRupture.burst(level(), lord.feet() + lord._facing() * 1.5, 2.6, 7, look(), 0.8).with_stones(6, 8).smoulder(seconds)
	lord.sound(&"armour_crack", heart)


func armour_goes() -> void:
	var heart := lord.feet() + Vector3.UP * 3.4
	AbyssShock.roll(level(), lord.feet() + Vector3.UP * 0.05, 7.0, look(), 1.1, 0.5)
	AbyssFire.rise(level(), lord.feet(), 4.2, 1.5, look(), 0.6)
	AbyssFlash.light(level(), heart, look(), 14.0, 6.0, 0.5)
	AbyssSparks.throw(level(), AbyssSparks.Kind.SMOKE, heart, Vector3.UP, 14, look(), 3.0, 80.0, 1.2)


## The true body: wings out of its back joint by joint, black smoke rolling round them, splinters of bone shed.
func body_opens() -> void:
	var back := lord.feet() + Vector3.UP * 4.2 - lord._facing()
	lord.ripple(lord.breast(), 7.0, MAGIC)
	AbyssSparks.gather(level(), lord.breast(), 4.0, 0.7, 26, WINGS)
	AbyssSparks.throw(level(), AbyssSparks.Kind.SMOKE, back, Vector3.UP - lord._facing(), 18, WINGS, 3.0, 70.0, 1.6)
	AbyssSparks.throw(level(), AbyssSparks.Kind.CHIP, back, Vector3.UP - lord._facing(), 20, preload("res://art/vfx/demon/looks/bone.tres"), 7.0, 60.0, 0.8)


## Its wings are out to their full span.
func wings_are_out() -> void:
	AbyssShock.roll(level(), lord.feet() + Vector3.UP * 0.05, 9.0, WINGS, 1.2, 0.6)
	lord.ripple(lord.feet() + Vector3.UP * 4.0, 13.0, WINGS)
	AbyssFlash.light(level(), lord.feet() + Vector3.UP * 4.0, WINGS, 15.0, 6.0, 0.5)
#endregion


#region Parts
func part(part_name: String) -> Node3D:
	return lord.find_child(part_name, true, false) as Node3D


## Thicker while the lord strings its blows together.
func _weight() -> float:
	return COMBO_WEIGHT if lord.move != null and lord.move.id == &"lord_combo" else 1.0


## The fire of its sword or of a fist, made the first time it burns.
func _fire_of(part_name: String, from: Vector3, to: Vector3, alone: bool) -> AbyssBladeFire:
	if not _fires.has(part_name):
		var thing := part(part_name)
		if thing == null:
			return null
		_fires[part_name] = AbyssBladeFire.hang_on(thing, from, to, look(), alone)
	return _fires[part_name]


## Its sword burns low for as long as strength is over 0.
func burn_low(strength: float) -> void:
	var fire := _fire_of("Weapon", HILT, POINT, false)
	if fire != null:
		fire.burn_low(strength)


## The move is over or cut: no fire is left on its body.
func let_go() -> void:
	for fire: AbyssBladeFire in _fires.values():
		fire.put_out()
	trail_wings(false)
	trail_smoke(false)
	_dash_fire = null
#endregion
