extends Resource
## What grows on or hangs from a cave boss: our own meshes, one per bone, in that bone's space.
## Written by tools/cave/bake_boss_growths.gd, which seats every piece on the posed model.

@export var bones: Array[StringName] = []
@export var meshes: Array[Mesh] = []
## Chains and lanterns: the bone each hangs from, its hook in the bone's space, and its mesh, which
## runs straight down from the hook in the model's own metres.
@export var hang_bones: Array[StringName] = []
@export var hang_at: PackedVector3Array = PackedVector3Array()
@export var hang_meshes: Array[Mesh] = []
