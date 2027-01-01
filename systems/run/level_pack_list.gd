extends RefCounted
## What each web pack holds, for the export that makes them (addons/web_pck_split) and the game that fetches them
## (LevelPacks). Only names, so the export can read it without the game.

## The file in the main pack that lists the others.
const LIST := "res://web_packs.json"
## What two maps or more need, and no screen outside a run.
const SHARED := &"run"
const CLIPS := &"clips"
## Map (RunLoader.map_of) -> the files a run opens on it. What only they lead to makes the pack of the map, so a new map
## needs a line here and nothing else.
const MAPS: Dictionary[StringName, Array] = {
	&"arena": ["res://main.tscn", "res://levels/tutorial/tutorial_run.tscn", "res://levels/training/training_room.tscn",
			"res://levels/arena/comic/arena_intro.tscn", "res://levels/arena/arena_units.gd"],
	&"cave": ["res://levels/cave/cave_game.tscn", "res://levels/cave/comic/cave_intro.tscn"],
	&"inferno": ["res://levels/inferno/inferno_game.tscn", "res://levels/inferno/comic/inferno_intro.tscn"],
	# The only map whose win has a film, which is built on winning_outro.tscn.
	&"dark_point": ["res://levels/dark_point/dark_point_game.tscn", "res://levels/dark_point/comic/dark_point_intro.tscn",
			"res://ui/screens/winning_outro.tscn"],
}
## Files that the menu's code names but opens only in a run or after one, and the co-op rooms, which are built on the run.
const IN_RUN: Array[String] = [
	"res://levels/coop/coop_game.tscn", "res://levels/coop/coop_server.tscn",
	"res://ui/screens/defeat_outro.gd", "res://ui/screens/run_outro.tscn",
	"res://audio/music/Morning.ogg", "res://audio/music/Crusade - Heavy Industry.ogg", "res://audio/music/Killers.ogg",
	"res://audio/music/Silver Blue Light.ogg",
]
## Pack -> the folder it holds, whatever leads there. Who opens a file of it has to do without until it is there.
const FOLDERS: Dictionary[StringName, String] = {
	CLIPS: "res://contents/assets/encyclopedia/clips/",
}
