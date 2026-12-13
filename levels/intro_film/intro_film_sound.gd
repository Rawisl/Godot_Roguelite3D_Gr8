class_name IntroFilmSound
extends RefCounted
## Asks for the sounds of the intro film as its time passes. advance() sends every sound whose moment
## lies between two times, so nothing is missed at a low frame rate.

const Timeline := preload("res://levels/intro_film/intro_film_timeline.gd")
## Ticks per second while the number falls, at the first three ripples, the next three and the rest.
## Above 15 some ticks come closer than AudioManager.repeat_window at 60 frames a second and are dropped.
const FALL_TICKS: Array[float] = [5.0, 11.0, 14.0]
const SPEECH_TICKS := 7.0


static func advance(from: float, to: float) -> void:
	for cue in cues(from, to):
		EventBus.sfx_requested.emit(cue, Vector3.ZERO, -1)


static func cues(from: float, to: float) -> Array[StringName]:
	var due: Array[StringName] = []
	if _passed(1.22, from, to):
		due.append_array([&"film_tick", &"film_toll"])
	if _passed(3.15, from, to):
		due.append(&"film_tick")
	if _passed(4.1, from, to):
		due.append(&"film_flame")
	for index in range(Timeline.RIPPLES.size()):
		var start := Timeline.RIPPLES[index]
		if _passed(start, from, to):
			due.append(&"film_ripple_people" if index < 3 else &"film_ripple_enemy" if index < 6 else &"film_ripple_fox")
		if to > start and from < start + Timeline.FALL_TIME and _counted(FALL_TICKS[mini(index / 3, 2)], from - start, to - start):
			due.append(&"film_tick")
	for pair in Timeline.GLITCHES:
		if _passed(Timeline.RIPPLES[pair[0]] + 0.05, from, to):
			due.append(&"film_glitch")
	for bubble in IntroFilmOverlay.BUBBLES:
		if _passed(bubble[1], from, to):
			due.append(&"film_whisper")
	if _passed(IntroFilmOverlay.FAREWELL_FROM, from, to):
		due.append(&"film_whisper")
	if to > Timeline.SPEECHES[0] and to < Timeline.SPEECH_END and _counted(SPEECH_TICKS, from, to):
		due.append(&"film_tick")
	if floorf(Timeline.hours_back(from) + 0.1) < floorf(Timeline.hours_back(to) + 0.1) and to < Timeline.TWELVE:
		due.append_array([&"film_tick", &"film_toll"])
	if _passed(Timeline.PORTAL_FROM, from, to):
		due.append(&"film_portal")
	if _passed(Timeline.TWELVE + 0.1, from, to):
		due.append(&"film_zero")
	return due


static func _passed(moment: float, from: float, to: float) -> bool:
	return from < moment and to >= moment


static func _counted(rate: float, from: float, to: float) -> bool:
	return floorf(from * rate) != floorf(to * rate)
