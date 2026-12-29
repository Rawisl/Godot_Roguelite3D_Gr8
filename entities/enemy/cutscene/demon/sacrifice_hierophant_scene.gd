extends DemonScene
## The Sacrifice Hierophant is born of blood: a pool runs together, hands feel their way up out of it, it takes shape in a column
## and stands with its scythe up as that falls down round it. Its fight turns: it bows over its heart, drinks all the blood
## round it, and tears itself open with thorns standing up on every side.

const ENTER_SHOT := {"from": 32.0, "to": 14.0, "drift": -8.0, "pitch": [20.0, 2.0, -6.0], "shown": [9.6, 9.6, 8.0],
		"focus": [0.8, 3.0, 3.3], "kicks": [0.25, 0.5, 0.75], "again": [0.55], "shade": 0.4}
const TURN_SHOT := {"from": -28.0, "to": -8.0, "drift": 8.0, "pitch": [14.0, -4.0, -10.0], "shown": [9.6, 6.8, 12.0],
		"focus": 2.8, "rise": 0.9, "lean": 4.0, "build": 0.85, "crawl": 0.36, "snap": 1.1, "after": 0.65,
		"hitstop": 0.2, "hold": 1.5, "kicks": [0.25, 0.45, 0.62, 0.76, 0.88], "again": [], "shade": 0.4}
const FORMS_AT := 0.26
const POOL := 3.4

var _priest: SacrificeHierophant
var _column: BloodColumn


func _heart_at() -> Vector3:
	return _priest.heart().global_position


#region It comes
func _enter() -> void:
	_priest = demon as SacrificeHierophant
	_priest.melting.emit(0.05)
	settle(2)
	body.visible = false
	# Its voice enters the tree a frame after it.
	cue(0.03, func() -> void:
		_priest.sound(&"earth", feet())
		_priest.sound(&"chant", feet()))
	BloodPuddle.lay(field, feet(), POOL, paint, 2.6)
	_column = BloodColumn.rise(field, feet(), 1.5, 7.4, LAND + 0.5, paint)
	var hands := BuriedHands.new()
	field.add_child(hands)
	hands.global_position = feet()
	hands.reach(2.6, LAND + 0.3)
	BloodSpray.gather(field, BloodSpray.Kind.DROP, feet() + Vector3.UP * 0.4, 5.0, LAND * 0.8, some(30), paint, true)
	for i in 3:
		cue(0.06 + 0.2 * i, func() -> void:
			_priest.sound(&"heart_heavy", feet(), 0.9 + 0.1 * i)
			BloodWave.run(field, feet(), BloodWave.Kind.THIN, 3.0 + i, 0.4, paint))
	cue(FORMS_AT, func() -> void:
		body.visible = true
		_priest.take_shape(LAND - FORMS_AT)
		demon.take_pose(&"lift", LAND - FORMS_AT))
	cue(LAND + 0.5, func() -> void: demon.take_pose(&"reap", 0.3))
	cue(LAND + 0.8, _reap)


func _arrive() -> void:
	demon.show_blow()
	if is_instance_valid(_column):
		_column.let_go()
	_priest.sound(&"thick_burst", feet())
	_priest.sound(&"stage", feet(), 1.0, -4.0)
	var at := feet()
	BloodSplash.crown(field, at, 6.0, paint, 0.7)
	BloodSplash.burst(field, _heart_at(), 3.4, paint, 0.4)
	BloodWave.run(field, at, BloodWave.Kind.SURGE, 7.0, 0.5, paint, 0.0, false, 0.9)
	BloodSpray.throw(field, BloodSpray.Kind.DROP, _heart_at(), Vector3.UP, some(26), paint, 8.0, 80.0, 0.8)
	BloodSpray.throw(field, BloodSpray.Kind.MIST, at + Vector3.UP * 0.6, Vector3.UP, some(6), paint, 2.4, 80.0, 1.4)


func _reap() -> void:
	demon.show_blow()
	_priest.sound(&"reap_swing", feet())
	BloodSlash.cut(field, feet() + Vector3.UP * 1.7, ahead(), 5.0, 170.0, paint, 0.17)
	BloodSpikes.crown(field, feet(), 4.4, paint, 1.3, some(14))
#endregion


#region Its fight turns
func _turn() -> void:
	_priest = demon as SacrificeHierophant
	demon.take_pose(&"bleed", DemonBoss.TURN_AT)
	_priest.sound(&"clot_break")
	_priest.sound(&"rite_absorb")
	BloodSplash.burst(field, _heart_at(), 4.0, paint, 0.5)
	BloodSpray.throw(field, BloodSpray.Kind.FLESH, _heart_at(), ahead() + Vector3.UP, some(12), paint, 8.0, 70.0, 0.4)
	BloodPuddle.lay(field, feet(), 4.4, paint, 3.6)
	BloodWave.run(field, feet(), BloodWave.Kind.SIGNS, 5.0, DemonBoss.TURN_AT, paint, 0.0, true)
	cue(0.2, func() -> void:
		BloodSpray.gather(field, BloodSpray.Kind.DROP, _heart_at(), 6.0, DemonBoss.TURN_AT - 0.2, some(44), paint))
	for i in 5:
		cue(0.3 + 0.2 * i, func() -> void:
			_priest.sound(&"heart_heavy", Vector3.INF, 0.85 + 0.09 * i, -5.0 + i)
			BloodWave.run(field, feet(), BloodWave.Kind.THIN, 3.4 + 0.5 * i, 0.3, paint))


func _break_out() -> void:
	demon.show_blow()
	# The second stage has a horn, a cry and a heartbeat of its own on top of these.
	_priest.sound(&"rite_final", Vector3.INF, 1.0, -5.0)
	_priest.sound(&"body_burst", Vector3.INF, 1.0, -5.0)
	var at := feet()
	BloodSplash.burst(field, _heart_at(), 7.0, paint, 0.6)
	BloodSplash.crown(field, at, 7.0, paint, 0.8)
	BloodWave.run(field, at, BloodWave.Kind.SURGE, 9.0, 0.6, paint, 0.0, false, 1.1)
	BloodWave.run(field, at, BloodWave.Kind.THORN, 7.0, 0.5, paint)
	BloodSpikes.crown(field, at, 6.4, paint, 2.2, some(20))
	BloodSpray.throw(field, BloodSpray.Kind.DROP, _heart_at(), Vector3.UP, some(34), paint, 9.0, 85.0, 0.6)
	BloodSpray.throw(field, BloodSpray.Kind.MIST, _heart_at(), Vector3.UP, some(8), paint, 3.0, 90.0, 1.0)
	cue(DemonBoss.TURN_AT + 0.14, func() -> void: BloodSpikes.crown(field, at, 3.6, paint, 1.6, some(12)))
#endregion
