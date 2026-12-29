extends DemonScene
## The Demon Lord steps out of a tear in the sky behind him, his cape over him, and drives his sword into the ground he means to
## stand on. His fight turns: his armour cracks with the light in him, bends him double, and he throws it off. Once more after he fell: he comes up out of his own ash.

const ENTER_SHOT := {"from": 28.0, "to": 12.0, "drift": -6.0, "pitch": [-4.0, -7.0, -7.0], "shown": [16.8, 14.2, 12.2],
		"focus": [6.2, 4.7, 4.7], "kicks": [0.3], "again": [0.5], "clear": 3.5, "shade": 0.4}
const TURN_SHOT := {"from": -26.0, "to": -6.0, "drift": 7.0, "pitch": [4.0, -8.0, -10.0], "shown": [12.5, 8.4, 19.8],
		"focus": 3.4, "rise": 3.1, "lean": 0.0, "build": 0.85, "crawl": 0.34, "snap": 1.3, "after": 0.65,
		"hitstop": 0.24, "hold": 2.7, "kicks": [0.3, 0.5, 0.68, 0.84], "again": [0.2, 1.9], "clear": 3.0, "shade": 0.4}
## He has been taken for dead. The lens lies on the ground before the heap of ash and goes up with him.
const RISE_SHOT := {"from": 24.0, "to": 8.0, "drift": -8.0, "pitch": [6.0, -6.0, -12.0], "shown": [8.4, 11.0, 18.6],
		"focus": 2.8, "rise": 3.5, "lean": 0.0, "build": 0.62, "crawl": 0.3, "snap": 1.3, "after": 0.65,
		"hitstop": 0.26, "hold": 2.7, "kicks": [0.12, 0.4, 0.62, 0.8, 0.92], "again": [0.75, 1.7], "clear": 3.0, "shade": 0.4}
const LordSeal := preload("res://entities/enemy/demon/boss/demon_lord/lord_seal.gd")
const HEIGHT := 4.0
const BEHIND := 4.0
const TEAR := Vector2(7.7, 10.8)

var _lord: DemonLord
var _gate: AbyssPortal
var _comes_back := false


#region He comes
func _enter() -> void:
	_lord = demon as DemonLord
	hang(HEIGHT)
	settle(4)
	body.visible = false
	_lord.sound(&"gate_cast", feet())
	_gate = AbyssPortal.tear(field, feet() - ahead() * BEHIND + Vector3.UP * (HEIGHT + 1.4), demon.global_rotation.y, TEAR, paint, 0.26)
	AbyssSparks.gather(field, _gate.global_position, 6.0, 0.4, some(28), paint)
	cue(0.2, func() -> void:
		body.visible = true
		_gate.pulse()
		_lord.sound(&"gate_open", feet())
		AbyssFlash.light(field, _gate.global_position + ahead(), paint, 14.0, 5.0, 0.4)
		demon.take_pose(&"plant", LAND - 0.2))
	cue(LAND + 0.55, func() -> void:
		demon.take_pose(&"stare", 0.2)
		_lord.fx.sword_fire(0.7, 1.0, true))
	cue(LAND + 0.78, _look)
	cue(LAND + 1.0, _gate.shut)


func _each(t: float) -> void:
	if is_entering and t < LAND:
		hang(HEIGHT * (1.0 - pow(clampf((t - 0.24) / (LAND - 0.24), 0.0, 1.0), 2.0)))
	elif _comes_back and t < DemonBoss.TURN_AT:
		_lord.ash_left(1.0 - smoothstep(0.25, DemonBoss.TURN_AT, t))


## Out of the tear and over the ground to where he stands.
func place(t: float) -> Transform3D:
	var left := 1.0 - smoothstep(0.2, LAND, t)
	return Transform3D(Basis(), Vector3(0.0, 0.0, -BEHIND * left))


