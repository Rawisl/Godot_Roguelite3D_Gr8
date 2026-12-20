class_name StarChartRecorder
extends Node
## Keeps the stars of Star Chart. SkillRunner owns one for as long as Star Chart sits in an active slot and
## frees it when the skill leaves the slot, so a commander without the skill pays nothing for it. While it
## lives it listens to EventBus.skill_cast and leaves a star at the origin of every cast of another skill
## (the place of the strike for a skill thrown at a spot, the commander's feet for the rest), for STAR_TIME
## game seconds. A second press of a key and the hits of one cast send no cast signal, so one cast leaves one
## star; a cast the runner refuses sends none; Star Chart's own casts, the dodge and the Battle Cry leave none.
## At most MAX_STARS stand at once: a new star pushes the oldest out. Stars are kept while Star Chart is on
## cooldown. They are dropped at the start of a run, when the commander dies, when the commander goes into the
## town and when it goes in or out of the Hazard Trial room. Time comes from tick(), which SkillRunner calls
## with game time, so stars follow x2 / x3 and hold on Pause.

const SKILL_ID := &"star_chart"
const MAX_STARS := 4
## Game seconds a star waits.
const STAR_TIME := 8.0
## Metres on the ground from the commander within which a star is used up by a cast.
const REACH := 15.0

## The stars changed: one was added, used up, ran out or all were dropped.
signal stars_changed

## Per star: {point: Vector3, left: float}, oldest first.
var _stars: Array[Dictionary] = []


func _ready() -> void:
	add_to_group(&"star_chart_recorder")
	EventBus.skill_cast.connect(_on_skill_cast)
	EventBus.run_started.connect(clear)
	EventBus.commander_died.connect(clear)
	EventBus.town_state_changed.connect(_on_town_state_changed)
	EventBus.hazard_trial_entered.connect(_on_hazard_trial_entered)
	EventBus.hazard_trial_exited.connect(_on_hazard_trial_exited)


## Number of stars standing.
func count() -> int:
	return _stars.size()


## Where the stars stand, oldest first.
func points() -> PackedVector3Array:
	var result := PackedVector3Array()
	for star in _stars:
		result.append(star.point)
	return result


## Game seconds left of each star, in the order of points().
func times_left() -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for star in _stars:
		result.append(star.left)
	return result


## Leaves a star at point. The oldest goes when MAX_STARS already stand.
func add_star(point: Vector3) -> void:
	if not point.is_finite():
		return
	if _stars.size() >= MAX_STARS:
		_stars.remove_at(0)
	_stars.append({"point": point, "left": STAR_TIME})
	stars_changed.emit()


## Ages the stars by delta game seconds; the ones that ran out go.
func tick(delta: float) -> void:
	if _stars.is_empty():
		return
	var gone := false
	var i := 0
	while i < _stars.size():
		_stars[i].left -= delta
		if _stars[i].left <= 0.0:
			_stars.remove_at(i)
			gone = true
			continue
		i += 1
	if gone:
		stars_changed.emit()


## Number of stars within REACH of from on the ground plane.
func count_in_reach(from: Vector3) -> int:
	var found := 0
	for star in _stars:
		if flat_distance(from, star.point) <= REACH:
			found += 1
	return found


## Takes the stars within REACH of from out of the list and returns where they stood, oldest first. The
## farther ones stay.
func take_in_reach(from: Vector3) -> PackedVector3Array:
	var taken := PackedVector3Array()
	var kept: Array[Dictionary] = []
	for star in _stars:
		if flat_distance(from, star.point) <= REACH:
			taken.append(star.point)
		else:
			kept.append(star)
	if taken.is_empty():
		return taken
	_stars = kept
	stars_changed.emit()
	return taken


## Drops every star.
func clear() -> void:
	if _stars.is_empty():
		return
	_stars.clear()
	stars_changed.emit()


static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _on_skill_cast(skill_id: StringName, _slot: int, _level: int, origin: Vector3, _radius: float) -> void:
	if skill_id == SKILL_ID or is_queued_for_deletion():
		return
	add_star(origin)


func _on_town_state_changed(inside: bool) -> void:
	if inside:
		clear()


func _on_hazard_trial_entered(_wave_index: int, _enemy_types: Array) -> void:
	clear()


func _on_hazard_trial_exited(_reason: StringName, _kills: int, _gold: int, _xp: float, _mithril: int) -> void:
	clear()
