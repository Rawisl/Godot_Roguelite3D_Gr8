class_name TownTalk
extends RefCounted
## Picks what gets said next, so that nothing is heard twice in a run and what has not been heard
## in earlier runs comes first.
##
## A dialogue file names its cues [who_]kind_number. `kind` is hello, chat, busy, rare, war, or a
## piece of news: low, hurt, clean, boss, revived, fog, rain, sandstorm, blood. `who` narrows a cue
## in a shared file to one temper or trade (or, in chatter, to one pair of groups).

const SAVE_PATH := "user://town_talk.cfg"
const RARE_CHANCE := 0.07
## How often a shared speaker with lines of its own temper uses one over a common one.
const OWN_CHANCE := 0.6
## Talks one person has for a wave before only brushing the commander off.
const PATIENCE := 2
## How many people bring up one piece of news.
const TELLERS := 2
## Lines that may come back within a run: a short brush-off, or the alarm.
const REPEATABLE: Array[String] = ["busy", "war"]
const NEWS: Array[String] = ["low", "revived", "boss", "hurt", "clean", "fog", "rain", "sandstorm", "blood"]
const WEATHERS: Dictionary = {&"fog": "fog", &"rain": "rain", &"sandstorm": "sandstorm", &"blood_moon": "blood"}

## What the run is like now.
var combat := false
var low := false
var weather := &""

var _path: String
var _memory := ConfigFile.new()
var _clock := 0
## "book/cue" said this run.
var _used: Dictionary[String, int] = {}
## Speaker to talks had since the wave began.
var _talks: Dictionary[StringName, int] = {}
## News kind to {serial, left}: how many more people will speak of it.
var _news: Dictionary[String, Dictionary] = {}
## "speaker/kind" to the serial already spoken about.
var _told: Dictionary[String, int] = {}
## Speakers who have greeted this run.
var _greeted: Dictionary[StringName, bool] = {}
var _serial := 0
var _rng := RandomNumberGenerator.new()


func _init(path := SAVE_PATH) -> void:
	_path = path
	_memory.load(_path)
	_clock = _memory.get_value("talk", "clock", 0)
	_rng.randomize()


## A wave is on its way: old news is dropped and everyone has time to talk again.
func new_round() -> void:
	combat = true
	_talks.clear()
	_news.clear()


## Something worth speaking of happened.
func tell(kind: String) -> void:
	_serial += 1
	_news[kind] = {"serial": _serial, "left": TELLERS}


## The line `speaker` opens with. `books` lists [file name, its cues], the speaker's own file
## first. Returns {book, cue}, empty when there is nothing to say.
func pick(speaker: StringName, temper: StringName, named: bool, books: Array) -> Dictionary:
	if combat:
		return _from(books, "war", temper)
	var talks: int = _talks.get(speaker, 0)
	_talks[speaker] = talks + 1
	var result := {}
	# A regular greets once ever; anyone else greets once a run.
	var met: bool = _memory.get_value("met", speaker, false) if named else _greeted.has(speaker)
	_greeted[speaker] = true
	if not met:
		result = _from(books, "hello", temper)
		if not result.is_empty():
			if named:
				_memory.set_value("met", speaker, true)
				_memory.save(_path)
			return result
	if talks >= PATIENCE:
		return _from(books, "busy", temper)
	result = _news_for(speaker, temper, books)
	if result.is_empty() and _rng.randf() < RARE_CHANCE:
		result = _from(books, "rare", temper)
	if result.is_empty():
		result = _from(books, "chat", temper)
	if result.is_empty():
		result = _from(books, "busy", temper)
	return result


## A line of one kind for one `who` from a shared file, such as chatter between two people:
## {book, cue}, empty when every such line has been said.
func line(book: String, cues: PackedStringArray, kind: String, who: String) -> Dictionary:
	return _from([[book, cues]], kind, StringName(who), false)


## The news people could be chatting about, "" when there is none.
func topic() -> String:
	var current := _current_news()
	return "" if current.is_empty() else current.keys()[_rng.randi_range(0, current.size() - 1)]


func _current_news() -> Dictionary:
	var current := _news.duplicate()
	# The state of the walls and the sky last as long as they do.
	if low:
		current.get_or_add("low", {"serial": 0, "left": TELLERS})
	else:
		current.erase("low")
	if WEATHERS.has(weather):
		current.get_or_add(WEATHERS[weather], {"serial": 0, "left": TELLERS})
	return current


func _news_for(speaker: StringName, temper: StringName, books: Array) -> Dictionary:
	var current := _current_news()
	for kind in NEWS:
		if not current.has(kind):
			continue
		var news: Dictionary = current[kind]
		var key := "%s/%s" % [speaker, kind]
		# Fresh news has a new serial; the weather and the walls keep serial 0.
		if news.left <= 0 or _told.get(key, -1) >= news.serial:
			continue
		var result := _from(books, kind, temper)
		if result.is_empty():
			continue
		_told[key] = news.serial
		if _news.has(kind):
			_news[kind].left -= 1
		else:
			_news[kind] = {"serial": 0, "left": TELLERS - 1}
		return result
	return {}


## A cue of one kind out of the first file that still has one, and remembers it. Lines of the
## speaker's own temper and common ones mix; `shared` false takes only the speaker's own.
func _from(books: Array, kind: String, temper: StringName, shared := true) -> Dictionary:
	for book: Array in books:
		var own: Array[String] = []
		var common: Array[String] = []
		for cue: String in book[1]:
			var parts := cue.split("_")
			if parts.size() < 2 or parts[parts.size() - 2] != kind:
				continue
			var who := "_".join(parts.slice(0, parts.size() - 2))
			if who.is_empty():
				if shared:
					common.append(cue)
			elif who == String(temper):
				own.append(cue)
		var cue := _fresh(book[0], kind, own, common)
		if not cue.is_empty():
			_clock += 1
			var key := "%s/%s" % [book[0], cue]
			_used[key] = _clock
			_memory.set_value("heard", key, _clock)
			_memory.set_value("talk", "clock", _clock)
			_memory.save(_path)
			return {"book": book[0], "cue": cue}
	return {}


func _fresh(book: String, kind: String, own: Array[String], common: Array[String]) -> String:
	var unused := func(cue: String) -> bool: return not _used.has("%s/%s" % [book, cue])
	var mine := own.filter(unused)
	var ours := common.filter(unused)
	var pool: Array = mine if not mine.is_empty() and (ours.is_empty() or _rng.randf() < OWN_CHANCE) else ours
	if pool.is_empty():
		if not kind in REPEATABLE:
			return ""
		pool = own + common
	if pool.is_empty():
		return ""
	# Never heard first; after that, one of the longest silent.
	var age := func(cue: String) -> int: return _memory.get_value("heard", "%s/%s" % [book, cue], 0)
	var oldest: int = pool.map(age).min()
	var window := 0 if oldest == 0 else int((_clock - oldest) * 0.35)
	var choices := pool.filter(func(cue: String) -> bool: return age.call(cue) <= oldest + window)
	return choices[_rng.randi_range(0, choices.size() - 1)]
