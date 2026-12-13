@tool
class_name ShaderWarmupList
extends Resource
## What ShaderWarmup draws once behind the first run's white screen, so the browser compiles
## those shaders before the run needs them. Folders are searched with their subfolders.
## A tool script so the editor and the export keep the lists: as a plain script its instance is a
## placeholder there and the lists were saved and exported empty.

## Scenes whose meshes and materials are drawn, as they are set up in the scene.
@export var scenes: PackedStringArray = []
@export var scene_folders: PackedStringArray = []
## Spatial shaders and material files drawn on a plain quad. This covers effects that build their
## materials in code, which no scene holds.
@export var shader_folders: PackedStringArray = []
@export var shader_files: PackedStringArray = []
## UI scenes built and drawn once under the fade, so their nodes, fonts and art are ready before
## the run first opens them. A root with warm_up() has it called after it enters the tree.
@export var ui_scenes: PackedStringArray = []
## Folders RunPreload loads in full from boot on, besides the ones above.
@export var preload_folders: PackedStringArray = []
## Beginnings of paths left out of every folder above: what only a new player sees once warms itself up.
@export var skipped_paths: PackedStringArray = []
## Scripts of nodes that build their meshes and materials in _ready() with nothing else: the
## warm-up makes one out of the tree, runs _ready() and draws what it built.
@export var code_built_scripts: PackedStringArray = []


func skips(path: String) -> bool:
	for start in skipped_paths:
		if path.begins_with(start):
			return true
	return false
