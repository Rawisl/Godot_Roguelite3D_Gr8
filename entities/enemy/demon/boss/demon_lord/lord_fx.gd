class_name LordFx
extends RefCounted
## What the moves of the Demon Lord look like, put together from the abyss kit (art/vfx/abyss/): the lord calls windup()
## and hit(), the rest is for moves with beats of their own. Crimson is the lord's strength and its blows, violet is the
## abyss: the rite, its wings and the crystal it forces out of the ground. Everything here is only a picture.

const BladeGlow := preload("res://entities/enemy/demon/boss/abyss_duelist/blade_glow.gd")
const LordSeal := preload("res://entities/enemy/demon/boss/demon_lord/lord_seal.gd")
const MAGIC := preload("res://art/vfx/demon/looks/lord_magic.tres")
const SPIKES := preload("res://art/vfx/demon/looks/lord_spikes.tres")
const WINGS := preload("res://art/vfx/demon/looks/lord_void.tres")
const WING_POOL := preload("res://art/materials/demon_lord_wing_fire.tres")
## Pools of the wings burn violet, the lord's own crimson.
const VIOLET_POOLS: Array[StringName] = [&"wing_glide"]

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
## Metres from its feet to each fist as they come down, to the side and ahead.
const FIST_SIDE := 1.1
const FIST_AHEAD := 2.6
## The palm of its bare claw, and the points of the fingers, in the space of that hand.
const CLAW_PALM := Vector3(0.02, -0.4, -0.3)
const CLAW_TIPS := Vector3(0.0, -1.6, 0.0)
## The middle of the head of its hammer, in the space of that, and metres before its feet it strikes the ground.
const HAMMER_HEAD := Vector3(0.0, -0.1, 2.75)
const HAMMER_AHEAD := 4.6
## Seconds before a blow lands its fire is drawn in: the arm is on its way by then (DemonLordModel.THROW_LEAD).
const LEAD := 0.09
## A blow in the lord's chain is thicker and brighter, not fuller.
const COMBO_WEIGHT := 1.2

var lord: DemonLord
var _fires: Dictionary[String, AbyssBladeFire] = {}
var _wing_trails: Array[AbyssTrail] = []
var _wake: Array[AbyssSparks] = []
var _dash_fire: AbyssBlaze
## Seconds until the breath sets the next ground on fire.
var _breath_clock := 0.0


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
		&"armour_stomp" when lord.model().has_hammer():
			hammer_fire(m.windup)
			lord.sound(&"hammer_windup", lord.feet(), 1.2 / m.windup)
		&"armour_stomp":
			fists(m, look())
			lord.sound(&"fists_windup", lord.feet(), 0.85 / m.windup)
		&"pounce":
			fists(m, WINGS)
			lord.sound(&"fists_windup", lord.feet(), 0.85 / m.windup)
		&"lord_charge":
			sword_fire(m.windup, 1.2, true)
			AbyssSparks.gather(level(), lord.feet() + Vector3.UP * 1.4 - lord._facing() * 1.8, 2.8, m.windup, 16, look())
			lord.sound(&"charge_windup", lord.feet(), 1.1 / m.windup)
		&"wing_glide", &"black_apocalypse":
			_light_wings(m.windup)
			AbyssSparks.gather(level(), lord.feet() + Vector3.UP * 4.5 - lord._facing(), 4.5, m.windup, 24, WINGS)
			if m.id == &"wing_glide":
				lord.sound(&"wing_windup", lord.feet(), 0.9 / m.windup)
		_:
			lord.charge_on("ForeL", m.windup, 1.5, FIST_L)
			lord.charge_on("ForeR", m.windup, 1.5, FIST_R)


## The greatsword catches fire, drawn into the steel in the last moment and let go with the blow.
func sword_fire(seconds: float, strength: float, runs_up: bool, from: float = 0.0) -> void:
	var fire := _fire_of("Weapon", HILT, POINT, false)
	if fire != null:
		fire.wear(look())
		fire.catching_from(from).charge(maxf(seconds - LEAD, 0.05), strength * _weight(), runs_up)