func _arrive() -> void:
	demon.show_blow()
	var at := feet() + ahead() * 1.6
	_lord.sound(&"plant_impact", at)
	_lord.sound(&"throne_fire", at)
	AbyssFlash.light(field, at + Vector3.UP * 2.0, paint, 16.0, 6.0, 0.5)
	AbyssRupture.web(field, at, 7.0, 9, paint, 1.3).with_stones(some(12), some(12)).smoulder(1.8)
	AbyssShock.roll(field, at + Vector3.UP * 0.05, 9.0, paint, 1.3, 0.5)
	AbyssFire.rise(field, at, 5.0, 1.2, paint, 0.7)
	AbyssSparks.throw(field, AbyssSparks.Kind.CHIP, at + Vector3.UP * 0.3, Vector3.UP, some(26), paint, 11.0, 65.0, 0.8)
	# A ring of fire stands up round him.
	var ways := ways_round(some(8))
	for i in ways.size():
		cue(LAND + 0.05 + 0.025 * i, func() -> void: AbyssFire.rise(field, at + ways[i] * 5.2, 3.0, 0.8, paint, 0.6))


func _look() -> void:
	demon.show_blow()
	_lord.sound(&"breath", feet())
	_lord.model().feed_core(1.0)
#endregion


#region His fight turns
func _turn() -> void:
	_lord = demon as DemonLord
	_comes_back = _lord.is_rising()
	if _comes_back:
		_stir()
		return
	_lord.model().strain(DemonBoss.TURN_AT)
	_lord.fx.armour_cracks(2.0)
	cue(0.25, func() -> void:
		AbyssSparks.gather(field, _lord.breast(), 5.0, DemonBoss.TURN_AT - 0.3, some(38), paint)
		_lord.sound(&"eye_windup", _lord.breast()))
	for i in 3:
		cue(0.4 + 0.3 * i, func() -> void:
			var heart := _lord.breast()
			_lord.sound(&"armour_crack", heart, 0.9 + 0.12 * i)
			AbyssSparks.throw(field, AbyssSparks.Kind.EMBER, heart, ahead() + Vector3.UP, some(12), paint, 9.0, 80.0, 0.8)
			AbyssFlash.light(field, heart, paint, 9.0, 2.5 + i, 0.25)
			AbyssRupture.burst(field, feet(), 2.4 + 0.8 * i, 5 + i, paint, 0.6 + 0.15 * i).with_stones(2, 5))


## The plates fly and he is thrown open by the second stage itself: DemonLord._on_stage, DemonLordModel._shed.
func _break_out() -> void:
	if _comes_back:
		_stand_up()
		return
	var at := feet()
	_lord.sound(&"ruin_blast", at)
	AbyssFlash.light(field, _lord.breast(), paint, 18.0, 7.0, 0.6)
	AbyssRupture.web(field, at, 8.0, 10, paint, 1.4).with_stones(some(14), some(14)).smoulder(2.2)
	AbyssShock.roll(field, at + Vector3.UP * 0.05, 12.0, paint, 1.6, 0.6)
	AbyssFire.rise(field, at, 8.0, 2.0, paint, 0.9)
	var ways := ways_round(some(9))
	for i in ways.size():
		cue(DemonBoss.TURN_AT + 0.05 + 0.03 * i, func() -> void: AbyssFire.rise(field, at + ways[i] * 6.0, 3.6, 0.9, paint, 0.7))
	AbyssSparks.throw(field, AbyssSparks.Kind.EMBER, _lord.breast(), Vector3.UP, some(34), paint, 14.0, 85.0, 1.0)
	cue(DemonBoss.TURN_AT + 0.3, _raise_the_sun)
	# In flesh now, his arms go wide under it.
	cue(DemonBoss.TURN_AT + 0.75, func() -> void:
		demon.take_pose(&"sun_out", 0.4)
		_lord.sound(&"sun_far", feet(), 1.6))
	cue(DemonBoss.TURN_AT + 1.15, func() -> void:
		demon.show_blow()
		_lord.eclipse.raise_sun().burn(true, 1.1)
		_lord.model().feed_core(0.7)
		_lord.sound(&"sun_burst", feet())
		AbyssShock.roll(field, feet() + Vector3.UP * 0.05, 16.0, LordFx.WINGS, 1.6, 0.7)
		AbyssFlash.light(field, feet() + Vector3.UP * 6.0, LordFx.WINGS, 24.0, 6.0, 0.6))


