extends DemonScene
## The Black Dragon comes out of the sky: its sign burns on the ground, it drops on that with its wings thrown wide, and roars
## fire at whoever looks. Its fight turns: thrown back on its haunches it draws all fire there is into its breast, along
## the veins of its wings, and lets it out in one ring.

const CLAW := preload("res://art/vfx/demon/looks/dragon_claw.tres")
const ENTER_SHOT := {"from": 42.0, "to": 20.0, "drift": -9.0, "pitch": [2.0, -4.0, -6.0], "shown": [19.0, 14.0, 13.4],
		"focus": [8.0, 3.0, 3.9], "kicks": [], "again": [0.66], "clear": 5.0, "shade": 0.4}
const TURN_SHOT := {"from": 38.0, "to": 12.0, "drift": -8.0, "pitch": [6.0, -5.0, -9.0], "shown": [13.0, 9.6, 16.0],
		"focus": 3.2, "rise": 1.0, "lean": 0.0, "build": 0.9, "crawl": 0.4, "snap": 1.3, "after": 0.7,
		"hitstop": 0.2, "hold": 1.35, "kicks": [0.5, 0.75], "again": [0.3], "clear": 4.5, "shade": 0.4}
const HEIGHT := 17.0
const SIGN := 6.5
const LIGHTS: Array[String] = ["Veins", "Ridge", "Claws", "Maw"]

var _dragon: BlackDragonModel


func _light_up(strength: float) -> void:
	for part in LIGHTS:
		_dragon.light_up(part, strength)


func _say(cue_name: StringName) -> void:
	demon.speaker().call(&"play", cue_name)


#region It comes
func _enter() -> void:
	_dragon = body as BlackDragonModel
	hang(HEIGHT)
	demon.take_pose(&"land", LAND)
	settle(3)
	_light_up(0.9)
	_say(&"dive")
	DragonOmen.warn(field, feet(), SIGN, LAND, true)
	cue(LAND + 0.26, func() -> void: _dragon.act(&"breath", 0.34, 0.8))
	cue(LAND + 0.6, _roar)
	cue(LAND + 1.2, _light_up.bind(0.0))


func _each(t: float) -> void:
	if is_entering and t < LAND:
		hang(HEIGHT * (1.0 - pow(t / LAND, 1.7)))


func _arrive() -> void:
	demon.show_blow()
	_say(&"landing_hit")
	var at := feet()
	DragonRift.burst(field, at, SIGN, 9, CLAW, 1.4).with_stones(some(12), some(12)).smoulder(1.6)
	DragonRing.roll(field, at + Vector3.UP * 0.05, 9.0, CLAW, 1.3, 0.55)
	DragonHaze.ring(field, at + Vector3.UP, 14.0, 0.4, 0.03)
	DragonSmoke.puff(field, at + Vector3.UP * 0.4, Vector3.UP, some(12), CLAW, 5.0, 2.4, 1.4)
	AbyssSparks.throw(field, AbyssSparks.Kind.CHIP, at + Vector3.UP * 0.3, Vector3.UP, some(20), CLAW, 11.0, 65.0, 2.0)
	_flames(at, 7, SIGN * 0.8, 2.8)


func _roar() -> void:
	_dragon.strike()
	_say(&"dark_roar_hit")
	_light_up(1.2)
	DragonStreams.let_out(_dragon.mark("Mouth"), 0.6, CLAW, 4.5, some(24), Vector3(0.0, 0.2, 1.0), 50.0)
	DragonHaze.ring(field, _dragon.mark("Mouth").global_position, 12.0, 0.4, 0.03)
	DragonRing.roll(field, feet() + Vector3.UP * 0.05, 7.0, paint, 0.8, 0.5)


## Fires that stand up out of the ground round it.
func _flames(at: Vector3, count: int, out: float, tall: float) -> void:
	var ways := ways_round(some(count))
	for i in ways.size():
		DragonFlame.burst(field, at + ways[i] * out, tall if i % 2 == 0 else tall * 0.7, 0.8, CLAW if i % 3 != 0 else paint, 0.6 + 0.05 * (i % 3))
#endregion


#region Its fight turns
func _turn() -> void:
	_dragon = body as BlackDragonModel
	_dragon.act(&"broken", 2.3)
	_say(&"rage")
	var heart := _dragon.mark("Heart")
	AbyssSparks.throw(field, AbyssSparks.Kind.CHIP, heart.global_position, ahead() + Vector3.UP, some(18), CLAW, 12.0, 70.0, 1.0)
	DragonRing.roll(field, feet() + Vector3.UP * 0.05, 5.0, CLAW, 0.8, 0.45)
	cue(0.3, func() -> void:
		_light_up(1.0)
		_say(&"fire_nova_charge")
		DragonHalo.gather(heart, DemonBoss.TURN_AT - 0.3, 6.0, CLAW, 1.3)
		DragonStreams.draw_in(heart, DemonBoss.TURN_AT - 0.3, CLAW, 7.0, some(34)))
	cue(DemonBoss.TURN_AT - 0.42, func() -> void: _dragon.act(&"roar", 0.42, 0.8))


func _break_out() -> void:
	_dragon.strike()
	_light_up(1.5)
	_say(&"fire_nova_hit")
	_say(&"dark_roar_hit")
	var at := feet()
	DragonHalo.flash(field, _dragon.mark("Heart").global_position, 9.0, CLAW, 0.4, 1.3)
	DragonRift.burst(field, at, 8.0, 10, CLAW, 1.4).with_stones(some(12), some(14)).smoulder(1.8)
	DragonRing.roll(field, at + Vector3.UP * 0.05, 12.0, CLAW, 1.8, 0.7)
	DragonRing.roll(field, at + Vector3.UP * 0.05, 8.0, paint, 1.2, 0.6, 0.12)
	DragonHaze.ring(field, at + Vector3.UP * 2.0, 18.0, 0.6, 0.03)
	DragonStreams.let_out(_dragon.mark("Mouth"), 0.8, CLAW, 5.0, some(26), Vector3(0.0, 0.2, 1.0), 50.0)
	_flames(at, 11, 6.4, 4.4)
	cue(DemonBoss.TURN_AT + 0.2, _flames.bind(at, 9, 3.6, 3.0))
	cue(DemonBoss.TURN_AT + 0.9, _light_up.bind(0.0))
#endregion
