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
