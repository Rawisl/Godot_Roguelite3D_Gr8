class_name CoopMaps
extends RefCounted
## The maps a co-op room can be opened on: the campaign's, each by the id of its mode. The run is main.tscn dressed
## for the map before it enters the tree, on the server and on every player's machine alike.

const RUN_SCENE := "res://main.tscn"
## In story order.
const ALL: Array[StringName] = [GameModeData.CAMPAIGN, GameModeData.CAVE, GameModeData.DARK_POINT]
## The scripts that swap the arena under main.tscn, loaded only for their own map.
const CAVE_GAME := "res://levels/cave/cave_game.gd"
const DARK_POINT_GAME := "res://levels/dark_point/dark_point_game.gd"


## An id off the wire or the command line; anything unknown is the first map.
static func clean(map: StringName) -> StringName:
	return map if map in ALL else ALL[0]


static func name_of(map: StringName) -> String:
	return TranslationServer.translate(GameModeData.load_mode(clean(map)).name_key)


## What the map looks like, for the page of a room.
static func picture_of(map: StringName) -> Texture2D:
	return load("res://art/ui/maps/%s.jpg" % clean(map)) as Texture2D


## A run of that map, not in the tree yet.
static func build_run(map: StringName) -> Node:
	var run := (load(RUN_SCENE) as PackedScene).instantiate()
	match map:
		GameModeData.CAVE:
			(load(CAVE_GAME) as GDScript).call(&"dress_run", run)
		GameModeData.DARK_POINT:
			(load(DARK_POINT_GAME) as GDScript).call(&"lay_level", run)
	return run


## What a map adds to the HUD of a player, once the run is in the tree.
static func dress_hud(run: Node, map: StringName) -> void:
	if map == GameModeData.DARK_POINT:
		(load(DARK_POINT_GAME) as GDScript).call(&"dress_hud", run)
