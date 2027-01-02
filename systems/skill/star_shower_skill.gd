class_name StarShowerSkill
extends TimedSkill
## Star Shower: the commander raises a hand for CAST_TIME seconds and a ring of radius metres opens on the ground at
## the cursor (held to cast_range from the commander). Every MARK_GAP seconds a spot inside the ring is chosen at
## random, STAR_COUNT spots in all, the first at the moment of the cast. A star falls on each spot FALL_TIME after
## its mark and bursts there (star_radius metres, for the picture); every enemy inside the ring, wherever the star
## fell, takes damage (measured to the hurt box) when a star lands, so an enemy in the ring takes STAR_COUNT hits. A stun
## or leaving for the town stops new marks: the stars already marked still fall. A dodge frees the commander and stops none. The commander's death takes them all away. The stars are left on the field, the cooldown counts from the cast. It
## never stuns, slows or moves an enemy. Its moments for the sound are "star" (a star lands) and "final" (the last
## one lands). A single tier skill.

## Stars of one cast.
const STAR_COUNT := 30
## Game seconds between two marks.
const MARK_GAP := 0.1
## Game seconds from a mark to the star landing on it.
const FALL_TIME := 0.35
## Game seconds the commander holds the pose, rooted; the stars go on falling after it.
const CAST_TIME := 0.5

## Star index (0 based) was marked: it will land on point after FALL_TIME and reach radius metres.
signal star_marked(index: int, point: Vector3, radius: float, is_final: bool)
## Star index landed on point and hit everything within radius metres.
signal star_landed(index: int, point: Vector3, radius: float, is_final: bool)

## One entry per mark: {point, at (game second of the mark), radius, final (the last one), landed}.
var _marks: Array[Dictionary] = []
var _next_mark := 0
var _stopped := false
var _started := false
## The centre of the ring: where the cast put the skill.
var _cast_spot := Vector3.INF
## Picks the spots; a test may seed it.
var rng := RandomNumberGenerator.new()


func effect_length() -> float:
	return 0.0


func stops_with_cast() -> bool:
	return true


## Marks made so far.
func mark_count() -> int:
	return _marks.size()


## Where mark index (0 based) was made, INF when it was not.
func mark_point(index: int) -> Vector3:
	return _marks[index].point if index >= 0 and index < _marks.size() else Vector3.INF


## Metres star index (0 based) reaches round its mark.
func star_radius(_index: int) -> float:
	return value(&"star_radius")


## Metres the ring reaches round its centre; the stars fall inside it.
func ring_radius() -> float:
	return value(&"radius")


## Game second mark index (0 based) is made at.
static func mark_time(index: int) -> float:
	return MARK_GAP * float(index)


## True once new marks no longer come: all of them made, or the cast cut.
func marking_over() -> bool:
	return _stopped or _next_mark >= STAR_COUNT


func _ready() -> void:
	super._ready()
	rng.randomize()
	if SkillActor.is_shown_only(caster):
		return
	EventBus.town_state_changed.connect(_on_town_changed)


func _advance(from: float, to: float) -> bool:
	if not _started:
		_started = true
		_begin()
	while not _stopped and _next_mark < STAR_COUNT and crossed(from, to, mark_time(_next_mark)):
		_place_mark(_next_mark)
		_next_mark += 1
	for index in _marks.size():
		var mark: Dictionary = _marks[index]
		if not mark.landed and to >= float(mark.at) + FALL_TIME:
			_land(index)
	return not (marking_over() and _marks.all(func(mark: Dictionary) -> bool: return mark.landed))


## Takes the spot of the cast.
func _begin() -> void:
	_cast_spot = global_position


## Where mark index goes: a random spot inside the ring.
func _next_spot(_index: int) -> Vector3:
	var angle := rng.randf() * TAU
	var out := sqrt(rng.randf()) * ring_radius()
	return _cast_spot + Vector3(sin(angle), 0.0, cos(angle)) * out


func _place_mark(index: int) -> void:
	var point := _next_spot(index)
	var is_final := index == STAR_COUNT - 1
	var radius := star_radius(index)
	_marks.append({"point": point, "at": mark_time(index), "radius": radius, "final": is_final, "landed": false})
	star_marked.emit(index, point, radius, is_final)


func _land(index: int) -> void:
	var mark: Dictionary = _marks[index]
	mark.landed = true
	var point: Vector3 = mark.point
	var radius: float = mark.radius
	var is_final: bool = mark.final
	EventBus.skill_moment.emit(data.id, &"final" if is_final else &"star", point)
	star_landed.emit(index, point, radius, is_final)
	for enemy in targets_in_circle(_cast_spot, ring_radius()):
		if is_instance_valid(enemy):
			hit(enemy, value(&"damage"), flat_dir(point, enemy))


func _stop_marking() -> void:
	_stopped = true


func _on_cut_kept() -> void:
	_stop_marking()


func _on_town_changed(inside: bool) -> void:
	if inside:
		_stop_marking()


