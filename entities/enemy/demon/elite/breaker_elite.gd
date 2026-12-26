extends DemonEliteMove
## Its arms split the ground along a strip, and a mound of rock comes up at the end of it. It gathers itself for
## elite_seconds, then rams the mound, which bursts all round. A commander in the way of the ram is thrown along, up to the
## mound.

enum Step { QUAKE, GATHER, RAM }

const MOUND := "res://entities/enemy/demon/elite/stone_mound.tscn"
const RAM_TIME := 0.42
## Metres before its middle the ram already hits.
const RAM_AHEAD := 1.4
## Metres short of the middle of the mound the commander is thrown to.
const THROW_STOP := 1.6
## The strip ends that far from rock and from the barrier, and is never shorter than SHORTEST.
const ROCK_ROOM := 1.0
const BARRIER_ROOM := 1.5
const SHORTEST := 3.0
## Metres short of the middle of the mound its head strikes.
const RAM_STOP := 1.3

var _step := Step.QUAKE
var _strip: DemonArea
var _blast: DemonArea
## The ground the ram runs over, and how far along it the unit has come.
var _run_up: DemonArea
var _rammed := 0.0
var _has_thrown := false
var _mound: StoneMound


func _wants() -> bool:
	return hero_within(data().elite_range) != null


func _begin() -> void:
	_step = Step.QUAKE
	_blast = null
	var way := face(hero().global_position)
	_strip = DemonArea.line(feet(), way, _open_run(way), data().elite_width)
	_strip.mark(data().elite_windup)
	unit.play_strike(&"blow", data().elite_windup)
	unit.charge_on("ArmL", data().elite_windup, 1.0, BladeBreaker.IRON_L)
	unit.charge_on("ArmR", data().elite_windup, 1.0, BladeBreaker.IRON_R)


## Metres the ground runs open that way.
func _open_run(way: Vector3) -> float:
	var length := data().elite_length
	var eye := feet() + Vector3.UP
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + way * (length + ROCK_ROOM), Tower.SHOT_BLOCKER_LAYER)
	var hit_rock := unit.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit_rock.is_empty():
		length = minf(length, eye.distance_to(hit_rock.position) - ROCK_ROOM)
	var fortress := unit.get_tree().get_first_node_in_group(&"fortress") as Node3D
	var ring := Enemy._ring_radius(fortress)
	if ring > 0.0:
		var step := SHORTEST
		while step < length and PillarStalker._flat_between(feet() + way * step, fortress.global_position) >= ring + BARRIER_ROOM:
			step += 0.5
		length = minf(length, step)
	return maxf(length, SHORTEST)


func _run(_delta: float) -> void:
	match _step:
		Step.QUAKE:
			if age >= data().elite_windup:
				_quake()
		Step.GATHER:
			if age >= data().elite_windup + data().elite_seconds:
				_step = Step.RAM
				unit.play_strike(&"attack", RAM_TIME)
				_rammed = 0.0
				_has_thrown = false
				unit._start_slide(_strip.way * maxf(_strip.reach - RAM_STOP, 0.0), RAM_TIME)
				unit._sound_attack(&"rider_charge")
		Step.RAM:
			_throw_along()
			if age >= data().elite_windup + data().elite_seconds + RAM_TIME:
				_burst()


func _quake() -> void:
	_step = Step.GATHER
	hit(1.0).land_in(unit.get_tree(), _strip)
	var middle := _strip.origin + _strip.way * _strip.reach
	DemonImpact.play(unit.get_parent(), _strip, unit.look_of_fx(), 1.0)
	unit._sound_attack(&"enemy_siege")
	_mound = put_down(MOUND, middle) as StoneMound
	_mound.rotation.y = unit.rotation.y
	_mound.rise(data().elite_life, unit.look_of_fx())
	_blast = DemonArea.circle(middle, data().elite_radius)
	_blast.mark(data().elite_seconds + RAM_TIME)
	_run_up = DemonArea.line(_strip.origin, _strip.way, _strip.reach, data().ram_width)
	_run_up.mark(data().elite_seconds + RAM_TIME)


## The commander it runs into is hit once and flies ahead of it, to the foot of the mound.
func _throw_along() -> void:
	var from := _rammed
	_rammed = maxf(from, (feet() - _strip.origin).dot(_strip.way))
	var who := hero()
	if _has_thrown or who == null or who.get(&"is_dodging") == true:
		return
	var swept := DemonArea.line(_strip.origin + _strip.way * from, _strip.way, _rammed - from + RAM_AHEAD, data().ram_width)
	if not swept.touches(who.global_position, Enemy.HERO_HIT_RADIUS):
		return
	_has_thrown = true
	var along := (who.global_position - _strip.origin).dot(_strip.way)
	var to_mound := _strip.origin + _strip.way * (_strip.reach - THROW_STOP) - who.global_position
	to_mound.y = 0.0
	# Past the foot of the mound already: just off its line.
	var far := to_mound.length() if along < _strip.reach - THROW_STOP else 0.0
	who.call(&"take_damage", hit(data().ram_power)._hit(1.0, unit, to_mound.normalized() if far > 0.1 else _strip.way, far))


func _burst() -> void:
	var strike := hit(data().elite_power)
	strike.push = data().elite_push
	strike.land_in(unit.get_tree(), _blast)
	DemonImpact.play(unit.get_parent(), _blast, unit.look_of_fx(), 1.5)
	unit._sound_attack(&"brute_shock")
	if is_instance_valid(_mound):
		_mound.shatter()
	_mound = null
	unit._recover_left = data().blow_recover
	finish()


func _cut() -> void:
	if _step == Step.QUAKE:
		_strip.unmark()
	elif _blast != null:
		_blast.unmark()
		_run_up.unmark()