## Fire over one forearm and fist.
func hand_fire(part_name: String, fist: Vector3, seconds: float, strength: float, colours: DemonFxLook) -> void:
	var fire := _fire_of(part_name, ELBOW_L, fist * 1.15, true)
	if fire == null:
		return
	fire.wear(colours)
	fire.charge(maxf(seconds - LEAD, 0.05), strength)


## Its claw burns, from the palm out to the points of its fingers.
func claw_fire(seconds: float, strength: float, colours: DemonFxLook) -> void:
	var fire := _fire_of("HandL", Vector3(0.0, -0.1, 0.0), CLAW_TIPS, true)
	if fire != null:
		fire.wear(colours)
		fire.charge(maxf(seconds - LEAD, 0.05), strength)
	lord.charge_on("HandL", seconds, 0.8, CLAW_PALM)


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
		&"armour_stomp" when lord.model().has_hammer():
			hammer_falls(area.reach, 1.2)
			_creep(area)
		&"armour_stomp":
			pound(look(), area.reach, 1.0)
			# What slows whoever stood there: dust and dull light that crawls out low over the ground.
			_creep(area)
			lord.sound(&"fists_impact", area.origin)
		&"pounce":
			pound(WINGS, area.reach * 1.2, 1.35)
			lord.sound(&"pounce_impact", area.origin)


## The head of the hammer burns, up to where it is held.
func hammer_fire(seconds: float) -> void:
	var fire := _fire_of("PlateHammer", Vector3(0.0, 0.0, 1.9), Vector3(0.0, 0.0, 3.3), true)
	if fire != null:
		fire.wear(look())
		fire.charge(maxf(seconds - LEAD, 0.05), 2.0)
	lord.charge_on("PlateHammer", seconds, 2.2, HAMMER_HEAD)


## Where the hammer comes down.
func hammer_spot() -> Vector3:
	return lord.feet() + (lord._facing() * HAMMER_AHEAD - lord._facing().cross(Vector3.UP) * 0.7) * lord.big()


## One point of contact, and all of its weight in it.
func hammer_falls(reach: float, weight: float) -> void:
	var at := hammer_spot()
	AbyssShock.roll(level(), at + Vector3.UP * 0.05, reach, look(), 1.2 * weight, 0.4)
	AbyssRupture.burst(level(), at, reach * 0.62, 9, look(), 1.2 * weight).with_stones(14, 20).with_crystals(10, Vector3.ZERO, 2.2 * weight) \
			.crystals_of(SPIKES).with_embers(16, 9.0).smoulder(1.6)
	AbyssSparks.throw(level(), AbyssSparks.Kind.SMOKE, at + Vector3.UP * 0.2, Vector3.UP, 12, look(), 4.5, 75.0, 0.5)
	AbyssFlash.light(level(), at + Vector3.UP * 1.2, look(), 12.0, 6.5 * weight, 0.4)
	lord.sound(&"hammer_impact", at, 1.08 - 0.08 * weight)


## The blow, and the ring of ground that gives because of it.
func quake(area: DemonArea, index: int) -> void:
	hammer_falls(4.5, 0.8 + 0.15 * index)
	if index == 0:
		return
	AbyssShock.roll(level(), area.origin + Vector3.UP * 0.05, area.reach, look(), 1.1, 0.35)
	var starts: Array = []
	var middle := (area.inner + area.reach) * 0.5
	var count := 9 + 4 * index
	for i in count:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / count)
		starts.append([area.origin + out * middle, out.cross(Vector3.UP) if i % 2 == 0 else out, (area.reach - area.inner) * 0.6])
	AbyssRupture.from_places(level(), starts, look(), 1.0).with_stones(mini(count, 16), 14).crystals_of(SPIKES).smoulder(1.0)


