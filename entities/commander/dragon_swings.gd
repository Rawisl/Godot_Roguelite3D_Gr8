class_name DragonSwings
extends Node
## What the last blow of the lightning sword starts. Each brings a dragon (ThunderDragon) with its shock wave and charges the sword;
## with enough of them (dragon_charges) it turns (Commander.is_turning). For a while then every swing brings one, and the sword is a greatsword (WeaponData.form), whose swings that are brought down
## on the ground (slam_every) send out a wider wave and no dragon, and whose last blow brings one down out of a storm (ThunderStorm). Once that is
## over it has to be charged again. Each commander has their own. ThunderBody shows on them how far it is.
## From the second such last blow that lands within that time on, two dragons come down, one on either side, and great bolts rain out of the
## storm (HeavenBolts).
## The seconds it lasts are the WeaponData param dragon_time. As the sword turns a great bolt strikes who holds it and hurts everybody
## close round them (turn_radius, turn_damage_pct).

const DRAGON := preload("res://art/vfx/thunder_sword/thunder_dragon.tscn")
## Some still break up as the next one comes.
const DRAGONS := 3
const SHOCK := preload("res://art/vfx/thunder_sword/thunder_shock.tscn")
const STORM := preload("res://art/vfx/thunder_sword/thunder_storm.tscn")
const BOLTS := preload("res://art/vfx/thunder_sword/heaven_bolts.tscn")
const BODY := preload("res://art/vfx/thunder_sword/thunder_body.tscn")
## Seconds before its end from which it shows that it is running out.
const WARN_TIME := 4.0
## How far it is, as the other players of a co-op run are told it: gathering, full but not turned, turned, running out.
enum Stage { GATHERING, FULL, TURNED, FADING }
## Metres behind the commander, as the camera sees it, the bolt that turns the sword is drawn, so that the raised blade stands out before it.
const TURN_BOLT_BEHIND := 1.0

## The charges or the seconds left are others than the HUD was told.
signal changed

var dragons: Array[ThunderDragon] = []

var _caster: Node3D
var _player: AnimationPlayer
## The one of the swing that has not struck yet, whether a swing's cut has begun, and whether one struck before it was seen to.
var _current: ThunderDragon
var _has_begun := false
var _struck_early := false
var _left := 0.0
## Last blows gathered since it was on the last time.
var _charges := 0
var _body: ThunderBody
## The bolt that turns the sword has fallen for this time.
var _has_turned := false
## The wave of a swing brought down on the ground, the weapon while such a one has not struck yet, and the place it strikes, in the
## model's space.
var _slam: ThunderShock
var _slam_weapon: WeaponData
var _slam_at := Vector3.ZERO
var _storm: ThunderStorm
var _great_bolts: HeavenBolts
## The second dragon of a last blow that has not struck yet, and how many last blows of the greatsword landed since it is one.
var _twin: ThunderDragon
var _landed := 0
var _heaven_weapon: WeaponData


## The dragons are made here, before the first swing needs them. player plays the swings of caster's model.
func setup(caster: Node3D, player: AnimationPlayer) -> void:
	_caster = caster
	_player = player
	for i in DRAGONS:
		var dragon := DRAGON.instantiate() as ThunderDragon
		dragons.append(dragon)
		add_child(dragon)
	_slam = SHOCK.instantiate() as ThunderShock
	add_child(_slam)
	_storm = STORM.instantiate() as ThunderStorm
	add_child(_storm)
	_great_bolts = BOLTS.instantiate() as HeavenBolts
	add_child(_great_bolts)
	_body = BODY.instantiate() as ThunderBody
	_body.holder = caster
	_storm.holder = caster
	add_child(_body)
	_body.wear(player.get_parent() as Node3D)
	set_physics_process(false)


## True while the swings bring dragons.
func is_on() -> bool:
	return _left > 0.0


## The charges are full, but the sword has not turned yet: its seconds do not run.
func is_waiting() -> bool:
	return is_on() and not _has_turned


## What the other players of a co-op run are told: charges gathered, the Stage, and whether a last blow landed since it
## turned.
func pack_state() -> Array[int]:
	var stage := Stage.GATHERING
	if is_waiting():
		stage = Stage.FULL
	elif is_on():
		stage = Stage.FADING if _left <= WARN_TIME else Stage.TURNED
	return [_charges, stage, int(is_on() and is_second())]


