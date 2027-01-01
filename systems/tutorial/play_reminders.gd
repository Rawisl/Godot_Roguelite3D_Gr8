class_name PlayReminders
extends RefCounted
## The speed buttons, the early call, the weather's icon and the third-person view (on a PC, once the
## run reaches wave 3) are not taught by stopping the fight. One
## that shows and is left unused for BeginnerData.remind_after seconds of play gets an arrow in the next
## break between waves for remind_time seconds, gone sooner once it is used or the break ends; the next
## one waits remind_gap seconds from that arrow coming. The one that came due first goes first. Once the account has used one it is never
## reminded again; until then it is reminded once in every run. The early call is a habit rather than something found out
## once: it is reminded again and again, until the account has called BeginnerData.remind_calls waves early. It comes
## last: a break belongs to one thing, so it stays away from one that had a lesson or another arrow, and after its own
## turn it leaves the next BeginnerData.remind_call_rest breaks free. ReminderArrows feeds it each frame and draws the arrow. In the third-person view no arrow comes, and one that is up steps aside (step_aside) until the view is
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
	CALL: &"calls_waves",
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
## Waves the account has called early so far, up to BeginnerData.remind_calls.
var _calls := 0
## Seconds of the break that runs until the call is reminded, how long the button could be pressed in it with nothing
## else going on, and whether the reminder has come.
var _call_wait := INF
var _call_waited := 0.0
var _call_told := false
## Breaks to come that the call leaves free.
var _call_rest := 0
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
	while _calls < _data.remind_calls and BeginnerRun.is_learned(_call_key(_calls + 1)):
		_calls += 1


## What the account keeps its nth early call under.
static func _call_key(count: int) -> StringName:
	return StringName("%s_%d" % [LEARNED[CALL], count])


## A break begins: the call is reminded once in it if it is its turn, after BeginnerData.remind_call_after seconds, or half way through a
## short one (note_break_left).
func new_break() -> void:
	restart_wait()
	_call_told = _call_rest > 0
	_call_rest = maxi(_call_rest - 1, 0)


## A lesson has the player in this break: the call stays away until the next one, and an arrow that is up goes, its turn
## not used up.
func give_way() -> void:
	_call_told = true
	if _showing == CALL:
		_call_rest = 0
		_showing = &""
	elif _showing != &"":
		put_back()


## The clock of the break runs, or runs again after a lesson held it: the wait for the call starts here.
func restart_wait() -> void:
	_call_wait = _data.remind_call_after
	_call_waited = 0.0


## The break has this many real seconds left. The first half of a short one is the wait.
func note_break_left(seconds: float) -> void:
	_call_wait = minf(_call_wait, _call_waited + seconds * 0.5)


## Waves the account has called early, as far as they are counted.
func calls() -> int:
	return _calls


## True once the account has used every one: nothing is left to remind of.
func all_learned() -> bool:
	return _learned.size() == ALL.size()


## The waits cut short, for tests and the like: id counts as shown long enough to be due, earlier_by
## seconds ahead of the others made due this way.
func make_due(id: StringName, earlier_by := 0.0) -> void:
	if id == CALL:
		_call_waited = INF
		return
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
	if _showing == CALL:
		_call_told = false
		_call_rest = 0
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
## free says whether an arrow may come up now (a break between waves, nothing else lit). held keeps a new one back
## while cards stand over the fight; the wait for the early call goes on.
func update(shown: Dictionary, used: Dictionary, free: bool, held := false) -> void:
	var now := TimeManager.pausable_real_time
	var since := now - _told_at
	_told_at = now
	_note_used(used)
	for id: StringName in ALL:
		if shown.get(id, false) and not _seen.has(id):
			_seen[id] = now
	if _showing != &"":
		if now >= _shown_until or not shown.get(_showing, false) or used.get(_showing, false):
			_showing = &""
		return
	if not free:
		return
	if shown.get(CALL, false):
		_call_waited += since
	if held:
		return
	var due := _due(shown, now)
	if due != &"":
		_showing = due
		_shown_until = now + _data.remind_time
		_next_at = now + _data.remind_gap
		_done[due] = true
		_call_told = true
	elif shown.get(CALL, false) and not is_done(CALL) and not _call_told and _call_waited >= _call_wait:
		_showing = CALL
		_shown_until = now + _data.remind_time
		_call_told = true
		_call_rest = _data.remind_call_rest


## The one that has waited longest of those reminded once in a run, empty while none is due.
func _due(shown: Dictionary, now: float) -> StringName:
	var due := &""
	if now < _next_at:
		return due
	for id: StringName in _seen:
		if id == CALL or is_done(id) or not shown.get(id, false) or now < _seen[id] + _data.remind_after:
			continue
		if due == &"" or _seen[id] < _seen[due]:
			due = id
	return due


func _note_used(used: Dictionary) -> void:
	for id: StringName in ALL:
		if used.get(id, false) and not _learned.has(id):
			if id == CALL:
				_calls += 1
				BeginnerRun.mark_learned(_call_key(_calls))
				if _calls < _data.remind_calls:
					continue
			_learned[id] = true
			BeginnerRun.mark_learned(LEARNED[id])