## 0 the hammer on its left, 1 the sword on its right, 2 both before it.
func twin_blow(area: DemonArea, index: int) -> void:
	if index == 2:
		hammer_falls(6.0, 1.2)
		AbyssRupture.along(level(), area.origin + area.way * 1.5, area.way, area.reach - 1.5, look(), 1.1, 0.16).with_stones(10, 14).smoulder(1.4)
		return
	var over := area.origin + Vector3.UP * SWEEP_HEIGHT * lord.big()
	AbyssBlade.sweep(level(), over, area.way, area.reach, area.arc_deg * (-1.0 if index == 0 else 1.0), look(), 3.4 if index == 0 else 2.4, 0.9,
			4.0, 0.16).linger(0.3).with_embers(20, 10.0).with_chips(14, 11.0)
	AbyssScar.arc(level(), area.origin, area.way, area.reach * 0.85, area.arc_deg * 0.95, look(), 1.2 if index == 0 else 0.8, 0.16).with_dust(8, 8).smoulder(0.7)
	lord.sound(&"hammer_impact" if index == 0 else &"sweep_end", area.origin + area.way * 4.0, 1.15)


## The point of its sword goes before it all the way.
func lunges(area: DemonArea, seconds: float) -> void:
	AbyssBlade.thrust(level(), area.origin + Vector3.UP * 1.9, area.way, area.reach + 2.5, area.width * 0.55, look(), 1.1, seconds * 0.8) \
			.linger(0.25).with_embers(18, 13.0)
	AbyssScar.line(level(), area.origin, area.way, area.reach, look(), 1.2, seconds).with_dust(8, 8).smoulder(0.8)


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
	var over := area.origin + Vector3.UP * SWEEP_HEIGHT * lord.big()
	var round_deg := area.arc_deg if area.shape == DemonArea.Shape.CONE else 340.0
	var way := area.way if area.shape == DemonArea.Shape.CONE else lord._facing()
	AbyssBlade.sweep(level(), over, way, area.reach, round_deg, look(), 2.5, 0.85 * _weight(), 4.0, 0.17).linger(0.3) \
			.with_embers(26, 10.0).with_chips(22, 11.0)
	AbyssScar.arc(level(), area.origin, way, area.reach * 0.88, round_deg * 0.95, look(), 0.9, 0.17).with_dust(8, 8).smoulder(0.7)
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for i in 12:
		var out := way.rotated(Vector3.UP, deg_to_rad(round_deg) * ((i + 0.5) / 12.0 - 0.5))
		points.append(area.origin + out * area.reach * 0.8 + Vector3.UP * 0.25)
		ways.append((out + Vector3.UP * 0.2).normalized())
	AbyssSparks.throw_from(level(), AbyssSparks.Kind.SMOKE, points, ways, 16, look(), 6.0, 12.0)
	lord.sound(&"sweep_end", area.origin)


## Where its two fists come down.
func fist_spots() -> Array[Vector3]:
	var ahead := lord.feet() + lord._facing() * FIST_AHEAD * lord.big()
	var side := lord._facing().cross(Vector3.UP) * FIST_SIDE * lord.big()
	return [ahead - side, ahead + side]


## Two points of contact, one under each fist: each breaks the ground and sends off a wave of its own.
func pound(colours: DemonFxLook, reach: float, weight: float) -> void:
	for at in fist_spots():
		AbyssShock.roll(level(), at + Vector3.UP * 0.05, reach * 0.72, colours, 0.9 * weight, 0.42)
		AbyssRupture.burst(level(), at, reach * 0.55, 6, look(), weight).with_stones(7, 10).with_crystals(6, Vector3.ZERO, 1.9 * weight) \
				.crystals_of(SPIKES).smoulder(1.5)
		AbyssSparks.throw(level(), AbyssSparks.Kind.SMOKE, at + Vector3.UP * 0.2, Vector3.UP, 7, colours, 3.5, 70.0, 0.4)
		AbyssSparks.throw(level(), AbyssSparks.Kind.EMBER, at + Vector3.UP * 0.2, Vector3.UP, 12, colours, 11.0, 60.0, 0.3)
	AbyssFlash.light(level(), lord.feet() + lord._facing() * FIST_AHEAD * lord.big() + Vector3.UP * 1.2, colours, 10.0, 5.0 * weight)


