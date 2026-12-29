extends CanvasLayer
## Ash thrown in the commander's face: the edges of the screen close in for a moment.

const ASH := Color(0.17, 0.13, 0.12)


static func throw(parent: Node, seconds: float) -> void:
	var old := parent.get_node_or_null(^"AshBlind")
	if old != null:
		old.free()
	var layer: CanvasLayer = new()
	layer.name = "AshBlind"
	layer.layer = 5
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.22, 0.55, 1.0])
	gradient.colors = PackedColorArray([Color(ASH, 0.0), Color(ASH, 0.1), Color(ASH, 0.88), Color(ASH, 0.97)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 256
	texture.height = 256
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.modulate.a = 0.0
	layer.add_child(rect)
	parent.add_child(layer)
	var tween := layer.create_tween()
	tween.tween_property(rect, "modulate:a", 1.0, 0.12)
	tween.tween_interval(maxf(0.0, seconds - 0.72))
	tween.tween_property(rect, "modulate:a", 0.0, 0.6)
	tween.tween_callback(layer.queue_free)
