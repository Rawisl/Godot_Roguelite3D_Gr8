extends DemonScene
## The Abyss Duelist comes after his swords: they fall out of the sky and stand in a ring, he turns over once in the air, drives
## his own into the middle and levels it at whoever looks. His fight turns: down on one knee he feeds his swords his own
## power, gets up with a second one in his hand and crosses them.

const SWORD := preload("res://entities/enemy/demon/boss/models/planted_sword_model.tscn")
const ENTER_SHOT := {"from": 34.0, "to": 14.0, "drift": -7.0, "pitch": [4.0, -3.0, -5.0], "shown": [13.6, 11.2, 9.0],
		"focus": [5.0, 3.0, 3.5], "kicks": [0.24, 0.38, 0.52, 0.66, 0.8], "again": [], "shade": 0.4}
const TURN_SHOT := {"from": -34.0, "to": -10.0, "drift": 8.0, "pitch": [-2.0, -6.0, -8.0], "shown": [10.0, 7.2, 12.2],
		"focus": 2.4, "rise": 0.7, "lean": -5.0, "build": 0.9, "crawl": 0.4, "snap": 1.4, "after": 0.8,
		"hitstop": 0.16, "hold": 1.5, "kicks": [0.45, 0.7], "again": [0.5], "shade": 0.4}
const HEIGHT := 13.0
const SWORDS := 5
const RING := 3.6
const SWORD_FALL := 0.14
const SWORD_DROP := 15.0
const SWORD_SIZE := 1.25
const HEART := Vector3(0.0, 3.1, 0.0)

var _duelist: AbyssDuelistModel
## [node, the second it stands] of each.
var _swords: Array[Array] = []


## He has no voice of his own: the campaign's bosses lend theirs.
func _boom(sound: StringName) -> void:
	EventBus.bulwark_sfx.emit(demon.get_instance_id(), sound)


#region He comes
func _enter() -> void:
	_duelist = body as AbyssDuelistModel
	hang(HEIGHT)
	settle(4)
	demon.take_pose(&"leap", LAND)
	for i in SWORDS:
		_drop_sword(i, LAND * (0.24 + 0.14 * i))
	cue(LAND + 0.42, func() -> void: demon.take_pose(&"point", 0.22))
	cue(LAND + 0.64, _level)
	cue(LAND + 1.15, func() -> void: _sink_swords(0.4))


func _drop_sword(nth: int, lands: float) -> void:
	var sword := SWORD.instantiate() as Node3D
	add_child(sword)
	# None before the lens, which looks from ahead of him.
	var way := ahead().rotated(Vector3.UP, deg_to_rad(70.0 + 220.0 * nth / (SWORDS - 1)))
	sword.position = way * RING * (1.0 if nth % 2 == 0 else 1.3) + Vector3.UP * SWORD_DROP
	sword.rotation = Vector3(randf_range(-0.16, 0.16), randf() * TAU, randf_range(-0.16, 0.16))
	sword.scale = Vector3.ONE * SWORD_SIZE
	_swords.append([sword, lands])
	cue(lands, func() -> void:
		var at := sword.global_position * Vector3(1.0, 0.0, 1.0)
		EventBus.sfx_requested.emit(&"enemy_siege", at, -1)
		AbyssRupture.burst(field, at, 1.7, 5, paint, 0.7).with_stones(2, 4).smoulder(1.4)
		AbyssShock.roll(field, at + Vector3.UP * 0.05, 1.8, paint, 0.4, 0.25)
		AbyssSparks.throw(field, AbyssSparks.Kind.EMBER, at + Vector3.UP * 0.2, Vector3.UP, some(9), paint, 7.0, 45.0, 0.2))


func _each(t: float) -> void:
	if not is_entering:
		return
	if t < LAND:
		hang(HEIGHT * (1.0 - pow(t / LAND, 2.4)))
	for entry in _swords:
		if is_instance_valid(entry[0]):
			(entry[0] as Node3D).position.y = SWORD_DROP * clampf((float(entry[1]) - t) / SWORD_FALL, 0.0, 1.0)