func _creep(area: DemonArea) -> void:
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for i in 12:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 12.0)
		points.append(area.origin + out * area.reach * 0.55 + Vector3.UP * 0.1)
		ways.append(out)
	AbyssSparks.throw_from(level(), AbyssSparks.Kind.SMOKE, points, ways, 14, look(), 4.0, 10.0)
	AbyssShock.roll(level(), area.origin + Vector3.UP * 0.03, area.reach, look(), 0.3, 0.6)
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
	AbyssBlade.sweep(level(), lord.feet() + Vector3.UP * SWEEP_HEIGHT * lord.big(), lord._facing(), 4.8, 210.0, WINGS, 1.9, 0.6, 5.0, 0.15).linger(0.3) \
			.with_embers(20, 9.0)
	AbyssSparks.throw(level(), AbyssSparks.Kind.SMOKE, lord.feet() + Vector3.UP * 0.4, lord._facing(), 10, WINGS, 5.0, 50.0, 0.8)
	lord.sound(&"wing_close", lord.feet())


func tick(delta: float) -> void:
	for i in _wing_trails.size():
		var wing := _wing_trails[i].get_parent() as Node3D
		var mirror := Vector3(1.0 if i == 0 else -1.0, 1.0, 1.0)
		_wing_trails[i].follow(wing.to_global(WING_ROOT.lerp(WING_TIP, 0.55) * mirror), wing.to_global(WING_TIP * mirror), delta)
#endregion


#region The rite under the sun
## The ground at its feet burns: it breaks open and fire stands up all over it.
func sun_burns_near(area: DemonArea) -> void:
	var at := area.origin
	AbyssFlash.light(level(), at + Vector3.UP * 2.0, look(), 15.0, 7.0, 0.45)
	AbyssRupture.web(level(), at, area.reach, 10, look(), 1.2).with_stones(12, 16).smoulder(1.4)
	AbyssShock.roll(level(), at + Vector3.UP * 0.05, area.reach, look(), 1.2, 0.4)
	for i in 9:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 9.0)
		AbyssFire.rise(level(), at + out * area.reach * (0.45 if i % 3 == 0 else 0.78), 3.4, 1.0, look(), 0.6)
	lord.sound(&"sun_burn", at)


## All but the ground at its feet burns, out to where it ends.
func sun_burns_far(area: DemonArea) -> void:
	var at := area.origin
	AbyssFlash.light(level(), at + Vector3.UP * 3.0, WINGS, 24.0, 7.0, 0.5)
	AbyssShock.roll(level(), at + Vector3.UP * 0.05, area.reach, WINGS, 1.6, 0.7)
	var starts: Array = []
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for i in 26:
		var out := Vector3.BACK.rotated(Vector3.UP, i * 2.4)
		var place := at + out * sqrt(lerpf(pow(area.inner + 1.0, 2.0), pow(area.reach * 0.9, 2.0), (i + 0.5) / 26.0))
		points.append(place + Vector3.UP * 0.2)
		ways.append((Vector3.UP + out * 0.3).normalized())
		if i % 2 == 0:
			starts.append([place, out.cross(Vector3.UP), 3.4])
		else:
			AbyssFire.rise(level(), place, 3.6, 1.1, WINGS, 0.6)
	AbyssRupture.from_places(level(), starts, WINGS, 1.0).with_stones(12, 14).smoulder(1.2)
	AbyssSparks.throw_from(level(), AbyssSparks.Kind.EMBER, points, ways, 40, WINGS, 11.0, 40.0)
	AbyssSparks.throw_from(level(), AbyssSparks.Kind.SMOKE, points, ways, 24, WINGS, 4.0, 60.0)
	lord.sound(&"sun_burst", at)


## What the eye sends out over the field: a low wave from the lord.
func look_goes_out(reach: float) -> void:
	AbyssShock.roll(level(), lord.feet() + Vector3.UP * 0.05, minf(reach, 24.0), MAGIC, 1.0, 0.45)
	AbyssFlash.light(level(), lord.breast(), MAGIC, 22.0, 6.0, 0.35)


