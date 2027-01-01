class_name CoopMaps
extends RefCounted
## The maps a co-op room can be opened on: the campaign's, each by the id of its mode. The run is main.tscn on the
## first map and run_base.tscn dressed for the map on the others, before it enters the tree, on the server and on every
## player's machine alike.

const RUN_SCENE := "res://main.tscn"
## main.tscn without the arena.
const RUN_BASE := "res://run_base.tscn"
## In story order.
const ALL: Array[StringName] = [GameModeData.CAMPAIGN, GameModeData.CAVE, GameModeData.INFERNO, GameModeData.DARK_POINT]
## The scripts that lay their level under run_base.tscn, loaded only for their own map.
const CAVE_GAME := "res://levels/cave/cave_game.gd"
const INFERNO_GAME := "res://levels/inferno/inferno_game.gd"
const DARK_POINT_GAME := "res://levels/dark_point/dark_point_game.gd"
## What those scripts bring along: the level, then the folders of its units.
const LEVEL_PARTS: Dictionary[StringName, Array] = {
	GameModeData.CAVE: ["res://levels/cave/cave_level.tscn", "res://levels/cave/enemies/units/", CAVE_GAME],
	GameModeData.INFERNO: ["res://levels/inferno/inferno_level.tscn", "res://levels/inferno/enemies/units/", "res://levels/inferno/bosses/units/",
		"res://levels/inferno/bosses/dragon_boss.tscn", INFERNO_GAME],
	GameModeData.DARK_POINT: ["res://levels/dark_point/dark_point_level.tscn", "res://entities/enemy/demon/", DARK_POINT_GAME],
}


## An id off the wire or the command line; anything unknown is the first map.
static func clean(map: StringName) -> StringName:
	return map if map in ALL else ALL[0]


static func name_of(map: StringName) -> String:
	return TranslationServer.translate(GameModeData.load_mode(clean(map)).name_key)


## What the map looks like, for the page of a room.
static func picture_of(map: StringName) -> Texture2D:
	return load("res://art/ui/maps/%s.jpg" % clean(map)) as Texture2D


## The files a run of that map is made of, small ones first, for CoopLoader. Loading all of them loads the run.
static func parts_of(map: StringName) -> Array[String]:
	var parts: Array[String] = []
	_add_scene(RUN_BASE, parts)
	if not LEVEL_PARTS.has(clean(map)):
		_add_scene(RUN_SCENE, parts)
	for part: String in LEVEL_PARTS.get(clean(map), []):
		if part.ends_with("/"):
			_add_folder(part, parts)
		elif part.ends_with(".tscn"):
			_add_scene(part, parts)
		else:
			parts.append(part)
	return parts


## A scene behind the scenes and files it is put together from, two steps deep.
static func _add_scene(scene: String, parts: Array[String], depth := 1) -> void:
	for line in ResourceLoader.get_dependencies(scene):
		# "uid::type::path", or the path alone.
		var part := line.get_slice("::", line.get_slice_count("::") - 1)
		if not part.begins_with("res://") or part in parts:
			continue
		if depth > 0 and part.ends_with(".tscn"):
			_add_scene(part, parts, depth - 1)
		else:
			parts.append(part)
	parts.append(scene)


static func _add_folder(folder: String, parts: Array[String]) -> void:
	for file in ResourceLoader.list_directory(folder):
		if file.ends_with("/"):
			_add_folder(folder + file, parts)
		elif file.ends_with(".tscn"):
			parts.append(folder + file)


## A run of that map, not in the tree yet.
static func build_run(map: StringName) -> Node:
	var run := (load(RUN_BASE if LEVEL_PARTS.has(map) else RUN_SCENE) as PackedScene).instantiate()
	match map:
		GameModeData.CAVE:
			(load(CAVE_GAME) as GDScript).call(&"dress_run", run)
		GameModeData.INFERNO:
			(load(INFERNO_GAME) as GDScript).call(&"dress_run", run)
		GameModeData.DARK_POINT:
			(load(DARK_POINT_GAME) as GDScript).call(&"lay_level", run)
	return run


## What a map adds to the HUD of a player, once the run is in the tree.
static func dress_hud(run: Node, map: StringName) -> void:
	if map == GameModeData.DARK_POINT:
		(load(DARK_POINT_GAME) as GDScript).call(&"dress_hud", run)
