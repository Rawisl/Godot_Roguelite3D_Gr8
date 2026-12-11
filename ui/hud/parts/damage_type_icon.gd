extends Control
## Draw at a fixed design size so the boss and tower panels share the same symbols.
@export var damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL:
	set(value):
		if damage_type == value:
			return
		damage_type = value
		queue_redraw()
## Ringed: the boss resists this type (it takes less of it, never none).
@export var resisted := false

func _draw() -> void:
	var scale_factor := minf(size.x, size.y) / 24.0
	draw_set_transform(size * 0.5, 0.0, Vector2.ONE * scale_factor)
	match damage_type:
		Enums.DamageType.PHYSICAL:
			draw_colored_polygon(PackedVector2Array([Vector2(-8, 8), Vector2(-3, -1), Vector2(8, -9), Vector2(4, 0)]), Color.SILVER)
		Enums.DamageType.MAGIC:
			draw_colored_polygon(PackedVector2Array([Vector2(-9,8), Vector2(2,-6), Vector2(7,-1)]), Color.SKY_BLUE)
			draw_colored_polygon(PackedVector2Array([Vector2(4,-10),Vector2(6,-6),Vector2(10,-5),Vector2(6,-3),Vector2(4,1),Vector2(2,-3),Vector2(-2,-5),Vector2(2,-6)]), Color.LIGHT_CYAN)
	if resisted:
		draw_arc(Vector2.ZERO, 10.5, 0, TAU, 40, Color.LIGHT_CORAL, 1.6, true)
