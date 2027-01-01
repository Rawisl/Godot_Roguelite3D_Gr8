@tool
extends RefCounted
## Which file of the game goes into which web pack, worked out from what refers to what. A map's own files are those only
## its scenes lead to; what a second map leads to as well goes in the shared pack, and what the menu leads to in the main one.
## A path a script puts together as it runs cannot be read off it: _link_folder takes in all it may mean, and a picture,
## sound or model is left out only when its name stands in no other file. tests/test_web_packs_runner checks the result.

const LevelPacks := preload("res://systems/run/level_pack_list.gd")

const TEXT := ["tscn", "tres", "gdshader", "gdshaderinc", "dialogue", "json", "cfg", "txt"]
## Models and binary resources: the engine knows what they need.
const BINARY := ["scn", "res", "glb", "gltf", "fbx", "blend", "obj", "material", "mesh"]
## Files that name others only to go through them (the warm-up lists), never because they need them.
const LISTS: Array[String] = ["res://art/warmup/shader_warmup_list.gd", "res://art/warmup/web_shader_warmup.tres", "res://art/warmup/dark_point_warmup.tres"]
## Files that name others without opening them: the credits.
const SILENT: Array[String] = ["res://art/credits/game_credits.gd"]
## Folder of the co-op run's scripts, which name files of every map but open only those of the map the room plays, once
## its packs are here (CoopLoader). Of what they open, only what lies in the folders below is their own.
const COOP := "res://systems/coop/"
const COOP_OWN: Array[String] = ["res://levels/coop/", "res://art/ui/maps/"]
const HEAVY := ["png", "jpg", "jpeg", "webp", "svg", "exr", "hdr", "wav", "ogg", "mp3", "ttf", "otf", "glb", "gltf", "fbx"]

## How one file refers to another. NEEDS: it is not whole without it (a preload, a part of a scene). TYPED: a script names a
## class only as a type, so that script is read but none of its code runs. OPENS: a path opened, or not, as the code runs.
enum { TYPED = 1, OPENS = 2, NEEDS = 3 }

## Every file that ships -> true.
var files: Dictionary[String, bool] = {}
## File -> the files it refers to, each with how: NEEDS, TYPED or OPENS.
var links: Dictionary[String, Dictionary] = {}
## Map -> its own files.
var own: Dictionary[StringName, PackedStringArray] = {}

## Files of the main pack.
var main := {}
## Files nothing is seen to lead to.
var loose := PackedStringArray()
## Folders a script builds paths from with no name known for them: all they hold counts as used.
var wide := PackedStringArray()

## Pictures, sounds and models that nothing in the game names, and files no pack could make whole: left out.
var unused := PackedStringArray()

var _gates: Dictionary[String, bool] = {}
var _classes: Dictionary[String, String] = {}
var _by_name: Dictionary[String, PackedStringArray] = {}
var _literal := RegEx.create_from_string("\"((?:[^\"\\\\\\n]|\\\\.)*)\"")
var _word := RegEx.create_from_string("\\b[A-Z]\\w+")
## After the name of a class: a call of its code or an object of it; a constant, an enum or a static value is neither.
var _runs := RegEx.create_from_string("\\G\\.(?:[a-z_]\\w*\\(|[A-Z]\\w*\\.new\\b)")
var _constant := RegEx.create_from_string("\\G\\.([A-Z][A-Z0-9_]*)\\b")
var _constant_line := RegEx.create_from_string("^const (\\w+)")
var _path := RegEx.create_from_string("(?:res|uid)://[^\"\\n]*")
var _format := RegEx.create_from_string("%[-+0-9.]*[sdv]")
## Script -> the folders and patterns it builds paths from.
var _folders := {}
## File -> the scripts that build paths from its folder.
var _mentions := {}
## Script -> constant -> the strings in it.
var _constants := {}
## Script -> [script, constant] pairs it reads from another one: the paths in them are as good as its own.
var _borrowed := {}
## String with a folder in it -> the scripts that hold it.
var _named_in := {}
## Script -> the other strings in it.
var _names := {}
var _texts := PackedStringArray()


