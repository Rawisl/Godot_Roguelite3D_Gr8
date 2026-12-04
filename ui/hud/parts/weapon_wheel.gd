class_name WeaponWheel
extends Control
## Radial weapon picker with the shape, colours and place of the slot wheel, open while the swap key is held. One sector per
## owned weapon, clockwise from the top: icon, name and a thin durability bar along the
## outer edge. A broken weapon is dimmed and shows the lock. Releasing over another usable weapon equips it; releasing
## elsewhere changes nothing. The game keeps running. While open it asks for the mouse cursor.

const CURSOR_FREE_GROUP := &"frees_cursor"
const LOCK_ICON := preload("res://art/icons/lock_icon.png")

## Every weapon a run can own, base sword first.
@export var weapons: Array[WeaponData] = []
## Outer radius of the wheel at its size, and the radius of the dead zone in the middle, where a
## release changes nothing. The hub names the wheel and the weapon in hand.
@export var outer_radius := 320.0
@export var inner_radius := 104.0
@export var border_color := Color("#474d5a")
## Rim of the sector under the cursor.
@export var hover_rim_color := Color("#e8c25a")
@export var border_width := 3.0
## Smallest font size a long weapon name shrinks to so it stays inside its sector.
@export var min_name_font_size := 11
@export var back_color := Color(0.11, 0.12, 0.15, 0.86)
@export var hover_color := Color(0.27, 0.22, 0.13, 0.92)
@export var locked_color := Color(0.11, 0.12, 0.15, 0.55)
@export var hub_color := Color(0.07, 0.08, 0.1, 0.92)
@export var text_color := Color(0.949, 0.9373, 0.902)
@export var text_outline_color := Color(0.1098, 0.1216, 0.149)
## The durability bar: what is left over a dim track, a thin line just inside the outer edge.
@export var bar_color := Color(0.949, 0.9373, 0.902)
@export var bar_low_color := Color(0.898, 0.282, 0.302)
@export var bar_track_color := Color(0, 0, 0, 0.55)
@export var bar_width := 5.0
@export var bar_inset := 14.0
## Share of durability left at which the bar turns to the low colour.
@export var bar_low_share := 0.3
@export var lock_size := 34.0
@export var locked_modulate := Color(0.4, 0.4, 0.4, 0.8)
@export var icon_size := 70.0
@export var font_size := 18
@export var title_font_size := 26

## Ids shown, in sector order. Filled when the wheel opens.
var ids: Array[StringName] = []
## Sector under the cursor, -1 for none.
var hovered := -1
## Where the cursor is in this control, read on release. Tests replace it.
var pointer: Callable = get_local_mouse_position

var _equipped: StringName = RunState.BASE_WEAPON

func _ready() -> void:
	hide()
	EventBus.weapon_wheel_requested.connect(_on_wheel_requested)
	EventBus.run_started.connect(close)
	EventBus.weapon_durability_changed.connect(queue_redraw.unbind(3))

func _input(event: InputEvent) -> void:
	if visible and event is InputEventMouseMotion:
		hover_at((make_input_local(event) as InputEventMouseMotion).position)

## Sector at a point of this control, -1 inside the hub or outside the ring.
func index_at(point: Vector2) -> int:
	var offset := point - size * 0.5
	var distance := offset.length()
	if ids.is_empty() or distance < inner_radius or distance > outer_radius:
		return -1
	var step := TAU / ids.size()
	return int(fposmod(offset.angle() + PI * 0.5 + step * 0.5, TAU) / step) % ids.size()

func hover_at(point: Vector2) -> void:
	var index := index_at(point)
	if index != hovered:
		hovered = index
		queue_redraw()

## Middle of a sector, halfway between the two radii.
func sector_center(index: int) -> Vector2:
	var angle := -PI * 0.5 + TAU * index / maxi(ids.size(), 1)
	return size * 0.5 + Vector2.from_angle(angle) * (inner_radius + outer_radius) * 0.5

func is_locked(index: int) -> bool:
	var rs := _run_state()
	return rs != null and index >= 0 and index < ids.size() and rs.is_weapon_broken(ids[index])

func open() -> void:
	var rs := _run_state()
	if rs == null or rs.owned_weapons.size() < 2:
		return
	ids = rs.owned_weapons.duplicate()
	_equipped = rs.equipped_weapon
	hovered = -1
	add_to_group(CURSOR_FREE_GROUP)
	show()
	queue_redraw()

func close() -> void:
	if is_in_group(CURSOR_FREE_GROUP):
		remove_from_group(CURSOR_FREE_GROUP)
	hovered = -1
	hide()

