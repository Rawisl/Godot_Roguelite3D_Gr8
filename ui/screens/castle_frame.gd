extends Control
## Dressed masonry behind an oak frame with forged corner straps.

const WALL := preload("res://contents/assets/environment/menu_room/textures/wall.png")

## Tint of the masonry behind the frame: darker makes the text on it stand out more.
@export var wall_tint := Color("#958a80"):
	set(value):
		wall_tint = value
		queue_redraw()
## Brightness of the oak planks (buttons and option buttons) in each state. Above 1 brightens.
@export var plank_normal := Color.WHITE
@export var plank_hover := Color(1.18, 1.13, 1.04)
@export var plank_pressed := Color("#c7b5a3")
@export var plank_disabled := Color("#938d88")
## Tint of the tab planks.
@export var tab_tint := Color.WHITE
## Text on the planks and tabs, and the dark halo round it.
@export var plank_text := Color("#fff2dc")
@export var plank_text_halo := Color("#32251e")
@export_range(0, 24) var plank_text_halo_size := 4

@export_group("Colours")
## Dark outer band of the wooden beam.
@export var beam_shadow := Color("#281c18")
## Main face of the wooden beam.
@export var beam_wood := Color("#62432e")
## Lit top strip of the beam.
@export var beam_highlight := Color("#906747")
## Shaded bottom strip of the beam.
@export var beam_lowlight := Color("#493023")
## Grain lines on the beam.
@export var beam_grain := Color("#543824")
## Iron bracket plate at the beam ends.
@export var bracket_iron := Color("#424044")
## Lit lower edge of the iron bracket.
@export var bracket_edge := Color("#706962")
## Dark ring of the bracket bolts.
@export var bolt_shadow := Color("#252227")
## Bracket bolt heads.
@export var bolt_head := Color("#988877")
## Focus outline on the plank buttons.
@export var focus_border := Color("#e2bf86")
@export_group("")

func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 174
	var tile_size := Vector2(660, 660)
	draw_set_transform(Vector2.ZERO, 0, tile_size / WALL.get_size())
	draw_texture_rect(WALL, Rect2(Vector2.ZERO, size * WALL.get_size() / tile_size), true, wall_tint)
	draw_set_transform(Vector2.ZERO)
	for side in 4:
		var horizontal := side % 2 == 0
		var length := size.x if horizontal else size.y
		var origin := [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
		draw_set_transform(origin[side], side * PI / 2, Vector2.ONE)
		draw_rect(Rect2(0, 0, length, 58), beam_shadow)
		draw_rect(Rect2(0, 4, length, 47), beam_wood)
		draw_rect(Rect2(0, 8, length, 4), beam_highlight)
		draw_rect(Rect2(0, 45, length, 4), beam_lowlight)
		for i in range(ceili(length / 20)):
			var start := Vector2(rng.randf_range(0, length), rng.randf_range(15, 42))
			draw_polyline(PackedVector2Array([start, start + Vector2(25, -1), start + Vector2(rng.randf_range(48, 120), 1)]), beam_grain, 1.6)
		for end_x: float in [0.0, length - 88.0]:
			draw_rect(Rect2(end_x, 0, 88, 54), bracket_iron)
			draw_line(Vector2(end_x, 52), Vector2(end_x + 88, 52), bracket_edge, 2)
			for pin in [16, 71]:
				draw_circle(Vector2(end_x + pin, 27), 6, bolt_shadow)
				draw_circle(Vector2(end_x + pin - 1, 25), 4, bolt_head)
	draw_set_transform(Vector2.ZERO)

func _ready() -> void:
	var screen := get_parent_control()
	var base := screen.theme
	var local_theme := base.duplicate() as Theme
	var oak := preload("res://ui/icons/wood/settings_oak.png")
	for kind: StringName in [&"Button", &"OptionButton", &"TabContainer"]:
		var tabs := kind == &"TabContainer"
		var tab_rows := {"tab_unselected": 0, "tab_hovered": 1, "tab_selected": 2}
		var finishes := tab_rows if tabs else {
			"normal": plank_normal, "hover": plank_hover, "pressed": plank_pressed,
			"hover_pressed": plank_pressed, "disabled": plank_disabled}
		for state: String in finishes:
			var source := base.get_stylebox(state, kind) as StyleBoxTexture
			if source == null:
				source = base.get_stylebox("pressed", kind) as StyleBoxTexture
			var style := source.duplicate() as StyleBoxTexture
			style.texture = oak
			if tabs:
				var atlas := preload("res://ui/icons/wood/settings_tabs.png")
				var height := atlas.get_height() / 3.0
				style.texture = atlas
				style.region_rect = Rect2(0, tab_rows[state] * height, atlas.get_width(), height)
				style.modulate_color = tab_tint
			else:
				style.modulate_color = finishes[state]
			local_theme.set_stylebox(state, kind, style)
		var focus := StyleBoxFlat.new()
		focus.draw_center = false
		focus.set_border_width_all(2)
		focus.border_color = focus_border
		local_theme.set_stylebox("tab_focus" if tabs else "focus", kind, focus)
		var colors := ["font_selected_color", "font_hovered_color", "font_unselected_color"] if tabs else [
			"font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]
		for color_name: String in colors:
			local_theme.set_color(color_name, kind, plank_text)
		local_theme.set_constant("outline_size", kind, plank_text_halo_size)
		local_theme.set_color("font_outline_color", kind, plank_text_halo)
	screen.theme = local_theme
