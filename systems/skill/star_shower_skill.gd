class_name StarShowerSkill
extends TimedSkill
## Star Shower: the commander raises a hand for CAST_TIME seconds and every MARK_GAP seconds marks a spot on the
## ground, STAR_COUNT spots in all, the first at the moment of the cast. A star falls on each spot FALL_TIME after
## its mark and hits every enemy within its circle once (measured to the hurt box); different stars may hit the same
## enemy. The first star takes the spot of the cast; the next ones follow the cursor as it is when they are marked,
## each clamped to cast_range from the commander. Stars 1 to 9 reach radius and hit for damage; the last reaches
## FINAL_SHARE of radius (so the card's meta level grows both together) and hits for final_damage.
## When there is no live cursor (a phone, or a target the game picked itself and the player has not steered away
## from) every star falls on the spot of the cast. A dodge, a stun, death, leaving for the town or a dead commander
## stops new marks: the stars already marked still fall, so a cut cast never lands the last star unless it was
## already marked. The stars are left on the field, the cooldown counts from the cast. It never stuns, slows or
## moves an enemy. Its moments for the sound are "star" (a small star lands) and "final" (the last one lands).
## A single tier skill.

## Stars of one cast; the last is the big one.
const STAR_COUNT := 10
## Game seconds between two marks.
const MARK_GAP := 0.2
## Game seconds from a mark to the star landing on it.
const FALL_TIME := 0.35
## Game seconds the commander holds the pose, rooted: the last mark comes at MARK_GAP * (STAR_COUNT - 1).
const CAST_TIME := 2.0
## Radius of the last star as a share of radius.
const FINAL_SHARE := 1.75
## Metres the cursor must move from where it was at the cast before it counts as steered by the player.
const STEER_DISTANCE := 0.5

## Star index (0 based) was marked: it will land on point after FALL_TIME and reach radius metres.
signal star_marked(index: int, point: Vector3, radius: float, is_final: bool)
## Star index landed on point and hit everything within radius metres.
signal star_landed(index: int, point: Vector3, radius: float, is_final: bool)

## One entry per mark: {point, at (game second of the mark), radius, final, landed}.
var _marks: Array[Dictionary] = []
var _next_mark := 0
var _stopped := false
var _started := false
## The spot of the cast (the node's own place, clamped), and the live cursor as it was at the first tick.
var _cast_spot := Vector3.INF
var _cursor_at_cast := Vector3.INF
## True when the cast went to the cursor itself, so every later mark follows it; false when the game picked the spot.
var _cast_followed_cursor := false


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
func star_radius(index: int) -> float:
	return value(&"radius") * (FINAL_SHARE if index == STAR_COUNT - 1 else 1.0)


## Game second mark index (0 based) is made at.
static func mark_time(index: int) -> float:
	return MARK_GAP * float(index)


## True once new marks no longer come: all of them made, or the cast cut.
func marking_over() -> bool:
	return _stopped or _next_mark >= STAR_COUNT


func _ready() -> void:
	super._ready()
	EventBus.commander_died.connect(_stop_marking)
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


## Takes the spot of the cast and the cursor as it is now, to tell later whether the player steers.
func _begin() -> void:
	_cast_spot = global_position
	_cursor_at_cast = _live_cursor()
	if not _cursor_at_cast.is_finite():
		return
	var reach := value(&"cast_range")
	var flat := GravityWellSkill.well_point(caster.global_position, _cursor_at_cast, reach)
	_cast_followed_cursor = _flat_distance(flat, _cast_spot) <= STEER_DISTANCE


## The cursor on the ground, INF when there is none (a phone leaves it unset).
func _live_cursor() -> Vector3:
	var at: Variant = caster.get("aim_point")
	return at if at is Vector3 and (at as Vector3).is_finite() else Vector3.INF


## Where the next mark goes: the cast's own spot for the first one, then the cursor when the player steers it,
## else the spot of the cast again; clamped to cast_range from the commander.
func _next_spot(index: int) -> Vector3:
	if index == 0:
		return _cast_spot
	var live := _live_cursor()
	if not live.is_finite():
		return _cast_spot
	var steered := _cast_followed_cursor or not _cursor_at_cast.is_finite() \
			or _flat_distance(live, _cursor_at_cast) > STEER_DISTANCE
	if not steered:
		return _cast_spot
	return GravityWellSkill.well_point(caster.global_position, live, value(&"cast_range"))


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
	var base := value(&"final_damage") if is_final else value(&"damage")
	for enemy in targets_in_circle(point, radius):
		if is_instance_valid(enemy):
			hit(enemy, base, flat_dir(point, enemy), is_final)


func _stop_marking() -> void:
	_stopped = true


func _on_cut_kept() -> void:
	_stop_marking()


func _on_town_changed(inside: bool) -> void:
	if inside:
		_stop_marking()


## Distance on the ground between two points.
static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
