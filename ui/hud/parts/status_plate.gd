extends Control
## The plate behind the avatar, the HP bars, Gold, Mithril and the Fortress repair button, in the colours and
## cut corners of the wave number box. Drawn, so it stretches without distorting the rim.

@export var fill_color := Color8(63, 52, 44, 235)
@export var rim_color := Color8(247, 228, 191)
@export var rim_width := 4.0
## Length cut off the two right corners; the left side meets the screen edge and stays square.
@export var corner_cut := 20.0

func _draw() -> void:
	var inset := rim_width * 0.5
	var a := Vector2(inset, inset)
	var b := size - a
	var cut := corner_cut
	var points := PackedVector2Array([a, Vector2(b.x - cut, a.y), Vector2(b.x, a.y + cut),
		Vector2(b.x, b.y - cut), Vector2(b.x - cut, b.y), Vector2(a.x, b.y)])
	var mesh := WoodMesh.new(get_canvas_item())
	mesh.fill(points, fill_color)
	mesh.path(points, rim_width, rim_color, true)
	mesh.flush()
