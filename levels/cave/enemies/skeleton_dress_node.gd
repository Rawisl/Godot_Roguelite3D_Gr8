extends Node3D
## Sits beside a skeleton model under an enemy's Model node and dresses it as a cave variant. After
## the model in the tree, so the model has set itself up first.

const Dress := preload("res://levels/cave/enemies/skeleton_dress.gd")

@export var look: StringName = &""


func _ready() -> void:
	for sibling in get_parent().get_children():
		if sibling != self and sibling is Node3D:
			Dress.apply(sibling as Node3D, look)
			return
