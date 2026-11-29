class_name ShaderWarmupList
extends Resource
## What ShaderWarmup draws once at the menu, so the browser compiles those shaders before a run
## needs them. Folders are searched with their subfolders.

## Scenes whose meshes and materials are drawn, as they are set up in the scene.
@export var scenes: PackedStringArray = []
@export var scene_folders: PackedStringArray = []
## Spatial shaders and material files drawn on a plain quad. This covers effects that build their
## materials in code, which no scene holds.
@export var shader_folders: PackedStringArray = []