## A last blow of weapon struck: one more charge. True when it was the one it takes to start; no more are gathered while it is on.
func charge(weapon: WeaponData) -> bool:
	if not _can_start(weapon):
		return false
	_charges += 1
	var starts := _charges >= roundi(weapon.get_param(&"dragon_charges", 1.0))
	if starts:
		_charges = 0
		_landed = 0
		_has_turned = false
		_left = weapon.get_param(&"dragon_time")
		set_physics_process(true)
	# It shows once the sword turns (turn).
	_body.crackle(_charges if not starts else roundi(weapon.get_param(&"dragon_charges", 1.0)))
	changed.emit()
	return starts


func charges() -> int:
	return _charges


## Game seconds until it is over.
func time_left() -> float:
	return _left


## The sword turned into the greatsword: once for each time it is on, a bolt out of the sky strikes who holds it. weapon is the long sword.
func turn(weapon: WeaponData) -> void:
	_body.blaze(not _has_turned)
	if _has_turned:
		return
	_has_turned = true
	# Its seconds run from here, not from the blow.
	changed.emit()
	var at := (_player.get_parent() as Node3D).global_position
	_great_bolts.call_down(Vector3(at.x, _caster.global_position.y, at.z), weapon.get_param(&"turn_radius"), _caster.get_sword_attack(weapon) * weapon.get_param(&"turn_damage_pct"),
			_caster.get_sword_dealt_mult(), weapon.damage_type, _caster, {}, 0.0, _away_from_view() * TURN_BOLT_BEHIND)


## Along the ground, away from the camera.
func _away_from_view() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	return -Vector3(camera.global_basis.z.x, 0.0, camera.global_basis.z.z).normalized() if camera != null else Vector3.ZERO


## Shows on the commander how far it is, with the sword in hand that has it.
func show_on_body() -> void:
	if is_on():
		_body.blaze(false)
	else:
		_body.crackle(_charges)


## The charges full and the sword not turned yet, for a copy.
func show_full(weapon: WeaponData) -> void:
	_body.crackle(roundi(weapon.get_param(&"dragon_charges", 1.0)))


## A copy of another player's is told how far theirs is (pack_state). It counts down only to show it running out, and
## only theirs ends it. A sword held in its other form is left as turning it set it (turn), or as turned_already says:
## the word often comes before the pose that shows the other form.
func follow_state(p_charges: int, stage: Stage, is_second_blow: bool, is_form_held: bool, turned_already: bool) -> void:
	_charges = p_charges
	_landed = int(is_second_blow)
	match stage:
		Stage.GATHERING, Stage.FULL:
			_left = INF if stage == Stage.FULL else 0.0
			if not is_form_held:
				_has_turned = false
		_:
			_left = WARN_TIME if stage == Stage.FADING else INF
			if turned_already:
				_has_turned = true
	if stage == Stage.TURNED:
		_body.falter(0.0)
	set_physics_process(stage == Stage.FADING)


## The sword in hand is another.
func hide_on_body() -> void:
	_body.rest()


## The greatsword turned back into the long sword.
func lose_form() -> void:
	_body.burn_out()


## True when the greatsword's last blow brings two dragons and the great bolts: one landed before.
func is_second() -> bool:
	return _landed > 0


func _can_start(weapon: WeaponData) -> bool:
	return not is_on() and weapon.get_param(&"dragon_time") > 0.0


## The last blow of the greatsword begins: a storm comes up over the place it will strike.
func gather_storm(weapon: WeaponData) -> void:
	if weapon == null or weapon.get_param(&"slam_every") <= 0.0:
		return
	var fox := _player.get_parent() as Node3D
	var over := fox.global_position + fox.global_basis.z.normalized() * weapon.get_param(&"leap_distance")
	_storm.gather(Vector3(over.x, _caster.global_position.y, over.z), _player, is_second())


