class_name BeginnerReminders
extends RefCounted
## The speed buttons, the early call and the weather's icon are not taught by stopping the fight. One
## that shows and is left unused for BeginnerData.remind_after seconds of play gets an arrow for
## remind_time seconds, gone sooner once it is used; the next one waits remind_gap seconds after that
## arrow went. The one that came due first goes first. Each is reminded once for an account, and one
## used is never reminded. BeginnerPointer feeds it each frame and draws the arrow.

const SPEED := &"speed"
const CALL := &"call"
const WEATHER := &"weather"
## What each is kept as learned under (BeginnerRun.is_learned).
const LEARNED := {
	SPEED: BeginnerSteps.LESSON_SPEED,
	CALL: &"step_countdown2",
	WEATHER: BeginnerSteps.LESSON_WEATHER,
}

var _data: BeginnerData
## When each first showed in this run, in pausable real time; missing before that.
var _seen: Dictionary[StringName, float] = {}
var _showing: StringName = &""
var _shown_until := INF
var _next_at := -INF


func _init(data: BeginnerData) -> void:
	_data = data


## The one whose arrow is up, empty for none.
func showing() -> StringName:
	return _showing


## shown and used say, for each id, whether it is on screen now and whether the player just used it;
## free says whether an arrow may come up now (nothing else lit, the fight moving).
func update(shown: Dictionary, used: Dictionary, free: bool) -> void:
	var now := TimeManager.pausable_real_time
	for id: StringName in LEARNED:
		if used.get(id, false) and not BeginnerRun.is_learned(LEARNED[id]):
			BeginnerRun.mark_learned(LEARNED[id])
		if shown.get(id, false) and not _seen.has(id):
			_seen[id] = now
	if _showing != &"":
		if now >= _shown_until or not shown.get(_showing, false) or used.get(_showing, false):
			_showing = &""
			_next_at = now + _data.remind_gap
		return
	if not free or now < _next_at:
		return
	var due := &""
	for id: StringName in _seen:
		if BeginnerRun.is_learned(LEARNED[id]) or not shown.get(id, false) or now < _seen[id] + _data.remind_after:
			continue
		if due == &"" or _seen[id] < _seen[due]:
			due = id
	if due == &"":
		return
	_showing = due
	_shown_until = now + _data.remind_time
	# Reminded once: it never comes back, used or not.
	BeginnerRun.mark_learned(LEARNED[due])