## shipped: every file of the project that the export holds, by its path in the project.
func _init(shipped: PackedStringArray) -> void:
	for path in shipped:
		files[path] = true
	_read_links()
	for map in LevelPacks.MAPS:
		for gate: String in LevelPacks.MAPS[map]:
			_gates[gate] = true
	for gate in LevelPacks.IN_RUN:
		_gates[gate] = true
	# File -> the maps that lead to it.
	var maps_of: Dictionary[String, Array] = {}
	for map in LevelPacks.MAPS:
		for path: String in _reach(LevelPacks.MAPS[map]):
			(maps_of.get_or_add(path, []) as Array).append(map)
	for path: String in _reach(LevelPacks.IN_RUN):
		maps_of[path] = LevelPacks.MAPS.keys()
	main = _reach(starts())
	_place_loose(maps_of)
	own[LevelPacks.SHARED] = PackedStringArray()
	for map in LevelPacks.MAPS:
		own[map] = PackedStringArray()
	for path in maps_of:
		if not main.has(path):
			own[maps_of[path][0] if maps_of[path].size() == 1 else LevelPacks.SHARED].append(path)


func _read_links() -> void:
	for info in ProjectSettings.get_global_class_list():
		_classes[info["class"]] = info["path"]
	for path in files:
		if path.get_extension() in HEAVY or path.get_extension() in BINARY:
			_add_to(_by_name, path.get_file(), path)
	for pack in LevelPacks.FOLDERS:
		own[pack] = PackedStringArray()
	for path in files:
		for pack in LevelPacks.FOLDERS:
			if path.begins_with(LevelPacks.FOLDERS[pack]):
				own[pack].append(path)
				_gates[path] = true
		links[path] = _links_of(path)
	for path in _borrowed:
		for from: Array in _borrowed[path]:
			for text: String in (_constants.get(from[0], {}) as Dictionary).get(from[1], []):
				if text.contains("://"):
					_add_path(text, OPENS, links[path])
				else:
					(_names.get_or_add(path, {}) as Dictionary)[text] = true
	_link_built_paths()
	for path in links:
		for needed: String in links[path].keys():
			if links[path][needed] == OPENS and not _is_its_own(path, needed):
				links[path].erase(needed)


## Whether what this script opens comes with it.
static func _is_its_own(script: String, path: String) -> bool:
	return not script.begins_with(COOP) or COOP_OWN.any(func(folder: String) -> bool: return path.begins_with(folder))


## Finds a place for the files nothing is seen to lead to.
func _place_loose(maps_of: Dictionary[String, Array]) -> void:
	for path in files:
		if not main.has(path) and not maps_of.has(path) and not _in_folder(path):
			loose.append(path)
	# What nothing names goes with the script that builds paths from its folder, whatever name it puts there.
	for path in loose:
		for script: String in _mentions.get(path, {}):
			var with := _reach(PackedStringArray([path]))
			if main.get(script, false):
				main.merge(with)
			else:
				for file: String in with:
					for map in maps_of.get(script, []):
						if not map in maps_of.get_or_add(file, []):
							maps_of[file].append(map)
	# Left by itself: together with all it needs, in the pack of the one map whose files it needs or else in the shared
	# one. Out goes what no pack has all of, and any picture, sound or model whose name stands nowhere.
	var heavy := func(path: String) -> bool: return path.get_extension().to_lower() in HEAVY
	for path: String in Array(loose).filter(func(path: String) -> bool: return not heavy.call(path)) + Array(loose).filter(heavy):
		if main.has(path) or maps_of.has(path) or (heavy.call(path) and not _is_mentioned(path)):
			continue
		var with := _reach(PackedStringArray([path])).keys().filter(func(file: String) -> bool: return not main.has(file))
		if with.size() == 1 and not heavy.call(path):
			main[path] = false
			continue
		var maps := {}
		for file: String in with:
			if maps_of.get(file, []).size() == 1:
				maps[maps_of[file][0]] = true
		if maps.size() > 1:
			continue
		for file: String in with:
			if not maps_of.has(file):
				maps_of[file] = maps.keys() if not maps.is_empty() else LevelPacks.MAPS.keys()
	for path in loose:
		if not main.has(path) and not maps_of.has(path):
			unused.append(path)


func _in_folder(path: String) -> bool:
	return LevelPacks.FOLDERS.values().any(func(folder: String) -> bool: return path.begins_with(folder))


## Whether the name of a file stands in anything else that ships, even where nothing is seen to open it.
func _is_mentioned(path: String) -> bool:
	if _texts.is_empty():
		for file in files:
			var kind := file.get_extension().to_lower()
			if (kind == "gd" or kind in TEXT) and not file.begins_with("res://addons/") and not file in SILENT:
				_texts.append(FileAccess.get_file_as_string(file))
	var stem := path.get_file().get_slice(".", 0)
	return Array(_texts).any(func(text: String) -> bool: return text.contains(stem))


