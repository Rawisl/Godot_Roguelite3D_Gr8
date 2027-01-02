class_name ReturnRock
extends EliteProp
## A burning rock on its slow way to the commander. It breaks on the commander, on stone and at the barrier. Cut by the
## commander it goes back faster to the one who threw it, hurts every demon on its way, and stuns that one.

const HEIGHT := 1.25
## Where it comes down from as it is pulled in, over the place it hangs.
const DROP := 9.0
const BODY := 0.8
## Radius it takes demons along in, on its way back.
const SWATH := 1.4
## Metres round the barrier it breaks at.
const BARRIER_GAP := 1.0
const SPIN := 2.4

enum Way { HANGS, OUT, BACK }

var _way := Way.HANGS
var _caller: MeteorCaller
var _track: DemonArea
var _heading := Vector3.FORWARD
var _pull_time := 1.0
var _flown := 0.0
var _strike: DemonStrike
var _numbers: DemonData
var _back_damage := 0
var _struck: Array[Node] = []
var _dust_in := 0.0


func hang(caller: MeteorCaller, lane: DemonArea, seconds: float) -> void:
	_caller = caller
	fx_look = caller.look_of_fx()
	_track = lane
	_heading = lane.way
	_pull_time = maxf(seconds, 0.05)
	_show(0.0)


func fly(strike: DemonStrike, numbers: DemonData) -> void:
	_way = Way.OUT
	_strike = strike
	_strike.push = numbers.elite_push
	_numbers = numbers
	_back_damage = maxi(1, roundi(_caller.hit_damage() * numbers.elite_share))


func is_going_back() -> bool:
	return _way == Way.BACK


func _tick_prop(delta: float) -> void:
	_show(delta)
	match _way:
		Way.OUT:
			_fly_out(delta)
		Way.BACK:
			_fly_back(delta)


func _show(delta: float) -> void:
	var model := get_node(^"Model") as Node3D
	var share := minf(age / _pull_time, 1.0) if _way == Way.HANGS else 1.0
	model.position.y = HEIGHT + DROP * pow(1.0 - share, 2.0)
	model.scale = Vector3.ONE * lerpf(0.3, 1.0, share)
	model.rotate_object_local(Vector3(0.8, 0.5, 0.33).normalized(), delta * SPIN * (3.0 if _way == Way.BACK else 1.0))
	if _way == Way.HANGS:
		return
	_dust_in -= delta
	if _dust_in <= 0.0:
		_dust_in = 0.1 if _way == Way.BACK else 0.22
		DemonDust.puff_at(get_parent(), global_position + Vector3.UP * HEIGHT, fx_look, 2, 0.3)


func _fly_out(delta: float) -> void:
	var step := _numbers.elite_speed * delta
	if _meets_stone(step) or _is_at_barrier():
		crumble()
		return
	global_position += _heading * step
	_flown += step
	for node in get_tree().get_nodes_in_group(&"commander"):
		var who := node as Node3D
		if who == null or who.get(&"is_dodging") == true or _gap_to(who) > BODY + HERO_HIT_RADIUS:
			continue
		if _is_cutting(who):
			_turn_back()
			return
		who.call(&"take_damage", _strike._hit(1.0, null, _heading, _strike.push))
		crumble()
		return
	if _flown >= _numbers.elite_length:
		crumble()


## In the middle of a swing at it: its blade is as good as there, whatever frame it counts from.
func _is_cutting(who: Node3D) -> bool:
	if who.get(&"is_attacking") != true:
		return false
	return (who.get(&"_attack_strike_dir") as Vector3).dot(-_heading) > 0.3


func _gap_to(node: Node3D) -> float:
	return ((node.global_position - global_position) * Vector3(1.0, 0.0, 1.0)).length()


func _meets_stone(step: float) -> bool:
	var from := global_position + Vector3.UP
	var ray := PhysicsRayQueryParameters3D.create(from, from + _heading * (step + BODY * 0.5), Tower.SHOT_BLOCKER_LAYER)
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _is_at_barrier() -> bool:
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	return fortress != null and _ring_radius(fortress) > 0.0 and _gap_to(fortress) <= _ring_radius(fortress) + BARRIER_GAP


## Straight at the one who threw it, wherever that has gone; on along its way when that one is dead.
func _fly_back(delta: float) -> void:
	var step := _numbers.elite_speed * _numbers.elite_scale * delta
	var alive := is_instance_valid(_caller) and not _caller.is_dead
	if alive:
		var to := (_caller.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
		if to.length() <= step + BODY:
			_strike_down(_caller)
			if not _caller.is_dead:
				_caller.stun_for(_numbers.elite_seconds)
			crumble()
			return
		_heading = to.normalized()
	elif _meets_stone(step):
		crumble()
		return
	global_position += _heading * step
	_flown += step
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var unit := node as DemonEnemy
		if unit != null and unit != _caller and not unit is DemonProp and not unit.is_dead and _gap_to(unit) <= SWATH:
			_strike_down(unit)
	if _flown >= _numbers.elite_length * 2.0:
		crumble()


## Once each: the commander's own hit, though not one of its sword's.
func _strike_down(unit: DemonEnemy) -> void:
	if unit in _struck:
		return
	_struck.append(unit)
	var info := DamageInfo.new(_back_damage, data.damage_type, null, 0.0, _heading, true)
	info.is_area = true
	unit.take_damage(info)
	DemonImpact.play(get_parent(), DemonArea.circle(unit.global_position, 1.5), fx_look, 1.0)


## A cut does not chip it: it turns it round.
func take_damage(damage_input: Variant, _p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	var info := damage_input as DamageInfo
	# The copy on a player's machine does not know how far it is: the server does.
	if net_link != null:
		return net_link.send_hit(info) if info != null and not info.is_dot else 0
	if is_dead or _way != Way.OUT or info == null or info.is_dot or not info.is_from_commander():
		return 0
	_turn_back()
	return 1


func _turn_back() -> void:
	_way = Way.BACK
	_flown = 0.0
	_heading = -_heading
	_track.unmark()
	# Nothing more for a sword to find.
	remove_from_group(&"enemy")
	invalidate_node_cache()
	var at := global_position + Vector3.UP * HEIGHT
	DemonSweep.cut(get_parent(), at, _heading, 2.4, 1.6, fx_look, 0.12, 5)
	EventBus.sfx_requested.emit(&"sword_hit_armor", at, -1)


func crumble() -> void:
	if is_dead:
		return
	_track.unmark()
	DemonImpact.play(get_parent(), DemonArea.circle(global_position, 1.6), fx_look, 0.9)
	DemonDust.puff_at(get_parent(), global_position + Vector3.UP * HEIGHT, fx_look, DemonDust.MOST, 0.7)
	EventBus.sfx_requested.emit(&"wall_crumble", global_position, -1)
	cull(&"BROKEN")
