class_name DragonSwings
extends Node
## What the last blow of the lightning sword starts: it brings a dragon (ThunderDragon) with its shock wave, and for a while
## every swing after it does too. Then the sword rests, and a last blow starts nothing until that is over. Each commander has their own.
## The numbers are WeaponData params: dragon_time (seconds the swings bring dragons) and dragon_cooldown (seconds from the end
## of that until a last blow can start it again).

const DRAGON := preload("res://art/vfx/thunder_sword/thunder_dragon.tscn")
## Some still break up as the next one comes.
const DRAGONS := 3

var dragons: Array[ThunderDragon] = []

var _caster: Node3D
var _player: AnimationPlayer
## The one of the swing that has not struck yet, whether a swing's cut has begun, and whether one struck before it was seen to.
var _current: ThunderDragon
var _has_begun := false
var _struck_early := false
var _left := 0.0
var _rest := 0.0
var _rest_time := 0.0


## The dragons are made here, before the first swing needs them. player plays the swings of caster's model.
func setup(caster: Node3D, player: AnimationPlayer) -> void:
	_caster = caster
	_player = player
	for i in DRAGONS:
		var dragon := DRAGON.instantiate() as ThunderDragon
		dragons.append(dragon)
		add_child(dragon)
	set_physics_process(false)


## True while the swings bring dragons.
func is_on() -> bool:
	return _left > 0.0


## Seconds until a last blow can start it again, 0 when it can.
func rest_left() -> float:
	return maxf(_rest, 0.0)


## False while it is on already or the sword still rests.
func start(weapon: WeaponData) -> bool:
	if not _can_start(weapon):
		return false
	var time := weapon.get_param(&"dragon_time")
	_left = time
	_rest_time = weapon.get_param(&"dragon_cooldown")
	set_physics_process(true)
	EventBus.sword_call_changed.emit(&"DRAGON", &"OUT", time, time, 1)
	return true


func _can_start(weapon: WeaponData) -> bool:
	return not is_on() and _rest <= 0.0 and weapon.get_param(&"dragon_time") > 0.0


## A swing with weapon begins to cut along path, blade in hand: brings a dragon while it is on, and with the last blow that
## starts it.
func begin_cut(path: Dictionary, blade: SwordBlade, is_last: bool, weapon: WeaponData) -> void:
	_current = null
	for dragon in dragons:
		dragon.let_go()
	_has_begun = true
	if not is_on() and not (is_last and _can_start(weapon)):
		return
	var next := dragons[0]
	for dragon in dragons:
		if not dragon.is_out():
			next = dragon
			break
		if dragon.age() > next.age():
			next = dragon
	next.follow(path, _player.get_parent() as Node3D, _player, blade, is_last, weapon, _caster)
	_current = next
	if _struck_early:
		strike()
		_struck_early = false


## That swing strikes.
func strike() -> void:
	_struck_early = not _has_begun
	_has_begun = false
	if _current != null:
		_current.strike()
	_current = null


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time (scaled by TimeManager, stopped by Pause).
func tick(delta: float) -> void:
	if is_on():
		_left -= delta
		if _left <= 0.0 or _caster.get(&"is_dead") == true:
			_left = 0.0
			_rest = _rest_time
			EventBus.sword_call_changed.emit(&"DRAGON", &"REST", _rest, _rest_time, 0)
	elif _rest > 0.0:
		_rest -= delta
	if not is_on() and _rest <= 0.0:
		set_physics_process(false)
		EventBus.sword_call_changed.emit(&"DRAGON", &"GONE", 0.0, 0.0, 0)