## Where the game starts without a map: every file the project settings name, its first scene and the autoloads among them.
func starts() -> PackedStringArray:
	var found := PackedStringArray()
	for setting in ProjectSettings.get_property_list():
		var value: Variant = ProjectSettings.get_setting(setting.name) if String(setting.name).contains("/") else null
		for text: Variant in value if value is PackedStringArray else [value]:
			if text is String and text.contains("://"):
				var path := _full(text.trim_prefix("*"))
				if files.has(path):
					found.append(path)
	return found


## Files that cannot be whole where they are, as "file needs other": what a file needs has to lie in its own pack, in the
## main one or, for a map's, in the one the maps share.
func broken() -> PackedStringArray:
	var pack_by_file := {}
	for pack in own:
		for path in own[pack]:
			pack_by_file[path] = pack
	for path in unused:
		pack_by_file[path] = &"unused"
	var found := PackedStringArray()
	for path in files:
		var pack: StringName = pack_by_file.get(path, &"")
		if pack == &"unused":
			continue
		for needed: String in links[path]:
			if links[path][needed] == OPENS or not files.has(needed):
				continue
			var there: StringName = pack_by_file.get(needed, &"")
			if there != &"" and there != pack and not (there == LevelPacks.SHARED and pack in LevelPacks.MAPS):
				found.append("%s (%s) needs %s (%s)" % [path, pack, needed, there])
	return found


## Everything the files of `from` lead to, them included, without going through a gate of the maps. A file only read
## (value false) brings what it needs but opens nothing: its code never runs there.
func _reach(from: PackedStringArray, before := {}) -> Dictionary:
	var seen := {}
	var left: Array = []
	for start in from:
		left.append([start, true, ""])
	var next := 0
	while next < left.size():
		var path: String = left[next][0]
		var runs: bool = left[next][1]
		var come_from: String = left[next][2]
		next += 1
		if not files.has(path) or seen.get(path, false) or (seen.has(path) and not runs) or (_gates.has(path) and not path in from):
			continue
		before[path] = come_from
		seen[path] = runs
		for needed: String in links[path]:
			var how: int = links[path][needed]
			if runs or how != OPENS:
				left.append([needed, runs and how != TYPED, path])
	return seen


## The way from the files of `from` to path, for the report of a leak; empty when there is none.
func why(path: String, from := starts()) -> PackedStringArray:
	var before := {}
	var seen := _reach(from, before)
	var way := PackedStringArray()
	while before.has(path) and way.size() < 40:
		way.append(path + ("" if seen[path] else " (only read)"))
		path = before[path]
	way.reverse()
	return way


func _links_of(path: String) -> Dictionary:
	var found := {}
	var kind := path.get_extension().to_lower()
	if kind == "gd":
		_read_script(path, found)
	elif kind in TEXT:
		for line in FileAccess.get_file_as_string(path).split("\n"):
			var how := NEEDS if line.begins_with("[ext_resource") or line.begins_with("#include") else OPENS
			for hit in _path.search_all(line):
				# A resource is named by its uid and its path: one of the two may be out of date.
				_add_path(hit.get_string(), how, found)
	elif kind in BINARY:
		for needed in ResourceLoader.get_dependencies(path):
			_add_path(needed.get_slice("::", 2) if needed.contains("::") else needed, NEEDS, found)
	found.erase(path)
	if path in LISTS:
		for needed: String in found.keys():
			if found[needed] == OPENS:
				found.erase(needed)
		_folders.erase(path)
		_names.erase(path)
	return found