## Dust and sparks are drawn in over the ground.
func pit_draws(reach: float, hole: float) -> void:
	AbyssSparks.gather(level(), lord.feet() + Vector3.UP * 0.6, reach * 0.55, 0.7, 22, WINGS)
	AbyssSparks.gather(level(), lord.feet() + Vector3.UP * 0.4, hole, 0.5, 14, look())


func pit_bursts(area: DemonArea) -> void:
	var at := area.origin
	AbyssFlash.light(level(), at + Vector3.UP * 2.0, WINGS, 17.0, 8.0, 0.5)
	AbyssShock.roll(level(), at + Vector3.UP * 0.05, area.reach * 1.1, WINGS, 1.5, 0.45)
	AbyssRupture.burst(level(), at, area.reach, 11, look(), 1.3).with_stones(14, 22).with_crystals(16, Vector3.ZERO, 2.2).crystals_of(SPIKES) \
			.with_embers(22, 8).smoulder(1.6)
	AbyssFire.rise(level(), at, 6.5, 1.8, WINGS, 0.8)
	lord.sound(&"pit_burst", at)


## Its sword in the rite: 0 torn up out of the ground, 1 round before it, 2 down, and three lines run out from there.
func dusk_cut(areas: Array[DemonArea], index: int) -> void:
	var at := areas[0].origin
	var way := lord._facing()
	if index == 1:
		AbyssBlade.sweep(level(), at + Vector3.UP * SWEEP_HEIGHT * lord.big(), way, areas[0].reach, areas[0].arc_deg, WINGS, 2.8, 0.95, 4.0, 0.16).linger(0.3) \
				.with_embers(22, 10.0).with_chips(14, 11.0)
		AbyssScar.arc(level(), at, way, areas[0].reach * 0.85, areas[0].arc_deg * 0.95, WINGS, 1.0, 0.16).with_dust(8, 8).smoulder(0.8)
		lord.sound(&"sweep_end", at + way * 4.0)
		return
	for area in areas:
		AbyssBlade.thrust(level(), area.origin + Vector3.UP * 0.5, area.way, area.reach, area.width * 0.8, WINGS, 1.0, 0.16).linger(0.3).with_embers(12, 12.0)
		AbyssRupture.along(level(), area.origin, area.way, area.reach, WINGS, 1.0, 0.18).with_stones(8, 12).with_crystals(6, area.way, 1.7) \
				.crystals_of(SPIKES).smoulder(1.2)
	AbyssBlade.sweep(level(), at + Vector3.UP * 2.2, way, 6.5, 120.0, WINGS, 2.4, 0.8, 90.0, 0.13, -40.0 if index == 0 else 42.0).linger(0.3)
	AbyssFlash.light(level(), at + way * 3.0 + Vector3.UP * 1.5, WINGS, 11.0, 5.0, 0.3)
	lord.sound(&"cleave_impact", at + way * 4.0)


## It sinks into its own shadow, or is out of it again.
func into_shadow() -> void:
	var at := lord.feet()
	AbyssSparks.throw(level(), AbyssSparks.Kind.SMOKE, at + Vector3.UP * 1.6, Vector3.UP, 14, WINGS, 3.5, 85.0, 1.4)
	AbyssShock.roll(level(), at + Vector3.UP * 0.05, 3.6, WINGS, 0.5, 0.3)


func out_of_shadow() -> void:
	var at := lord.feet()
	AbyssShock.roll(level(), at + Vector3.UP * 0.05, 4.2, WINGS, 0.9, 0.3)
	AbyssFire.rise(level(), at, 4.6, 1.5, WINGS, 0.45)
	AbyssSparks.throw(level(), AbyssSparks.Kind.SMOKE, at + Vector3.UP * 0.6, Vector3.UP, 12, WINGS, 7.0, 45.0, 1.2)
	AbyssSparks.throw(level(), AbyssSparks.Kind.EMBER, at + Vector3.UP * 0.4, Vector3.UP, 18, WINGS, 11.0, 50.0, 0.8)
	lord.sound(&"claw_rise", at)