## The black sun of his rite comes up over him out of a sign on the ground.
func _raise_the_sun() -> void:
	var seal := LordSeal.new()
	field.add_child(seal)
	seal.global_position = feet() + Vector3.UP * 0.1
	seal.open(LordFx.MAGIC, 13.0, 3.0)
	_lord.eclipse.raise_sun()
	_lord.eclipse.film(true)
	_lord.sound(&"sun_rises", feet())
	AbyssSparks.gather(field, feet() + Vector3.UP * LordSun.HEIGHT, 6.0, 0.6, some(30), LordFx.WINGS)
#endregion


#region He was not dead
## One beat of a heart in the ash. The ash is drawn back into it, he comes up on his knees and is bent by what grows in him.
func _stir() -> void:
	_lord.ash_left(1.0)
	for i in 4:
		cue([0.02, 0.45, 0.8, 1.05][i], func() -> void:
			var heart := feet() + ahead() * lerpf(1.4, 0.4, i / 3.0) + Vector3.UP * lerpf(0.9, 2.6, i / 3.0)
			_lord.sound(&"heart", heart, 0.8 + 0.25 * i)
			_lord.ripple(heart, 2.6 + 1.2 * i, paint)
			AbyssFlash.light(field, heart, paint, 7.0 + 2.0 * i, 2.5 + i, 0.3)
			AbyssSparks.gather(field, heart, 4.0 + 1.2 * i, 0.5, some(16 + 8 * i), paint if i % 2 == 0 else LordFx.WINGS))
	cue(0.5, func() -> void:
		_lord.model().stir(&"broken", 10.0)
		_lord.sound(&"plate_clank", feet()))
	cue(0.95, func() -> void:
		_lord.model().stir(&"strain", 10.0)
		_lord.sound(&"power_return", feet())
		AbyssRupture.burst(field, feet(), 4.0, 8, LordFx.WINGS, 0.9).with_stones(4, 7))


## His wings tear out of him (DemonLord._on_stage, DemonLordModel._dress) in a column of violet fire.
func _stand_up() -> void:
	var at := feet()
	_lord.sound(&"ruin_last", at)
	AbyssFlash.light(field, _lord.breast(), LordFx.WINGS, 22.0, 8.0, 0.7)
	AbyssRupture.web(field, at, 9.0, 11, LordFx.WINGS, 1.5).with_stones(some(16), some(16)).smoulder(2.4)
	AbyssShock.roll(field, at + Vector3.UP * 0.05, 14.0, LordFx.WINGS, 1.8, 0.6)
	var ways := ways_round(some(9))
	for i in ways.size():
		cue(DemonBoss.TURN_AT + 0.05 + 0.03 * i, func() -> void: AbyssFire.rise(field, at + ways[i] * 6.0, 4.2, 1.0, LordFx.WINGS, 0.7))
	cue(DemonBoss.TURN_AT + 0.45, func() -> void:
		var seal := LordSeal.new()
		field.add_child(seal)
		seal.global_position = at + Vector3.UP * 0.1
		seal.open(LordFx.MAGIC, 15.0, 2.4))
	# Up to his whole height, and he roars.
	cue(DemonBoss.TURN_AT + 1.0, func() -> void: demon.take_pose(&"roar", 0.3))
	cue(DemonBoss.TURN_AT + 1.35, func() -> void:
		demon.show_blow()
		_lord.model().feed_core(1.0)
		_lord.sound(&"body_opens", _lord.breast())
		AbyssShock.roll(field, at + Vector3.UP * 0.05, 18.0, paint, 1.6, 0.7)
		_lord.ripple(_lord.breast(), 12.0, LordFx.WINGS))
#endregion
