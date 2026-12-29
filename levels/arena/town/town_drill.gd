class_name TownDrill
extends RefCounted
## Two soldiers practising in the yard: swords trading blows against shields, or two bows drawing
## and loosing at the wall. They break off while the commander is near or while they chat.

const ATTACKS: Array[StringName] = [&"Melee_1H_Attack_Chop", &"Melee_1H_Attack_Slice_Diagonal",
		&"Melee_1H_Attack_Stab"]
## Where the bows are drawn toward.
const TARGET := Vector2(-20.0, 4.0)

var pair: Array[Townsperson] = []
var bows := false

var _target: Vector2
var _rng := RandomNumberGenerator.new()
var _wait := 1.0
var _attacker := 0
## Each archer's place in draw, hold, loose, rest.
var _draws: Array[int] = [0, 2]
var _holds: Array[float] = [0.3, 1.4]


func _init(soldiers: Array[Townsperson], with_bows: bool, target := TARGET) -> void:
	_target = target
	pair = soldiers
	bows = with_bows
	_rng.randomize()


func step(delta: float) -> void:
	for i in pair.size():
		var soldier := pair[i]
		if soldier.noticing or soldier.posed:
			return
		if soldier.attend != Vector2.INF:
			# Talking: arms down, turned to whoever it is.
			soldier.play(&"Idle_A")
			soldier.turn(soldier.attend - soldier.ground_position(), delta)
		else:
			var at := _target if bows else pair[1 - i].ground_position()
			soldier.turn(at - soldier.ground_position(), delta)
	if pair.any(func(p: Townsperson) -> bool: return p.attend != Vector2.INF):
		_wait = 1.2
		return
	if bows:
		for i in pair.size():
			_shoot(i, delta)
	else:
		_spar(delta)


func _spar(delta: float) -> void:
	_wait -= delta
	var attacker := pair[_attacker]
	var defender := pair[1 - _attacker]
	if _wait > 0.0:
		for soldier in [attacker, defender]:
			if soldier.anim != null and not soldier.anim.is_playing():
				soldier.play(&"Idle_A")
		return
	_attacker = 1 - _attacker
	attacker = pair[_attacker]
	defender = pair[1 - _attacker]
	var clip := ATTACKS[_rng.randi_range(0, ATTACKS.size() - 1)]
	attacker.play_once(clip)
	defender.play_once(&"Melee_Block")
	_wait = _rng.randf_range(1.5, 2.3)


func _shoot(index: int, delta: float) -> void:
	var archer := pair[index]
	_holds[index] -= delta
	if _holds[index] > 0.0:
		return
	_draws[index] = (_draws[index] + 1) % 4
	match _draws[index]:
		0:
			archer.play(&"Ranged_Bow_Idle")
			_holds[index] = _rng.randf_range(0.6, 1.6)
		1:
			archer.play_once(&"Ranged_Bow_Draw")
			_holds[index] = 1.3
		2:
			archer.play(&"Ranged_Bow_Aiming_Idle")
			_holds[index] = _rng.randf_range(0.6, 1.4)
		3:
			archer.play_once(&"Ranged_Bow_Release")
			_holds[index] = 1.3
