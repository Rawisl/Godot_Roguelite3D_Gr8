class_name PlayReminders
extends RefCounted
## The speed buttons, the early call, the weather's icon and the third-person view (on a PC, once the
## run reaches wave 3) are not taught by stopping the fight. One
## that shows and is left unused for BeginnerData.remind_after seconds of play gets an arrow for
## remind_time seconds, gone sooner once it is used; the next one waits remind_gap seconds after that
## arrow went. The one that came due first goes first. Once the account has used one it is never
## reminded again; until then it is reminded once in every run. ReminderArrows feeds it each frame and
## draws the arrow.

const SPEED := &"speed"
const CALL := &"call"
const WEATHER := &"weather"
const VIEW := &"view"
const ALL: Array[StringName] = [SPEED, CALL, WEATHER, VIEW]
## What the account keeps each under once it was used (BeginnerRun.is_learned): the keys of the lessons
## they replaced, so an account that learned one there is not reminded of it.
const LEARNED := {
	SPEED: &"speed_up",
	CALL: &"step_countdown2",
	WEATHER: &"weather",
	VIEW: BeginnerViewToast.LESSON,
}

var _data: BeginnerData
## When each first showed in this run, in pausable real time; missing before that.
var _seen: Dictionary[StringName, float] = {}
## Reminded in this run: not again before the next run.
var _done: Dictionary[StringName, bool] = {}
var _showing: StringName = &""
var _shown_until := INF
var _next_at := -INF


func _init(data: BeginnerData) -> void:
	_data = data


## The one whose arrow is up, empty for none.
func showing() -> StringName:
	return _showing


## True once the account used it, or it was reminded in this run.
func is_done(id: StringName) -> bool:
	return _done.has(id) or BeginnerRun.is_learned(LEARNED[id])


## shown and used say, for each id, whether it is on screen now and whether the player just used it;
## free says whether an arrow may come up now (nothing else lit, the fight moving).
func update(shown: Dictionary, used: Dictionary, free: bool) -> void:
	var now := TimeManager.pausable_real_time
	for id: StringName in ALL:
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
		if is_done(id) or not shown.get(id, false) or now < _seen[id] + _data.remind_after:
			continue
		if due == &"" or _seen[id] < _seen[due]:
			due = id
	if due == &"":
		return
	_showing = due
	_shown_until = now + _data.remind_time
	_done[due] = true
