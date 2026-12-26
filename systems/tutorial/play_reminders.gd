class_name PlayReminders
extends RefCounted
## The speed buttons, the early call, the weather's icon and the third-person view (on a PC, once the
## run reaches wave 3) are not taught by stopping the fight. One
## that shows and is left unused for BeginnerData.remind_after seconds of play gets an arrow in the next
## break between waves for remind_time seconds, gone sooner once it is used or the break ends; the next
## one waits remind_gap seconds from that arrow coming. The one that came due first goes first. Once the account has used one it is never
## reminded again; until then it is reminded once in every run. ReminderArrows feeds it each frame and
## draws the arrow. In the third-person view no arrow comes, and one that is up steps aside (step_aside) until the view is
## from above again.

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
## When update or step_aside last ran, in pausable real time.
var _told_at := 0.0
## The ids the account has used, read from the save once and kept up to date here: update runs every
## frame and would otherwise look each up in the save each time.
var _learned: Dictionary[StringName, bool] = {}


func _init(data: BeginnerData) -> void:
	_data = data
	for id: StringName in ALL:
		if BeginnerRun.is_learned(LEARNED[id]):
			_learned[id] = true


## True once the account has used every one: nothing is left to remind of.
func all_learned() -> bool:
	return _learned.size() == ALL.size()


## The waits cut short, for tests and the like: id counts as shown long enough to be due, earlier_by
## seconds ahead of the others made due this way.
func make_due(id: StringName, earlier_by := 0.0) -> void:
	_seen[id] = TimeManager.pausable_real_time - _data.remind_after - 1.0 - earlier_by


## The wait since the last arrow is over.
func end_gap() -> void:
	_next_at = -INF


## The arrow up now has had its time: the next update takes it down.
func end_showing() -> void:
	_shown_until = TimeManager.pausable_real_time


## Called in place of update while the arrow that is up may not be seen: its time stands still, and it is back with the
## next update. One used meanwhile (used, as in update) goes for good.
func step_aside(used: Dictionary) -> void:
	var now := TimeManager.pausable_real_time
	_shown_until += now - _told_at
	_told_at = now
	_note_used(used)
	if used.get(_showing, false):
		_showing = &""


## The arrow that is up goes without having been seen out: it is due again in this run, at the next chance.
func put_back() -> void:
	_done.erase(_showing)
	_showing = &""
	_next_at = -INF


## Not reminded again in this run, its arrow taken down if it is up.
func skip_for_run(id: StringName) -> void:
	_done[id] = true
	if _showing == id:
		_showing = &""


## The one whose arrow is up, empty for none.
func showing() -> StringName:
	return _showing


## True once the account used it, or it was reminded in this run.
func is_done(id: StringName) -> bool:
	return _done.has(id) or _learned.has(id)


## shown and used say, for each id, whether it is on screen now and whether the player just used it;
## free says whether an arrow may come up now (a break between waves, nothing else lit).
func update(shown: Dictionary, used: Dictionary, free: bool) -> void:
	var now := TimeManager.pausable_real_time
	_told_at = now
	_note_used(used)
	for id: StringName in ALL:
		if shown.get(id, false) and not _seen.has(id):
			_seen[id] = now
	if _showing != &"":
		if now >= _shown_until or not shown.get(_showing, false) or used.get(_showing, false):
			_showing = &""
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
	_next_at = now + _data.remind_gap
	_done[due] = true


func _note_used(used: Dictionary) -> void:
	for id: StringName in ALL:
		if used.get(id, false) and not _learned.has(id):
			_learned[id] = true
			BeginnerRun.mark_learned(LEARNED[id])
