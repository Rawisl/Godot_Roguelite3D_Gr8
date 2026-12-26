class_name TownParts
extends Resource
## The KayKit people cut into their pieces, made ready by tools/townsfolk/bake.gd: every piece is
## bound to one shared skin and painted from one atlas of the six outfit textures.

## "<kit>/<piece>" to {vertex, normal, uv, bones, weights, index}; heads also list their "eyes" and
## "hair" vertices.
@export var parts: Dictionary = {}
@export var skin: Skin
@export var atlas: Texture2D
@export var bone_names: PackedStringArray
@export var bone_parents: PackedInt32Array
@export var bone_rests: Array[Transform3D] = []
## Slot ("right", "left", "back") to the bind its gear follows and the place it sits at rest.
@export var slot_binds: Dictionary = {}
@export var slot_rests: Dictionary = {}