## Four fingers tear the air and the ground side by side. is_back: the same from its other side.
func claw_rakes(area: DemonArea, is_back: bool) -> void:
	var round_deg := area.arc_deg * (1.0 if is_back else -1.0)
	for i in 3:
		AbyssBlade.sweep(level(), area.origin + Vector3.UP * (1.1 + 0.55 * i), area.way, area.reach * (0.94 - 0.1 * i), round_deg, WINGS, 0.8, 0.7,
				8.0, 0.13).linger(0.22)
	for i in 4:
		AbyssScar.arc(level(), area.origin, area.way, area.reach * (0.5 + 0.14 * i), area.arc_deg * (0.92 - 0.06 * i), WINGS, 0.45, 0.14).smoulder(0.8)
	var ahead := area.origin + area.way * area.reach * 0.6 + Vector3.UP
	AbyssSparks.throw(level(), AbyssSparks.Kind.EMBER, ahead, area.way.cross(Vector3.UP) * (-1.0 if is_back else 1.0), 22, WINGS, 12.0, 40.0, 1.2)
	AbyssSparks.throw(level(), AbyssSparks.Kind.CHIP, ahead - Vector3.UP * 0.7, area.way, 10, look(), 9.0, 60.0, 1.0)
	lord.sound(&"claw_rake", ahead)


## Its palm comes down flat, and the ground bursts between its fingers.
func claw_falls(area: DemonArea) -> void:
	var at := area.origin
	AbyssShock.roll(level(), at + Vector3.UP * 0.05, area.reach, WINGS, 1.2, 0.35)
	AbyssRupture.burst(level(), at, area.reach * 0.95, 5, WINGS, 1.3).with_stones(12, 18).with_crystals(12, Vector3.ZERO, 2.0).crystals_of(SPIKES) \
			.with_embers(16, 9.0).smoulder(1.4)
	AbyssFire.rise(level(), at, 4.2, 1.4, WINGS, 0.5)
	AbyssFlash.light(level(), at + Vector3.UP * 1.5, WINGS, 12.0, 6.0, 0.35)
	lord.sound(&"pounce_impact", at, 1.12)


## Cracks run out from it, crystal in each.
func rifts_open(strips: Array[DemonArea]) -> void:
	for i in strips.size():
		var strip := strips[i]
		AbyssRupture.along(level(), strip.origin, strip.way, strip.reach, WINGS, 1.0, 0.2).with_stones(4, 6) \
				.with_crystals(6, strip.way, 1.7).crystals_of(SPIKES).smoulder(1.2)
	AbyssFlash.light(level(), lord.feet() + Vector3.UP * 1.5, WINGS, 13.0, 6.0, 0.35)
	AbyssShock.roll(level(), lord.feet() + Vector3.UP * 0.05, 6.0, WINGS, 0.8, 0.35)
	lord.sound(&"rift_open", lord.feet())
#endregion


#region Finishers
## Chains shoot out low over the fan and are drawn back.
func chains_fan(area: DemonArea) -> void:
	for i in 9:
		var out := area.way.rotated(Vector3.UP, deg_to_rad(area.arc_deg) * ((i + 0.5) / 9.0 - 0.5))
		var links := preload("res://entities/enemy/demon/boss/demon_lord/lord_links.tscn").instantiate() as LordLinks
		lord.lend(links, area.origin)
		links.colour(look())
		links.throw_at(lord, Vector3.UP * 1.6 + out * 1.4, area.origin + out * area.reach * (0.96 if i % 2 == 0 else 0.8) + Vector3.UP * 0.5, null, 0.6)
	AbyssShock.roll(level(), area.origin + Vector3.UP * 0.05, 7.0, look(), 0.9, 0.35)
	AbyssFlash.light(level(), area.origin + area.way * 4.0 + Vector3.UP * 1.5, look(), 13.0, 5.0, 0.35)
	lord.sound(&"chains_fan", area.origin + area.way * 4.0)


