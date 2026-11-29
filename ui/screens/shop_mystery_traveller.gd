extends Control

@export_group("Colours")
## Shadow on the ground under the traveller.
@export var ground_shadow := Color("#21191688")
## Traveller cloak.
@export var cloak_color := Color("#171518")
## Dark inside of the hood.
@export var hood_shadow := Color("#09090b")
## Fold line on the hood.
@export var hood_fold := Color("#3a3031")
## Fold line on the cloak.
@export var cloak_fold := Color("#2d272a")
@export_group("")

# A cloaked traveller waiting on the street. Feet stay on the same ground line on resize.
func _draw() -> void:
	var unit := minf(size.x / 600.0, size.y / 460.0)
	if unit <= 0.0:
		return
	draw_set_transform(Vector2(size.x * 0.52, size.y * 0.82), 0, Vector2.ONE * unit)
	var shadow := PackedVector2Array()
	for i in 48:
		shadow.append(Vector2.from_angle(TAU * i / 48) * Vector2(74, 10))
	draw_colored_polygon(shadow, ground_shadow)
	var cloak := PackedVector2Array([
		Vector2(-51,-3), Vector2(-41,-54), Vector2(-39,-98), Vector2(-26,-121),
		Vector2(-29,-139), Vector2(-23,-161), Vector2(-8,-179), Vector2(9,-181),
		Vector2(27,-164), Vector2(31,-145), Vector2(27,-131), Vector2(43,-117),
		Vector2(54,-82), Vector2(49,-67), Vector2(58,-13), Vector2(44,-17),
		Vector2(34,-6), Vector2(30,1), Vector2(13,1), Vector2(10,-8),
		Vector2(-11,-8), Vector2(-16,1), Vector2(-35,1), Vector2(-36,-6)])
	draw_colored_polygon(cloak, cloak_color)
	draw_colored_polygon(PackedVector2Array([Vector2(-23,-137), Vector2(-13,-156),
			Vector2(6,-165), Vector2(21,-154), Vector2(22,-141), Vector2(10,-128),
			Vector2(-6,-126)]), hood_shadow)
	draw_polyline(PackedVector2Array([Vector2(-25,-123), Vector2(-7,-115),
			Vector2(17,-122), Vector2(27,-131)]), hood_fold, 2, true)
	draw_polyline(PackedVector2Array([Vector2(-31,-15), Vector2(-21,-40),
			Vector2(-11,-94)]), cloak_fold, 2, true)
