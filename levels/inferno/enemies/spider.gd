extends "res://levels/inferno/enemies/inferno_enemy.gd"
## Cinder spider. They go in pairs with a burning thread strung between them; by the commander they
## take a side each and change sides, drawing the thread across. Kill either and it snaps.

const Cord := preload("res://levels/inferno/enemies/spider_thread.gd")
const PAIR_RANGE := 9.0
const WEAVE := 0.9
## Metres each stands to the side of the commander.
const FLANK := 2.6
## Seconds held on one side, then seconds left to bite as any unit.
const HOLD := 2.6
const FREE := 1.8

var mate: Node
var side := 1.0
var _clock := 0.0
var _check := 0.0


func _update_state(delta: float) -> void:
	if mate != null and (not is_instance_valid(mate) or mate.is_dead or mate.mate != self):
		mate = null
	_check -= delta
	if mate == null and _check <= 0.0 and skill == &"" and not spawn_grace and not is_in_spawn_zone:
		_check = 0.4
		_pair_up()
	super(delta)


func _pair_up() -> void:
	for other in others_within(PAIR_RANGE):
		if other.get_script() == get_script() and other.mate == null and other.skill == &"" \
				and not other.spawn_grace and not other.is_in_spawn_zone:
			mate = other
			other.mate = self
			side = 1.0
			other.side = -1.0
			var thread := Cord.new()
			thread.from = self
			thread.to = other
			thread.arming = WEAVE
			holder().add_child(thread)
			_weave()
			other._weave()
			sfx(&"inf_thread")
			return


func _weave() -> void:
	start_skill(&"weave")
	face(mate.global_position)
	play_timed(&"weave")


func _tick_skill(_delta: float) -> void:
	if skill_time >= WEAVE:
		_clock = 0.0
		end_skill(0.0)


func _hold_ground(delta: float) -> bool:
	if mate == null or not is_after_hero() or hero_within(9.0) == null:
		return false
	_clock += delta
	if _clock >= HOLD + FREE:
		_clock = 0.0
		side = -side
	if _clock >= HOLD:
		return false
	var target := hero()
	# The line through both of them, across the way they came from.
	var from_pair: Vector3 = target.global_position - (global_position + mate.global_position) * 0.5
	from_pair.y = 0.0
	if from_pair.length_squared() < 0.04:
		from_pair = Vector3.RIGHT
	var across := from_pair.normalized().cross(Vector3.UP)
	var spot := target.global_position + across * side * FLANK
	if flat_distance(spot) > 0.5:
		walk_to(spot)
		keep_clip(&"walk")
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		face(target.global_position)
		keep_clip(&"idle")
	return true
