extends "res://levels/inferno/enemies/inferno_enemy.gd"
## Cinder spider. They go in pairs with a burning thread strung between them; by the commander they
## take a side each and change sides, drawing the thread across. Kill either and it snaps.
## An elite weaves a whole web: with a mate it hangs between the two, alone a smaller one lies under it.

const Cord := preload("res://levels/inferno/enemies/spider_thread.gd")
const Web := preload("res://levels/inferno/enemies/spider_web.gd")
const PAIR_RANGE := 9.0
const WEAVE := 0.9
## Metres each stands to the side of the commander.
const FLANK := 2.6
## Seconds held on one side, then seconds left to bite as any unit.
const HOLD := 2.6
const FREE := 1.8
## Its plain blow: it darts this far along a narrow line.
const POUNCE := 1.6

var mate: Node
var side := 1.0
var _clock := 0.0
var _check := 0.0
## The web under a lone elite.
var _mat: Node3D


func _ready() -> void:
	super()
	leads = true


func _attack_lunge() -> float:
	return POUNCE if super() > 0.0 else 0.0


func _update_state(delta: float) -> void:
	if mate != null and (not is_instance_valid(mate) or mate.is_dead or mate.mate != self):
		mate = null
	_check -= delta
	if mate == null and _check <= 0.0 and skill == &"" and not spawn_grace and not is_in_spawn_zone:
		_check = 0.4
		_pair_up()
		if mate == null and has_elite_skill() and not is_instance_valid(_mat):
			_mat = _string(Web, self, null)
			_weave()
	super(delta)


func _pair_up() -> void:
	for other in others_within(PAIR_RANGE):
		if other.get_script() == get_script() and other.mate == null and other.skill == &"" \
				and not other.spawn_grace and not other.is_in_spawn_zone:
			mate = other
			other.mate = self
			side = 1.0
			other.side = -1.0
			# The web burns for an elite's blow, whichever of the two found the other.
			if has_elite_skill():
				_string(Web, self, other)
			elif other.has_elite_skill():
				_string(Web, other, self)
			else:
				_string(Cord, self, other)
			_weave()
			other._weave()
			return


func _string(kind: Script, from: Node3D, to: Node3D) -> Node3D:
	var silk: Node3D = kind.new()
	silk.from = from
	silk.to = to
	silk.arming = WEAVE
	holder().add_child(silk)
	sfx(&"inf_thread")
	return silk


func _weave() -> void:
	start_skill(&"weave")
	if mate != null:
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
