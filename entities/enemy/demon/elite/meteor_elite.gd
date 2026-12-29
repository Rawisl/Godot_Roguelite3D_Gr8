extends DemonEliteMove
## It pulls a burning rock down in front of its chest and throws it at the commander, slowly. A cut of the commander's sends
## it back at whoever threw it (ReturnRock).

const ROCK := "res://entities/enemy/demon/elite/return_rock.tscn"
## Nearer than this there is no time to answer it.
const NEAREST := 5.0
## Metres ahead of it the rock hangs, at the size its model was made in.
const AHEAD := 1.1

var _rock: ReturnRock
var _lane: DemonArea


func _wants() -> bool:
	var who := hero_within(data().elite_range)
	return who != null and unit._flat_distance_to(who) >= NEAREST


func _begin() -> void:
	var way := face(hero().global_position)
	var from := feet() + way * AHEAD * unit.model_size() * unit.scale.x
	_lane = DemonArea.line(from, way, data().elite_length, data().elite_width)
	_lane.mark(data().elite_windup + data().elite_length / data().elite_speed)
	unit.play_strike(&"attack", data().elite_windup)
	unit.charge_on("ArmL", data().elite_windup, 0.8, MeteorCaller.HAND_L)
	unit.charge_on("ArmR", data().elite_windup, 0.8, MeteorCaller.HAND_R)
	_rock = put_down(ROCK, from) as ReturnRock
	_rock.hang(unit as MeteorCaller, _lane, data().elite_windup)


func _run(_delta: float) -> void:
	if not is_instance_valid(_rock) or _rock.is_dead:
		finish()
		return
	if age < data().elite_windup:
		return
	_rock.fly(hit(data().elite_power), data())
	unit._sound_attack(&"bomb_throw")
	_rock = null
	unit._recover_left = data().blow_recover
	finish()


func _cut() -> void:
	unit._drop_charges()
	if is_instance_valid(_rock):
		_rock.crumble()
	_rock = null