func _read_script(path: String, found: Dictionary) -> void:
	var constant := ""
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var start := line.strip_edges()
		if start.begins_with("#"):
			continue
		if not line.begins_with("\t") and not start.is_empty() and not start[0] in ")]}":
			var named := _constant_line.search(line)
			constant = named.get_string(1) if named != null else ""
		var now := start.begins_with("extends ") or start.begins_with("static var ")
		var words := line
		for hit in _literal.search_all(line):
			var text := hit.get_string(1)
			words = words.replace(hit.get_string(), "\"\"")
			if not constant.is_empty():
				((_constants.get_or_add(path, {}) as Dictionary).get_or_add(constant, []) as Array).append(text)
			if text.contains("://"):
				_add_path(text, NEEDS if now or line.substr(0, hit.get_start()).ends_with("preload(") else OPENS, found)
				if text.begins_with("res://") and text.get_slice("%", 0).count("/") > 3 and (text.ends_with("/") or text.contains("%")):
					(_folders.get_or_add(path, []) as Array).append(text)
			elif not text.is_empty():
				(_names.get_or_add(path, {}) as Dictionary)[text] = true
				if text.contains("/"):
					(_named_in.get_or_add(text, []) as Array).append(path)
				for named in _by_name.get(text.get_file(), PackedStringArray()):
					_note(found, named, OPENS)
		words = words.get_slice("#", 0)
		for hit in _word.search_all(words):
			if _classes.has(hit.get_string()):
				_note(found, _classes[hit.get_string()], NEEDS if now or _runs.search(words, hit.get_end()) != null else TYPED)
				var part := _constant.search(words, hit.get_end())
				if part != null:
					(_borrowed.get_or_add(path, {}) as Dictionary)[[_classes[hit.get_string()], part.get_string(1)]] = true


## The path as it stands in a file.
func _add_path(text: String, how: int, found: Dictionary) -> void:
	var path := _full(text).get_slice("::", 0)
	if files.has(path):
		_note(found, path, how)


static func _note(found: Dictionary, path: String, how: int) -> void:
	# A type also opened as the code runs is used in full.
	found[path] = NEEDS if found.has(path) and found[path] != how else how


## The paths a script builds from a folder or a pattern and a name: the names stand in it or in the files that use it.
## With none of them known there, everything the folder or the pattern takes in counts.
func _link_built_paths() -> void:
	var users: Dictionary[String, PackedStringArray] = {}
	for path in links:
		for needed in links[path]:
			if _folders.has(needed):
				_add_to(users, needed, path)
	for script in _folders:
		var namers := users.get(script, PackedStringArray())
		namers.append(script)
		for folder: String in _folders[script]:
			_link_folder(script, folder, namers)


func _link_folder(script: String, folder: String, namers: PackedStringArray) -> void:
	if not _is_its_own(script, folder):
		return
	var pattern := _format.sub(folder, "*", true)
	if folder.ends_with("/"):
		pattern += "*"
	var before := folder.get_slice("%", 0).get_base_dir() + "/"
	var taken := PackedStringArray()
	for file in files:
		if file.begins_with(before) and file.match(pattern):
			taken.append(file)
	for file in taken:
		if file.get_base_dir() + "/" == before:
			(_mentions.get_or_add(file, {}) as Dictionary)[script] = true
	var named := false
	for namer in namers:
		var names: Dictionary = _names.get(namer, {})
		var patterns := PackedStringArray()
		for name: String in names:
			if name.contains("%") and _format.sub(name, "", true).get_basename().length() >= 3:
				patterns.append(_format.sub(name, "*", true))
		for file in taken:
			var rest := file.trim_prefix(before)
			var stem := rest.get_base_dir().path_join(rest.get_file().get_slice(".", 0))
			var fits := names.has(rest) or names.has(stem) or names.has(file.get_file()) or names.has(stem.get_file())
			if not fits and folder.contains("%"):
				# What stands for the blank alone.
				var blank := folder.substr(folder.find("%"))
				blank = _format.sub(blank, "", false)
				fits = names.has(rest.trim_suffix(blank))
			if not fits:
				for made in patterns:
					fits = fits or rest.match(made) or rest.match(made + ".*") or rest.match("*/" + made)
			if fits:
				named = true
				_link(namer, file)
	# A name with its folder is as good as a path, whichever script holds it.
	for file in taken:
		var rest := file.trim_prefix(before)
		if rest.contains("/"):
			for name in [rest, rest.get_base_dir().path_join(rest.get_file().get_slice(".", 0))]:
				for namer: String in _named_in.get(name, []):
					named = true
					_link(namer, file)
	if not named:
		wide.append("%s: %s" % [script, folder])
		for file in taken:
			_link(script, file)


func _link(from: String, to: String) -> void:
	if from != to:
		_note(links[from], to, OPENS)


static func _full(path: String) -> String:
	if path.begins_with("uid://"):
		var id := ResourceUID.text_to_id(path)
		return ResourceUID.get_id_path(id) if ResourceUID.has_id(id) else ""
	return path


static func _add_to(table: Dictionary[String, PackedStringArray], key: String, path: String) -> void:
	var held: PackedStringArray = table.get(key, PackedStringArray())
	held.append(path)
	table[key] = held
