class_name FlipCard
extends Control
## A card that flips with perspective (art/shaders/card_flip.gdshader). The front and the back are
## drawn into two SubViewports at twice the card size, so the text stays sharp while the shader
## turns them. Each face is a StyleBoxFlat in the colours of its kind with the ornaments of
## art/shaders/card_pattern.gdshader drawn over it.

enum Kind { ENEMY, BOSS, CURSE }

const FLIP_SHADER := preload("res://art/shaders/card_flip.gdshader")
const PATTERN_SHADER := preload("res://art/shaders/card_pattern.gdshader")
## Colours of each kind: paper, border, ornament lines, ornament accent, title ink, count ink.
const LOOKS := {
	Kind.ENEMY: [Color(0.93, 0.86, 0.7), Color(0.42, 0.27, 0.15), Color(0.42, 0.27, 0.15, 0.8),
			Color(0.72, 0.5, 0.22), Color(0.2, 0.13, 0.08), Color(0.6, 0.15, 0.1)],
	Kind.BOSS: [Color(0.9, 0.8, 0.66), Color(0.5, 0.09, 0.08), Color(0.18, 0.16, 0.17, 0.9),
			Color(0.66, 0.1, 0.1), Color(0.25, 0.06, 0.05), Color(0.66, 0.1, 0.1)],
	Kind.CURSE: [Color(0.17, 0.1, 0.22), Color(0.42, 0.22, 0.6), Color(0.55, 0.35, 0.75, 0.8),
			Color(0.78, 0.55, 1.0), Color(0.92, 0.85, 1.0), Color(0.85, 0.65, 1.0)],
}
## The back, the same for every kind: wood, gold border, gold ornaments.
const BACK_LOOK := [Color(0.22, 0.14, 0.1), Color(0.78, 0.6, 0.3), Color(0.78, 0.6, 0.3, 0.7),
		Color(0.82, 0.63, 0.32)]
## Every text on the card: a plain sans that stays readable at card size.
const CARD_FONT := preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
## The card is drawn this many times bigger than shown, then scaled down by the shader.
const SUPERSAMPLE := 2

@export var card_size := Vector2(200, 280)
## Room around the card for the near edge when it turns and for the shadow.
@export var margin := Vector2(60, 60)
## Seconds of one flip, and how high the card lifts on the way.
@export var flip_time := 0.55
@export var title := "Grunt"
@export var count := 8
@export var traits := "Melee"
@export var portrait: Texture2D
## How much the portrait is enlarged inside its window.
@export var portrait_zoom := 1.0
@export var kind := Kind.ENEMY
## Curse cards only: the wave whose enemies carry the curse, shown at the top of the card.
@export var wave := 0

## Turn in degrees: 0 shows the front, 180 the back.
var angle := 180.0:
	set(value):
		angle = value
		if _material:
			_material.set_shader_parameter(&"angle", value)
var lift := 0.0:
	set(value):
		lift = value
		if _material:
			_material.set_shader_parameter(&"lift", value)

var _material: ShaderMaterial
var _tween: Tween


func _ready() -> void:
	var rect_size := card_size + margin * 2.0
	custom_minimum_size = rect_size
	size = rect_size
	var front := _make_viewport(_build_front())
	var back := _make_viewport(_build_back())
	_material = ShaderMaterial.new()
	_material.shader = FLIP_SHADER
	_material.set_shader_parameter(&"front_texture", front.get_texture())
	_material.set_shader_parameter(&"back_texture", back.get_texture())
	_material.set_shader_parameter(&"card_size", card_size)
	_material.set_shader_parameter(&"rect_size", rect_size)
	_material.set_shader_parameter(&"edge_color", (LOOKS[kind][1] as Color).darkened(0.45))
	var face := ColorRect.new()
	face.material = _material
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(face)
	angle = angle
	lift = lift


## Turns the card face up after delay seconds, lifting it on the way.
func flip_up(delay := 0.0) -> void:
	_flip(0.0, delay)


## Turns the card face down after delay seconds.
func flip_down(delay := 0.0) -> void:
	_flip(180.0, delay)


func set_shader_value(key: StringName, value: Variant) -> void:
	_material.set_shader_parameter(key, value)


func _flip(target: float, delay: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	_tween.tween_property(self, "angle", target, flip_time).set_delay(delay) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "lift", 1.0, flip_time * 0.45).set_delay(delay) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "lift", 0.0, flip_time * 0.55).set_delay(delay + flip_time * 0.45) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _make_viewport(content: Control) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(card_size) * SUPERSAMPLE
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.add_child(content)
	add_child(viewport)
	return viewport


func _panel(fill: Color, border: Color, width: int) -> Panel:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width * SUPERSAMPLE)
	box.set_corner_radius_all(12 * SUPERSAMPLE)
	var panel := Panel.new()
	panel.add_theme_stylebox_override(&"panel", box)
	panel.size = card_size * SUPERSAMPLE
	return panel