## The commander hangs in the air, the blade up at the sky: a dragon breaks out of the storm, or two, and comes down with them.
func call_down(weapon: WeaponData) -> void:
	for dragon in dragons:
		dragon.let_go()
	_heaven_weapon = weapon
	_current = _free_dragon()
	_twin = null
	if not is_second():
		_dive(_current, weapon)
	else:
		# One to the left and one to the right, as the camera sees it.
		var right := _storm.global_basis.x.normalized()
		_dive(_current, weapon, -right)
		_twin = _free_dragon()
		_dive(_twin, weapon, right, true)
	var blade := _caster.call(&"sword_effects") as SwordFx
	_storm.break_out(blade.blade.tip() if blade != null and is_instance_valid(blade.blade) else _current.global_position)


func _dive(dragon: ThunderDragon, weapon: WeaponData, beside := Vector3.ZERO, is_twin := false) -> void:
	dragon.dive(_player.get_parent() as Node3D, _player, _clip_meta(&"fall", {}), _clip_meta(&"floor_point", Vector3.BACK * 2.0), _storm.eye(), weapon,
			_caster, beside, is_twin)


## One that is not out, else the one that has been the longest.
func _free_dragon() -> ThunderDragon:
	var next := dragons[0]
	for dragon in dragons:
		if not dragon.is_out():
			return dragon
		if dragon.age() > next.age():
			next = dragon
	return next


## A swing with weapon begins to cut along path, blade in hand: brings a dragon while it is on, with the last blow that
## starts it, and always with the greatsword, which is held until its swing is over. is_slam: it is brought down on the ground.
func begin_cut(path: Dictionary, blade: SwordBlade, is_last: bool, weapon: WeaponData, is_slam := false) -> void:
	_has_begun = true
	var is_great := weapon.get_param(&"slam_every") > 0.0
	if is_last and is_great:
		# Its dragon was called before (call_down).
		_strike_if_late()
		return
	_current = null
	_slam_weapon = null
	for dragon in dragons:
		dragon.let_go()
	if not is_on() and not is_great and not (is_last and _can_start(weapon)):
		return
	if is_slam:
		_slam_weapon = weapon
		_slam_at = _clip_meta(&"floor_point", Vector3.BACK * 2.0)
		_strike_if_late()
		return
	_current = _free_dragon()
	_current.follow(path, _player.get_parent() as Node3D, _player, blade, is_last, weapon, _caster)
	_strike_if_late()


## The swing struck before its cut was seen to begin (a long frame).
func _strike_if_late() -> void:
	if _struck_early:
		strike()
		_struck_early = false


func _clip_meta(key: StringName, otherwise: Variant) -> Variant:
	var clip := _player.current_animation
	return _player.get_animation(clip).get_meta(key, otherwise) if _player.has_animation(clip) else otherwise


## That swing strikes.
func strike() -> void:
	_struck_early = not _has_begun
	_has_begun = false
	if _slam_weapon != null:
		var at := (_player.get_parent() as Node3D).global_transform * _slam_at
		_slam.send(Vector3(at.x, _caster.global_position.y, at.z), _slam_weapon, _caster, &"slam")
		_slam_weapon = null
	if _current != null:
		_current.strike()
		if _current.is_diving():
			_land()
	_current = null


## The greatsword's last blow goes into the ground.
func _land() -> void:
	var bolts_last := 0.0
	if _twin != null:
		_twin.strike()
		_twin = null
		var at := (_player.get_parent() as Node3D).global_transform * (_clip_meta(&"floor_point", Vector3.BACK * 2.0) as Vector3)
		_great_bolts.rain(Vector3(at.x, _caster.global_position.y, at.z), _heaven_weapon, _caster)
		bolts_last = _great_bolts.lasts(_heaven_weapon)
	_landed += 1
	_storm.strike(bolts_last)


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time (scaled by TimeManager, stopped by Pause).
func tick(delta: float) -> void:
	var fell: bool = _caster.get(&"is_dead") == true
	if not _has_turned and not fell:
		return
	_left -= delta
	if _left <= WARN_TIME:
		_body.falter(1.0 - _left / WARN_TIME)
	if SkillActor.is_shown_only(_caster):
		_left = maxf(_left, 0.01)
		return
	if _left <= 0.0 or fell:
		_left = 0.0
		set_physics_process(false)
		if fell:
			_body.rest()
		changed.emit()
