extends Control

# A cloaked traveller waiting on the street. Feet stay on the same ground line on resize.
func _draw() -> void:
	var unit := minf(size.x / 600.0, size.y / 460.0)
	if unit <= 0.0:
		return
	draw_set_transform(Vector2(size.x * 0.52, size.y * 0.82), 0, Vector2.ONE * unit)
	var shadow := PackedVector2Array()
	for i in 48:
		shadow.append(Vector2.from_angle(TAU * i / 48) * Vector2(74, 10))
	draw_colored_polygon(shadow, Color("#21191688"))
	var cloak := PackedVector2Array([
		Vector2(-51,-3), Vector2(-41,-54), Vector2(-39,-98), Vector2(-26,-121),
		Vector2(-29,-139), Vector2(-23,-161), Vector2(-8,-179), Vector2(9,-181),
		Vector2(27,-164), Vector2(31,-145), Vector2(27,-131), Vector2(43,-117),
		Vector2(54,-82), Vector2(49,-67), Vector2(58,-13), Vector2(44,-17),
		Vector2(34,-6), Vector2(30,1), Vector2(13,1), Vector2(10,-8),
		Vector2(-11,-8), Vector2(-16,1), Vector2(-35,1), Vector2(-36,-6)])
	draw_colored_polygon(cloak, Color("#171518"))
	draw_colored_polygon(PackedVector2Array([Vector2(-23,-137), Vector2(-13,-156),
			Vector2(6,-165), Vector2(21,-154), Vector2(22,-141), Vector2(10,-128),
			Vector2(-6,-126)]), Color("#09090b"))
	draw_polyline(PackedVector2Array([Vector2(-25,-123), Vector2(-7,-115),
			Vector2(17,-122), Vector2(27,-131)]), Color("#3a3031"), 2, true)
	draw_polyline(PackedVector2Array([Vector2(-31,-15), Vector2(-21,-40),
			Vector2(-11,-94)]), Color("#2d272a"), 2, true)