## The ornaments of card_pattern.gdshader over the whole face, under its picture and text.
func _pattern(pattern_kind: int, lines: Color, accent: Color) -> ColorRect:
	var material := ShaderMaterial.new()
	material.shader = PATTERN_SHADER
	material.set_shader_parameter(&"kind", pattern_kind)
	material.set_shader_parameter(&"card_size", card_size)
	material.set_shader_parameter(&"line_color", lines)
	material.set_shader_parameter(&"accent_color", accent)
	var overlay := ColorRect.new()
	overlay.material = material
	overlay.size = card_size * SUPERSAMPLE
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return overlay


func _label(text: String, font_size: int, color: Color, pos: Vector2, width: float) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override(&"font", CARD_FONT)
	label.add_theme_font_size_override(&"font_size", font_size * SUPERSAMPLE)
	label.add_theme_color_override(&"font_color", color)
	label.position = pos * SUPERSAMPLE
	label.size = Vector2(width, 0) * SUPERSAMPLE
	return label


func _build_front() -> Control:
	var look: Array = LOOKS[kind]
	var panel := _panel(look[0], look[1], 10 if kind == Kind.BOSS else 7)
	panel.add_child(_pattern(kind, look[2], look[3]))
	var width := card_size.x - 20.0
	if kind == Kind.CURSE:
		# Curse card: its wave at the top, the modifier's icon, its name on a banner and its effect.
		_add_banner(panel, tr("hud.wave_value").format({"wave": wave}), 18, 20, 130, look)
		_add_picture(panel, Rect2(card_size.x * 0.5 - 40, 60, 80, 80), Color(0.1, 0.05, 0.14))
		_add_banner(panel, title, 18, 150, card_size.x - 40, look)
		panel.add_child(_label(traits, 13, look[5], Vector2(18, 188), card_size.x - 36))
		return panel
	_add_picture(panel, Rect2(22, 22, card_size.x - 44, 136), Color(0.25, 0.22, 0.2))
	_add_banner(panel, title, 18, 166, card_size.x - 40, look)
	panel.add_child(_label("×%d" % count, 24, look[5], Vector2(10, 198), width))
	panel.add_child(_label(traits, 13, look[4], Vector2(10, 236), width))
	return panel


## A name plate: text in the paper colour on a strip of the border colour, centred at height top.
func _add_banner(panel: Panel, text: String, font_size: int, top: float, width: float,
		look: Array) -> void:
	var height := font_size + 12.0
	var plate := _panel(look[1], look[3], 1)
	plate.position = Vector2((card_size.x - width) * 0.5, top) * SUPERSAMPLE
	plate.size = Vector2(width, height) * SUPERSAMPLE
	(plate.get_theme_stylebox(&"panel") as StyleBoxFlat).set_corner_radius_all(int(height * 0.5) * SUPERSAMPLE)
	panel.add_child(plate)
	var text_color: Color = look[4] if kind == Kind.CURSE else look[0]
	# Long names shrink until they fit on one line of the plate.
	var fitted := font_size
	while fitted > 10 and CARD_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			fitted * SUPERSAMPLE).x > (width - 14.0) * SUPERSAMPLE:
		fitted -= 1
	var label := _bold(_label(text, fitted, text_color,
			Vector2((card_size.x - width) * 0.5, top + 3.0 + (font_size - fitted) * 0.5), width))
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	# The font sits a little low in its box; nudge it to the plate's middle.
	label.position.y -= 2.0 * SUPERSAMPLE
	panel.add_child(label)


## Thickens a label's strokes with an outline in its own colour, so small text reads as bold.
func _bold(label: Label) -> Label:
	label.add_theme_color_override(&"font_outline_color", label.get_theme_color(&"font_color"))
	label.add_theme_constant_override(&"outline_size", SUPERSAMPLE)
	return label


## The window for the enemy's picture or the modifier's icon. The picture is zoomed in a little and
## clipped by the window, so the portrait fills it.
func _add_picture(panel: Panel, area: Rect2, backing: Color) -> void:
	var window := ColorRect.new()
	window.color = backing
	window.clip_contents = true
	window.position = area.position * SUPERSAMPLE
	window.size = area.size * SUPERSAMPLE
	panel.add_child(window)
	if portrait:
		var picture := TextureRect.new()
		picture.texture = portrait
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.size = window.size * portrait_zoom
		# Centred across, but kept near the top so the head stays in view.
		picture.position = Vector2((window.size.x - picture.size.x) * 0.5,
				(window.size.y - picture.size.y) * 0.1)
		window.add_child(picture)


func _build_back() -> Control:
	var panel := _panel(BACK_LOOK[0], BACK_LOOK[1], 7)
	panel.add_child(_pattern(3, BACK_LOOK[2], BACK_LOOK[3]))
	return panel
