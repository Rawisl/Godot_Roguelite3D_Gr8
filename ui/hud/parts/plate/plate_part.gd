class_name PlatePart
extends Control
## A piece of the commander's plate (CommanderPlate). It gathers its shapes here instead of drawing them, and the plate
## lays those of all its pieces down as one draw call; what is a node in a piece (a picture, a number) lies over them.
## A piece fills in _paint() and asks to be painted again with queue_redraw(), as any control does.

signal painted

## Its shapes, in its own coordinates.
var shapes := WoodMesh.new()
## Where they lie in the piece: a shake or a swell of the shapes alone, without the nodes.
var place := Transform2D.IDENTITY


func _draw() -> void:
	shapes.clear()
	_paint(shapes)
	painted.emit()


func _paint(_mesh: WoodMesh) -> void:
	pass