func _arrive() -> void:
	demon.show_blow()
	var at := feet() + ahead() * 1.2
	_boom(&"break_gatebreaker")
	AbyssFlash.light(field, at + Vector3.UP * 2.0, paint, 12.0, 5.0, 0.4)
	AbyssFire.rise(field, at, 3.4, 1.4, paint, 0.5)
	AbyssShock.roll(field, at + Vector3.UP * 0.05, 6.5, paint, 1.0, 0.4)
	AbyssRupture.burst(field, at, 4.4, 8, paint, 1.1).with_stones(some(8), some(10)).smoulder(1.6)
	AbyssSparks.throw(field, AbyssSparks.Kind.CHIP, at + Vector3.UP * 0.3, Vector3.UP, some(22), paint, 10.0, 60.0, 0.6)


## The point of his sword comes up at the lens, fire running along it.
func _level() -> void:
	demon.show_blow()
	(demon as AbyssDuelist).show_blade_fire("Weapon", 0.6, 1.1)
	AbyssFlash.light(field, feet() + ahead() * 2.0 + HEART, paint, 7.0, 3.0, 0.3)


func _sink_swords(seconds: float) -> void:
	for entry in _swords:
		if is_instance_valid(entry[0]):
			var sink := (entry[0] as Node).create_tween()
			sink.tween_property(entry[0], ^"scale", Vector3(SWORD_SIZE, 0.02, SWORD_SIZE), seconds).set_ease(Tween.EASE_IN)
			sink.tween_callback((entry[0] as Node3D).hide)
#endregion


#region His fight turns
func _turn() -> void:
	_duelist = body as AbyssDuelistModel
	# He roars by himself as it ends: AbyssDuelistModel.ROAR_TIME.
	_duelist.stagger(DemonBoss.TURN_AT + AbyssDuelistModel.ROAR_TIME)
	_boom(&"break_charge_night_blade")
	var chest := feet() + HEART
	AbyssSparks.throw(field, AbyssSparks.Kind.CHIP, chest, Vector3.UP - ahead() * 0.4, some(30), paint, 11.0, 75.0, 0.9)
	AbyssFlash.light(field, chest, paint, 10.0, 4.0, 0.35)
	AbyssRupture.burst(field, feet() + ahead() * 1.2, 2.4, 6, paint, 0.7).with_stones(some(6), some(8)).smoulder(2.0)
	cue(0.3, func() -> void:
		(demon as AbyssDuelist).show_blade_fire("Weapon", DemonBoss.TURN_AT - 0.3, 1.3)
		AbyssSparks.gather(field, feet() + HEART, 4.2, DemonBoss.TURN_AT - 0.35, some(34), paint))
	for i in 3:
		cue(0.45 + 0.3 * i, func() -> void:
			AbyssRupture.burst(field, feet(), 2.0 + 0.8 * i, 5, paint, 0.5 + 0.15 * i).with_stones(2, 4)
			AbyssFlash.light(field, feet() + HEART, paint, 8.0, 2.0 + i, 0.25))


func _break_out() -> void:
	var at := feet()
	_boom(&"break_night_blade")
	AbyssFlash.light(field, at + HEART, paint, 14.0, 6.0, 0.5)
	AbyssFire.rise(field, at, 7.0, 1.7, paint, 0.8)
	AbyssShock.roll(field, at + Vector3.UP * 0.05, 9.0, paint, 1.3, 0.5)
	AbyssRupture.burst(field, at, 5.4, 9, paint, 1.2).with_stones(some(10), some(12)).smoulder(2.0)
	AbyssSparks.throw(field, AbyssSparks.Kind.EMBER, at + HEART, Vector3.UP, some(30), paint, 13.0, 80.0, 0.6)
	cue(DemonBoss.TURN_AT + 0.55, func() -> void: demon.take_pose(&"cross_right", 0.16))
	cue(DemonBoss.TURN_AT + 0.72, _cross.bind(1.0))
	cue(DemonBoss.TURN_AT + 0.76, func() -> void: demon.take_pose(&"cross_left", 0.12))
	cue(DemonBoss.TURN_AT + 0.88, _cross.bind(-1.0))


## One cut of the two, down across the picture.
func _cross(side: float) -> void:
	demon.show_blow()
	EventBus.sfx_requested.emit(&"enemy_siege", feet(), -1)
	AbyssBlade.sweep(field, feet() + HEART + ahead() * 0.4, ahead(), 4.4, 130.0 * side, paint, 1.6, 0.5, 52.0 * side, 0.12).linger(0.4).with_embers(some(16), 9.0)
#endregion