func goes_dark() -> void:
	AbyssSparks.throw(level(), AbyssSparks.Kind.SMOKE, lord.feet() + Vector3.UP * 2.4, Vector3.UP, 18, WINGS, 4.0, 85.0, 1.6)
	AbyssShock.roll(level(), lord.feet() + Vector3.UP * 0.05, 5.0, WINGS, 0.8, 0.4)


## The last flash is another colour, and brighter: now.
func eyes_flash(at: Vector3, is_last: bool) -> void:
	var colours := look() if is_last else WINGS
	AbyssFlash.light(level(), at, colours, 16.0 if is_last else 10.0, 9.0 if is_last else 4.5, 0.4 if is_last else 0.3)
	lord.ripple(at, 9.0 if is_last else 4.0, colours)
#endregion


#region The true body
## The greatsword burns in the colour of the cut that comes.
func sword_in(colours: DemonFxLook, seconds: float) -> void:
	var fire := _fire_of("Weapon", HILT, POINT, false)
	if fire == null:
		return
	fire.wear(colours)
	fire.charge(maxf(seconds - LEAD, 0.05), 1.3, true)


## A cut all round: far off as a wide ring of steel, at its feet as the sword that goes into the ground.
func slash(area: DemonArea, is_far: bool, colours: DemonFxLook) -> void:
	var at := area.origin
	if is_far:
		AbyssBlade.sweep(level(), at + Vector3.UP * SWEEP_HEIGHT * lord.big(), lord._facing(), area.reach, 340.0, colours, 4.0, 1.0, 4.0, 0.2).linger(0.3) \
				.with_embers(26, 12.0).with_chips(14, 11.0)
		AbyssScar.arc(level(), at, lord._facing(), area.reach * 0.8, 330.0, colours, 0.9, 0.2).with_dust(8, 8).smoulder(0.7)
		AbyssShock.roll(level(), at + Vector3.UP * 0.05, area.reach, colours, 0.8, 0.4)
		return
	AbyssRupture.burst(level(), at, area.reach, 9, colours, 1.1).with_stones(8, 12).with_crystals(8, Vector3.ZERO, 1.8).crystals_of(SPIKES).smoulder(1.0)
	AbyssShock.roll(level(), at + Vector3.UP * 0.05, area.reach, colours, 1.1, 0.35)
	AbyssFire.rise(level(), at, 3.6, 1.6, colours, 0.5)
	AbyssFlash.light(level(), at + Vector3.UP * 1.5, colours, 11.0, 5.0, 0.3)


func echo_dashes(area: DemonArea) -> void:
	AbyssScar.line(level(), area.origin, area.way, area.reach, WINGS, 1.6, 0.2).with_dust(6, 6).smoulder(0.6)
	AbyssSparks.throw(level(), AbyssSparks.Kind.SMOKE, area.origin + Vector3.UP, area.way, 8, WINGS, 8.0, 20.0, 0.6)


func echo_strikes(area: DemonArea) -> void:
	AbyssRupture.burst(level(), area.origin, area.reach, 8, WINGS, 0.9).with_stones(5, 8).smoulder(0.9)
	AbyssShock.roll(level(), area.origin + Vector3.UP * 0.05, area.reach, WINGS, 1.0, 0.35)
	AbyssFlash.light(level(), area.origin + Vector3.UP * 1.5, WINGS, 10.0, 4.0, 0.3)
	lord.sound(&"echo_strike", area.origin)


