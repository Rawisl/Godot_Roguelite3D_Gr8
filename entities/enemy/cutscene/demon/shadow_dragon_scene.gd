extends DemonScene
## The Shadow Dragon comes up out of the dark: a stain spreads, cracks run out of it, and it breaks out of the ground back
## first with its wings flying open. Its fight turns: it goes to splinters under the blow, shades run round the place it
## stood on, and it comes together again taller than it was, howling.

const STAIN := preload("res://entities/enemy/demon/boss/shadow_dragon/shadow_stain.tscn")
const ENTER_SHOT := {"from": -40.0, "to": -18.0, "drift": 9.0, "pitch": [18.0, 1.0, -7.0], "shown": [11.0, 14.6, 13.0],
		"focus": [0.8, 4.2, 4.2], "kicks": [0.3, 0.55], "again": [0.6], "clear": 5.0, "shade": 0.4}
const TURN_SHOT := {"from": 30.0, "to": 8.0, "drift": -8.0, "pitch": [3.0, -6.0, -11.0], "shown": [12.0, 10.0, 15.0],
		"focus": 2.8, "rise": 1.3, "lean": 0.0, "build": 0.9, "crawl": 0.45, "snap": 1.2, "after": 0.65,
		"hitstop": 0.22, "hold": 1.45, "kicks": [0.42, 0.62], "again": [], "clear": 5.0, "shade": 0.4}
const STAIN_WIDE := 4.6
const RISES_AT := 0.24

var _dragon: ShadowDragonModel


func _say(cue_name: StringName, pitch: float = 1.0) -> void:
	demon.speaker().call(&"cue", cue_name, pitch)


func _stain(radius: float, seconds: float) -> void:
	var patch := STAIN.instantiate() as ShadowStain
	field.add_child(patch)
	patch.global_position = feet() + ahead() * 0.8
	patch.spread(radius, seconds)
	patch.lie_along(ahead(), 1.4)


## Cracks that run out from under it.
func _tears(count: int, reach: float) -> void:
	for i in count:
		var way := ahead().rotated(Vector3.UP, TAU * i / count + randf_range(-0.2, 0.2))
		UmbraTear.lay(field, feet() + way * 0.6, way, reach * randf_range(0.65, 1.0), 0.7, paint, 0.3)


#region It comes
func _enter() -> void:
	_dragon = body as ShadowDragonModel
	_dragon.visible = false
	fill = 3.2
	_say(&"underground")
	_stain(STAIN_WIDE, 2.0)
	_tears(6, 5.4)
	UmbraScraps.pull_in(field, feet() + Vector3.UP * 0.3, 7.0, LAND * 0.9, some(24), 0.5)
	UmbraSmoke.pull_in(field, feet() + Vector3.UP * 0.3, 6.0, LAND * 0.9, some(16), 1.8, paint)
	cue(RISES_AT, func() -> void:
		_dragon.visible = true
		_dragon.emerge(LAND - RISES_AT)
		_dragon.light_up("Ridge", 1.4)
		_say(&"emerge"))
	cue(LAND + 0.34, func() -> void: _dragon.act(&"howl_night", 0.3, 0.8))
	cue(LAND + 0.64, _howl)
	cue(LAND + 1.25, func() -> void: _dragon.lights_out())


func _arrive() -> void:
	_say(&"wing_open")
	var at := feet()
	UmbraSpikes.rise(field, DemonArea.circle(at, STAIN_WIDE * 0.8), 2.0, 0.1, 0.2)
	UmbraWave.roll(field, at, 8.0, paint, 1.0, 0.5)
	UmbraSmoke.puff(field, at + Vector3.UP * 0.4, some(14), 2.6, 2.4, paint, Vector3.UP * 4.0, 1.1, 2.6)
	UmbraScraps.scatter(field, _dragon.spots(some(14)), 6.0, 4.0, 0.5, 0.8)
	AbyssFlash.light(field, at + Vector3.UP * 3.0, paint, 13.0, 4.0, 0.4)


func _howl() -> void:
	_dragon.strike()
	_dragon.light_up("Veins", 1.2)
	_dragon.light_up("Maw", 1.0)
	_say(&"roar_eclipse")
	UmbraWave.roll(field, feet(), 10.0, paint, 0.8, 0.6)
#endregion


#region Its fight turns
func _turn() -> void:
	_dragon = body as ShadowDragonModel
	fill = 2.6
	_say(&"dissolve")
	_stain(STAIN_WIDE, 3.4)
	_tears(5, 5.0)
	cue(0.08, func() -> void:
		UmbraScraps.scatter(field, _dragon.spots(some(20)), 4.0, 3.0, 0.6, 0.9)
		_dragon.shatter(0.34))
	# Shades of it run round the place.
	for i in 5:
		cue(0.36 + 0.1 * i, func() -> void:
			var way := ahead().rotated(Vector3.UP, TAU * i / 5.0)
			var next := ahead().rotated(Vector3.UP, TAU * (i + 1.6) / 5.0)
			UmbraShade.slip(field, feet() + way * 4.2, feet() + next * 4.2, 0.4, 1.1))
	cue(0.62, func() -> void:
		_say(&"charge", 0.8)
		UmbraScraps.pull_in(field, feet() + Vector3.UP * 2.0, 8.0, DemonBoss.TURN_AT - 0.62, some(30), 0.6)
		UmbraSmoke.pull_in(field, feet() + Vector3.UP * 1.4, 7.0, DemonBoss.TURN_AT - 0.62, some(20), 2.2, paint, 0.5))
	cue(0.82, func() -> void:
		_dragon.gather(DemonBoss.TURN_AT - 0.84)
		_dragon.act(&"howl_eclipse", DemonBoss.TURN_AT - 0.82, 0.8)
		_dragon.light_up("Ridge", 1.6))


func _break_out() -> void:
	_dragon.strike()
	_dragon.light_up("Veins", 1.6)
	_dragon.light_up("Claws", 1.2)
	_dragon.light_up("Maw", 1.4)
	_say(&"roar_eclipse")
	_say(&"rift_burst", 0.8)
	var at := feet()
	AbyssFlash.light(field, at + Vector3.UP * 3.0, paint, 16.0, 6.0, 0.5)
	UmbraWave.roll(field, at, 12.0, paint, 1.4, 0.6)
	UmbraSpikes.rise(field, DemonArea.circle(at, 5.4), 2.8, 0.14, 0.4)
	for i in 3:
		var way := -ahead().rotated(Vector3.UP, 0.8 * (i - 1))
		UmbraTear.stand(field, at + way * 4.6, 6.4 - absf(i - 1.0), 1.4, paint, 0.14)
	UmbraScraps.scatter(field, _dragon.spots(some(22)), 8.0, 4.0, 0.6, 1.0)
	UmbraSmoke.puff(field, at + Vector3.UP * 0.4, some(16), 3.0, 2.4, paint, Vector3.UP * 5.0, 1.2, 3.0, 0.6)
	cue(DemonBoss.TURN_AT + 1.0, func() -> void: _dragon.lights_out())
#endregion