func _on_wheel_requested(opening: bool, commit: bool) -> void:
	if opening:
		open()
		return
	if commit and visible:
		# A cursor that never moved over the open wheel sent no motion event.
		hover_at(pointer.call())
		_commit()
	close()

func _commit() -> void:
	var rs := _run_state()
	if rs == null or hovered < 0 or hovered >= ids.size() or is_locked(hovered):
		return
	# RunState itself refuses the weapon already in hand.
	rs.equip_weapon(ids[hovered])

func _draw() -> void:
	if ids.is_empty():
		return
	var center := size * 0.5
	var step := TAU / ids.size()
	var band := (outer_radius + inner_radius) * 0.5
	for i in ids.size():
		var from := -PI * 0.5 + step * (i - 0.5)
		var fill := locked_color if is_locked(i) else hover_color if i == hovered else back_color
		draw_arc(center, band, from, from + step, 48, fill, outer_radius - inner_radius, true)
	draw_arc(center, outer_radius, 0.0, TAU, 96, border_color, border_width, true)
	for i in ids.size():
		var from := -PI * 0.5 + step * (i - 0.5)
		var edge := Vector2.from_angle(from)
		draw_line(center + edge * inner_radius, center + edge * outer_radius, border_color, border_width, true)
		_draw_weapon(i, from, step)
	if hovered >= 0 and not is_locked(hovered):
		var from := -PI * 0.5 + step * (hovered - 0.5)
		draw_arc(center, outer_radius, from, from + step, 48, hover_rim_color, border_width + 1.0, true)
	draw_circle(center, inner_radius, hub_color, true, -1.0, true)
	draw_arc(center, inner_radius, 0.0, TAU, 64, border_color, border_width, true)
	_draw_text(tr(&"hud.wheel.title"), center + Vector2(0.0, -4.0), title_font_size, inner_radius * 1.8)
	var held := _find(_equipped)
	if held != null:
		_draw_text(tr(held.name_key), center + Vector2(0.0, 28.0), font_size, inner_radius * 1.8)

func _draw_weapon(index: int, from: float, step: float) -> void:
	var data := _find(ids[index])
	if data == null:
		return
	var at := sector_center(index)
	var locked := is_locked(index)
	var box := Rect2(at - Vector2(icon_size * 0.5, icon_size * 0.5 + 10.0), Vector2(icon_size, icon_size))
	if data.icon != null:
		draw_texture_rect(data.icon, box, false, locked_modulate if locked else Color.WHITE)
	_draw_text(tr(data.name_key), at + Vector2(0.0, icon_size * 0.5 + 8.0), font_size, _name_width(step))
	if locked:
		draw_texture_rect(LOCK_ICON, Rect2(box.get_center() - Vector2(lock_size, lock_size) * 0.5, Vector2(lock_size, lock_size)), false)
	_draw_durability(data.id, from, step)

## A weapon that never wears has no bar.
func _draw_durability(id: StringName, from: float, step: float) -> void:
	var rs := _run_state()
	var max_value := rs.get_max_durability(id) if rs != null else 0
	if max_value <= 0:
		return
	var share := clampf(float(rs.get_durability(id)) / max_value, 0.0, 1.0)
	var centre := size * 0.5
	var margin := step * 0.12
	var start := from + margin
	var span := step - margin * 2.0
	draw_arc(centre, outer_radius - bar_inset, start, start + span, 48, bar_track_color, bar_width, true)
	if share > 0.0:
		var colour := bar_low_color if share <= bar_low_share else bar_color
		draw_arc(centre, outer_radius - bar_inset, start, start + span * share, 48, colour, bar_width, true)

## Width a name may take inside a sector at the radius of its text: the chord of the sector there.
func _name_width(step: float) -> float:
	var radius := (inner_radius + outer_radius) * 0.5
	return clampf(2.0 * radius * sin(minf(step, PI) * 0.5) - 24.0, 60.0, 200.0)

func _draw_text(text: String, at: Vector2, text_size: int, width := 200.0) -> void:
	var font := get_theme_default_font()
	# A long name gets a smaller font until it fits, so it never runs into the next sector.
	while text_size > min_name_font_size and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x > width:
		text_size -= 1
	var origin := at - Vector2(width * 0.5, 0.0)
	draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_CENTER, width, text_size, 6, text_outline_color)
	draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_CENTER, width, text_size, text_color)

func _find(id: StringName) -> WeaponData:
	for data in weapons:
		if data != null and data.id == id:
			return data
	return null

func _run_state() -> RunState:
	return get_tree().get_first_node_in_group(&"run_state") as RunState
