extends "res://art/characters/knight_model.gd"
## The Knight's shield of light on the cave's jade guard. Dressed before the parent collects the
## meshes, so the mace and the shield glow too.

const Dress := preload("res://levels/cave/enemies/skeleton_dress.gd")


func _ready() -> void:
	Dress.apply(self, &"ve_ngoc")
	super()
