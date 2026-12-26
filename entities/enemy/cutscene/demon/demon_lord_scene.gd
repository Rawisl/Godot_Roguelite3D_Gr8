extends DemonScene
## The Demon Lord steps out of a tear in the sky behind him, his cape over him, and drives his sword into the ground he means to
## stand on. His fight turns: his armour cracks with the light in him, bends him double, and he throws it off.

const ENTER_SHOT := {"from": 28.0, "to": 12.0, "drift": -6.0, "pitch": [-4.0, -7.0, -7.0], "shown": [14.0, 11.8, 10.2],
		"focus": [5.2, 3.9, 3.9], "kicks": [0.3], "again": [0.5], "clear": 3.5, "shade": 0.4}
const TURN_SHOT := {"from": -26.0, "to": -6.0, "drift": 7.0, "pitch": [4.0, -8.0, -10.0], "shown": [10.4, 7.0, 12.4],
		"focus": 2.8, "rise": 0.9, "lean": 0.0, "build": 0.85, "crawl": 0.34, "snap": 1.3, "after": 0.65,
		"hitstop": 0.24, "hold": 1.6, "kicks": [0.3, 0.5, 0.68, 0.84], "again": [0.2], "clear": 3.0, "shade": 0.4}
const HEIGHT := 3.4
const BEHIND := 3.4
const TEAR := Vector2(6.4, 9.0)

var _lord: DemonLord
var _gate: AbyssPortal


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
	cue(DemonBoss.TURN_AT + 0.5, func() -> void: _lord.fx.sword_fire(0.9, 1.2, true))
#endregion
