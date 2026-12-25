class_name SkillRound
extends SkillCell
## A round skill slot of the HUD: the whole icon, whose own rim is the outline, a dark wedge with the seconds left while cooling down and the key in a small round badge
## at the top left, with the level dots on the bottom of the rim. Only the disc takes the mouse.
## A skill with a plain icon shows it in the Icon rect with the ring of its tier (TierRing) instead of
## drawing its own rim.

@export var back_color := Color(0.2471, 0.2039, 0.1725, 0.96)
## Space between the disc's edge and the dark fill behind the icon, so the fill never peeks past the rim.
@export var back_inset := 2.0
## Brightness the cell flashes to when a cooldown ends.
@export var flash_modulate := Color(2.2, 2.2, 2.2)
@export var flash_time := 0.3
## Seconds from which the countdown shows whole numbers; below it shows one decimal.
@export var whole_seconds_from := 3.0

var _tint := Color.WHITE
var _was_cooling := false
var _flash: Tween

## Whole seconds while the wait is long, tenths once it is short.
static func format_seconds(left: float, whole_from: float = 3.0) -> String:
	if left > whole_from:
		return str(ceili(left))
	return "%.1f" % (ceili(left * 10.0 - 0.001) / 10.0)

static func circle_points(area: Vector2, inset: float = 0.0, count: int = 64) -> PackedVector2Array:
	var points := PackedVector2Array()
	var radius := minf(area.x, area.y) * 0.5 - inset
	for i in count:
		points.append(area * 0.5 + Vector2.from_angle(TAU * i / count) * radius)
	return points

static func is_in_circle(point: Vector2, area: Vector2) -> bool:
	return point.distance_to(area * 0.5) <= minf(area.x, area.y) * 0.5

func _ready() -> void:
	super()
	_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.self_modulate = Color.WHITE
	_show()

func clear_cooldown() -> void:
	super()
	_was_cooling = false

## The Icon rect draws only a plain icon with its ring; any other icon is drawn by _draw as before.
func _uses_ring() -> bool:
	return skill != null and skill.icon_plain != null

func _has_point(point: Vector2) -> bool:
	return is_in_circle(point, size)

func _process(delta: float) -> void:
	super(delta)
	var left := cooldown_left() if skill != null and show_cooldown else 0.0
	if left > 0.0:
		_cooldown.text = format_seconds(left, whole_seconds_from)
	elif _was_cooling and skill != null:
		_flash_cell()
	_was_cooling = left > 0.0
	_apply_tint()

func _show() -> void:
	super()
	if _icon != null:
		_icon.visible = _uses_ring()
	_apply_tint()
	queue_redraw()

func _apply_tint() -> void:
	var cooling := cooldown_left() > 0.0 and not has_spare_charge()
	var tint := cooldown_icon_modulate if cooling else Color.WHITE
	if locked:
		tint *= locked_modulate
	# The Icon rect sits in Body, which already greys a locked slot.
	if _icon != null and _uses_ring():
		_icon.modulate = cooldown_icon_modulate if cooling else Color.WHITE
	if tint != _tint:
		_tint = tint
		queue_redraw()

func _flash_cell() -> void:
	if _flash != null:
		_flash.kill()
	modulate = flash_modulate
	_flash = create_tween().set_ignore_time_scale()
	_flash.tween_property(self, "modulate", Color.WHITE, flash_time)

func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5
	if skill == null:
		draw_colored_polygon(circle_points(size), empty_color)
		_draw_dashes(center, radius - dash_width * 0.5)
		return
	draw_colored_polygon(circle_points(size, back_inset), back_color)
	if skill.icon != null and not _uses_ring():
		draw_texture_rect(skill.icon, Rect2(Vector2.ZERO, size), false, _tint)

## The dashed rim as one mesh with soft edges. Drawn as an arc for each dash it took 67 draw calls a slot, 201 for the
## three empty slots a run starts with: more than the arena behind them.
func _draw_dashes(center: Vector2, radius: float) -> void:
	const CUTS := 4
	const SOFT := 1.0
	var dashes := maxi(roundi(TAU * radius / (dash_length * 2.0)), 1)
	var step := TAU / dashes
	var clear := Color(dash_color, 0.0)
	var rows := [[-dash_width * 0.5 - SOFT, clear], [-dash_width * 0.5, dash_color], [dash_width * 0.5, dash_color], [dash_width * 0.5 + SOFT, clear]]
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i in dashes:
		for cut in CUTS + 1:
			var way := Vector2.from_angle(step * (i + 0.5 * cut / CUTS))
			var first := points.size()
			for row: Array in rows:
				points.append(center + way * (radius + row[0]))
				colors.append(row[1])
			if cut == 0:
				continue
			for r in rows.size() - 1:
				var a := first - rows.size() + r
				indices.append_array([a, a + 1, first + r, a + 1, first + r + 1, first + r])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, colors)