## The ring that runs out from where it came down.
func wave_runs_out(area: DemonArea) -> void:
	AbyssShock.roll(level(), area.origin + Vector3.UP * 0.05, area.reach, WINGS, 1.7, 0.45)
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for i in 14:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 14.0)
		points.append(area.origin + out * lerpf(area.inner, area.reach, 0.4) + Vector3.UP * 0.2)
		ways.append((out + Vector3.UP * 0.4).normalized())
		if i % 2 == 0:
			AbyssFire.rise(level(), area.origin + out * lerpf(area.inner, area.reach, 0.5), 2.8, 1.0, WINGS, 0.5)
	AbyssSparks.throw_from(level(), AbyssSparks.Kind.CHIP, points, ways, 20, WINGS, 9.0, 30.0)
	AbyssSparks.throw_from(level(), AbyssSparks.Kind.SMOKE, points, ways, 16, WINGS, 6.0, 30.0)
	lord.sound(&"wave_out", area.origin)


## A beam out of its breast to the end of the ground it burns: a wide violet one round a white one.
func breath_starts(tip: Node3D, seconds: float, width: float) -> void:
	for piece: Array in [[width * 0.95, WINGS], [width * 0.35, MAGIC]]:
		var beam := DemonBeam.link(level(), lord, tip, piece[1], seconds + 0.1, piece[0])
		beam.flow_speed = 26.0
		beam.set_lifts(Vector3.UP * 3.4 * lord.big(), Vector3.UP * 0.5)
		lord.keep(beam)
	_breath_clock = 0.0
	AbyssFlash.light(level(), lord.breast(), WINGS, 16.0, 7.0, 0.5)


## The ground it goes over catches fire behind it.
func breath_burns(area: DemonArea, delta: float) -> void:
	_breath_clock -= delta
	if _breath_clock > 0.0:
		return
	_breath_clock = 0.12
	for share: float in [0.3, 0.62, 0.95]:
		var at := area.origin + area.way * area.reach * share
		AbyssFire.rise(level(), at, 2.4, 0.9, WINGS, 0.5)
	AbyssScar.line(level(), area.origin, area.way, area.reach, WINGS, 0.8, 0.05).smoulder(0.5)
	AbyssSparks.throw(level(), AbyssSparks.Kind.EMBER, area.origin + area.way * area.reach + Vector3.UP * 0.4, Vector3.UP, 6, WINGS, 9.0, 60.0, 0.4)


## Everything is drawn in to it, more and more.
func ruin_gathers(share: float) -> void:
	AbyssSparks.gather(level(), lord.breast(), lerpf(7.0, 14.0, share), 0.8, 20 + roundi(20.0 * share), look())
	lord.model().feed_core(0.25 + 0.3 * share)


func ruin_breaks(area: DemonArea) -> void:
	sun_burns_far(area)
	var at := area.origin
	AbyssShock.roll(level(), at + Vector3.UP * 0.05, area.reach, look(), 2.2, 0.8)
	AbyssRupture.web(level(), at, 14.0, 12, look(), 1.5).with_stones(18, 24).smoulder(2.4)
	AbyssFlash.light(level(), at + Vector3.UP * 4.0, look(), 28.0, 9.0, 0.8)
	lord.sound(&"ruin_last", at)


## Worn out, on its knee.
func pants() -> void:
	AbyssSparks.throw(level(), AbyssSparks.Kind.SMOKE, lord.breast() + Vector3.DOWN * 1.2, lord._facing() + Vector3.UP, 4, look(), 1.4, 35.0, 0.4)
	lord.sound(&"breath", lord.global_position)
#endregion


#region Stages
## A plate is torn off its side.
func plate_goes(at: Vector3, way: Vector3) -> void:
	AbyssFlash.light(level(), at, look(), 12.0, 5.0, 0.35)
	lord.ripple(at, 5.0, look())
	AbyssSparks.throw(level(), AbyssSparks.Kind.CHIP, at, way + Vector3.UP * 0.4, 22, look(), 11.0, 55.0, 0.8)
	AbyssSparks.throw(level(), AbyssSparks.Kind.EMBER, at, way + Vector3.UP * 0.3, 24, look(), 12.0, 60.0, 0.7)
	AbyssShock.roll(level(), lord.feet() + Vector3.UP * 0.05, 5.0, look(), 0.8, 0.4)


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
	return COMBO_WEIGHT if lord.move != null and lord.move.id == &"lord_slashes" else 1.0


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
