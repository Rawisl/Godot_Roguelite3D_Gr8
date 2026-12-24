extends Resource
## Everything a campaign boss wears over its body: our own meshes, all painted from one picture
## (<look>_parts.png). Written by tools/boss_looks/bake_boss_looks.gd, read by boss_looks.gd.

## What is fixed to a bone, one mesh each, in that bone's space.
@export var bones: Array[StringName] = []
@export var meshes: Array[Mesh] = []
## How many of those, the last ones, come off in a fight (the Gatebreaker's stakes).
@export var loose := 0
## Cloth: the bone it hangs from, where in that bone's space, its mesh, and how far it swings.
@export var cloth_bones: Array[StringName] = []
@export var cloth_at: Array[Transform3D] = []
@export var cloth_meshes: Array[Mesh] = []
@export var cloth_give: PackedFloat32Array = PackedFloat32Array()
## What it holds, in the space of the hand's slot, and one piece to throw about: of the gate when it
## breaks, or a stake as it stands in the field.
@export var weapon: Mesh
@export var weapon_piece: Mesh
## How a staff stands against the chest, for one that is held upright rather than along the hand.
@export var weapon_turn := Basis()
## What floats beside it, in the model's space.
@export var prop: Mesh
@export var prop_at: Vector3
## Where a flame burns on the weapon.
@export var flame_at: Vector3
## The body with parts of it taken off; null keeps the model's own.
@export var body: ArrayMesh
## A jointed tail: its skinned mesh, the bone it grows from and its place there, and each joint's
## length and lean at rest.
@export var tail: ArrayMesh
@export var tail_bone: StringName
@export var tail_at: Transform3D
@export var tail_lengths: PackedFloat32Array = PackedFloat32Array()
@export var tail_angles: PackedFloat32Array = PackedFloat32Array()
