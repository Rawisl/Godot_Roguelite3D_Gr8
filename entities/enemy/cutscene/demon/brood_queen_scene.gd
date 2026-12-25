extends DemonScene
## The Brood Queen comes up out of her own nest: the ground breaks over a fire, she rises through it with her wings shut round
## her, throws them open and calls. Her fight turns: she bows over the eggs on her back, they burn and rock and swell
## until the nest cannot hold them, and all of it goes up over her.

const ENTER_SHOT := {"from": -48.0, "to": -20.0, "drift": 10.0, "pitch": [16.0, 3.0, -6.0], "shown": [11.0, 11.0, 13.0],
		"focus": [1.0, 2.6, 4.3], "kicks": [0.2, 0.42, 0.64, 0.82], "again": [0.52], "clear": 5.0, "shade": 0.4}
const TURN_SHOT := {"from": -64.0, "to": -24.0, "drift": 9.0, "pitch": [20.0, 6.0, -8.0], "shown": [12.0, 8.6, 15.0],
		"focus": 3.2, "rise": 1.1, "lean": 0.0, "build": 0.9, "crawl": 0.42, "snap": 1.2, "after": 0.7,
		"hitstop": 0.18, "hold": 1.45, "kicks": [0.3, 0.55, 0.75, 0.9], "again": [0.42], "clear": 4.5, "shade": 0.4}
const DEPTH := 6.4
const NEST := 4.4

var _queen: BroodQueenModel


func _say(cue_name: StringName) -> void:
	(demon as BroodQueen).say(cue_name)


#region She comes
func _enter() -> void:
	_queen = body as BroodQueenModel
	_queen.act(&"shelter", 0.2)
	settle(3)
	_queen.strike()
	settle(3)
	_queen.light_up("Rim", 1.2)
	_queen.light_up("Spines", 1.0)
	_say(&"kindle_windup")
	for i in 4:
		cue(LAND * (0.12 + 0.2 * i), _heave.bind(i))
	cue(LAND + 0.12, func() -> void: _queen.act(&"call", 0.34, 0.75))
	cue(LAND + 0.46, _call)
	cue(LAND + 1.2, func() -> void: _queen.let_go())


## The ground gives over her, a little more each time.
func _heave(nth: int) -> void:
	var way := ahead().rotated(Vector3.UP, nth * 2.2)
	AbyssRupture.burst(field, feet() + way * 0.6, 1.8 + 0.8 * nth, 5 + nth, paint, 0.6 + 0.15 * nth).with_stones(2 + nth, 4).smoulder(1.4)
	BroodFire.rise(field, feet() + way * 1.4, 1.4 + 0.5 * nth, 0.7, paint, 0.5)
	_say(&"nest_open" if nth == 0 else &"egg_break")


func place(t: float) -> Transform3D:
	var up := 1.0 - pow(1.0 - clampf((t - 0.22) / (LAND - 0.16), 0.0, 1.0), 2.6)
	return Transform3D(Basis(), Vector3(0.0, DEPTH * (up - 1.0), 0.0))


func _arrive() -> void:
	_say(&"nest_blast")
	var at := feet()
	BroodFire.rise(field, at, 7.0, 1.6, paint, 0.8)
	BroodGlow.flash(field, at + Vector3.UP * 2.0, 10.0, paint, 0.35, 0.8)
	BroodRibbon.arc(field, at + Vector3.UP * 0.1, ahead(), NEST, 360.0, paint, 1.4, 0.4).timed(0.18, 0.1, 0.5).with_flames(some(26), 2.4)
	AbyssRupture.burst(field, at, NEST, 9, paint, 1.2).with_stones(some(12), some(12)).smoulder(1.6)
	AbyssSparks.throw(field, AbyssSparks.Kind.EMBER, at + Vector3.UP, Vector3.UP, some(26), paint, 11.0, 60.0, 2.0)
	AbyssSparks.throw(field, AbyssSparks.Kind.SMOKE, at + Vector3.UP * 0.4, Vector3.UP, some(9), paint, 4.0, 85.0, 1.8)


func _call() -> void:
	_queen.strike()
	_queen.light_up("Maw", 1.2)
	_queen.light_up("Veins", 1.0, 0.25)
	_say(&"call_roar")
	for i in 5:
		var way := ahead().rotated(Vector3.UP, TAU * (i + 0.5) / 5.0)
		cue(_reached + 0.04 * i, func() -> void:
			BroodFire.rise(field, feet() + way * NEST * 1.2, 2.6, 0.6, paint, 0.6)
			EggShards.fly(field, feet() + way * NEST * 1.2))
#endregion


#region Her fight turns
func _turn() -> void:
	_queen = body as BroodQueenModel
	_queen.act(&"clutch", DemonBoss.TURN_AT, 0.25)
	_say(&"clutch_windup")
	var nest := _queen.mark("NestMark")
	AbyssSparks.throw(field, AbyssSparks.Kind.CHIP, nest.global_position, Vector3.UP, some(14), paint, 8.0, 70.0, 0.8)
	_queen.light_up("Rim", 1.5, DemonBoss.TURN_AT * 0.9)
	_queen.light_up("Spines", 1.3, DemonBoss.TURN_AT * 0.8)
	_queen.light_up("Veins", 1.2, DemonBoss.TURN_AT * 0.9)
	cue(0.25, func() -> void: BroodOrb.gather(nest, DemonBoss.TURN_AT - 0.25, paint, 3.4, Vector3.UP * 0.8, some(20)))
	for i in 5:
		cue(0.3 + 0.2 * i, func() -> void:
			_say(&"egg_break")
			AbyssSparks.throw(field, AbyssSparks.Kind.EMBER, _queen.egg_place(i), Vector3.UP, some(8), paint, 6.0, 40.0, 0.2)
			BroodGlow.flash(field, _queen.egg_place(i), 1.6 + 0.3 * i, paint, 0.3, 0.7))


func _break_out() -> void:
	_queen.strike()
	_say(&"clutch_link")
	_say(&"call_roar")
	var at := feet()
	var nest := _queen.mark("NestMark").global_position
	BroodGlow.flash(field, nest, 12.0, paint, 0.45, 1.0)
	BroodFire.rise(field, nest - Vector3.UP * 0.6, 7.5, 1.7, paint, 0.9)
	for i in some(8):
		EggShards.fly(field, nest + Vector3(randf_range(-1.0, 1.0), 0.3, randf_range(-1.0, 1.0)))
	AbyssSparks.throw(field, AbyssSparks.Kind.EMBER, nest, Vector3.UP, some(30), paint, 12.0, 60.0, 1.0)
	AbyssRupture.burst(field, at, NEST * 1.3, 9, paint, 1.1).with_stones(some(8), some(10)).smoulder(1.8)
	for i in 2:
		BroodRibbon.arc(field, at + Vector3.UP * 0.1, ahead(), NEST * (1.1 + 0.6 * i), 360.0, paint, 1.5, 0.4) \
				.timed(0.22, 0.12, 0.5).after(0.12 * i).with_flames(some(28), 2.8)
	cue(DemonBoss.TURN_AT + 0.5, func() -> void: _queen.light_up("Maw", 1.2))
	cue(DemonBoss.TURN_AT + 1.0, func() -> void: _queen.let_go())
#endregion
