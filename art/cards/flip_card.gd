class_name FlipCard
extends Control
## A card that flips with perspective (art/shaders/card_flip.gdshader). The front and the back are
## drawn into two SubViewports at twice the card size, so the text stays sharp while the shader
## turns them. Each face is a StyleBoxFlat in the colours of its kind with the ornaments of
## art/shaders/card_pattern.gdshader drawn over it.

enum Kind { ENEMY, BOSS, CURSE }

const FLIP_SHADER := preload("res://art/shaders/card_flip.gdshader")
const PATTERN_SHADER := preload("res://art/shaders/card_pattern.gdshader")
## Colours of each kind, in art/cards/looks/ and listed in art/palette.md.
const LOOKS := {
	Kind.ENEMY: preload("res://art/cards/looks/enemy.tres"),
	Kind.BOSS: preload("res://art/cards/looks/boss.tres"),
	Kind.CURSE: preload("res://art/cards/looks/curse.tres"),
}
## The back, the same for every kind: wood, gold border, gold ornaments.
const BACK_LOOK: CardLook = preload("res://art/cards/looks/back.tres")
## Size the faces are laid out at; they are scaled to card_size, so a smaller card keeps its layout.
const DESIGN_SIZE := Vector2(200, 280)
## Every text on the card: a plain sans that stays readable at card size.
const CARD_FONT := preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
## The card is drawn this many times bigger than shown, then scaled down by the shader.
const SUPERSAMPLE := 2

@export var card_size := Vector2(170, 238)
## Room around the card for the near edge when it turns and for the shadow.
@export var margin := Vector2(60, 60)
## Seconds of one flip, and how high the card lifts on the way.
@export var flip_time := 0.55
@export var title := "Grunt"
## Enemies of this type still left; the deck lowers it as they die.
@export var count := 8:
	set(value):
		count = value
		if _count_label:
			_count_label.text = "×%d" % value
@export var traits := "Melee"
@export var portrait: Texture2D
## How much the portrait is enlarged inside its window.
@export var portrait_zoom := 1.0
@export var kind := Kind.ENEMY
## The front shows only the picture (and the count on enemy and boss cards): for small cards, where
## the name and the effect text would be too small to read.
@export var picture_only := false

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
var _count_label: Label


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
	_material.set_shader_parameter(&"edge_color", (LOOKS[kind] as CardLook).border.darkened(0.45))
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
	# The deck draws on real time: game speed does not hurry the flip; pause still stops it.
	_tween = create_tween().set_parallel().set_ignore_time_scale(true)
	_tween.tween_property(self, "angle", target, flip_time).set_delay(delay) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "lift", 1.0, flip_time * 0.45).set_delay(delay) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "lift", 0.0, flip_time * 0.55).set_delay(delay + flip_time * 0.45) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _make_viewport(content: Control) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(card_size) * SUPERSAMPLE
	viewport.size_2d_override = Vector2i(DESIGN_SIZE) * SUPERSAMPLE
	viewport.size_2d_override_stretch = true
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
	panel.size = DESIGN_SIZE * SUPERSAMPLE
	return panel


## The ornaments of card_pattern.gdshader over the whole face, under its picture and text.
func _pattern(pattern_kind: int, lines: Color, accent: Color) -> ColorRect:
	var material := ShaderMaterial.new()
	material.shader = PATTERN_SHADER
	material.set_shader_parameter(&"kind", pattern_kind)
	material.set_shader_parameter(&"card_size", DESIGN_SIZE)
	material.set_shader_parameter(&"line_color", lines)
	material.set_shader_parameter(&"accent_color", accent)
	var overlay := ColorRect.new()
	overlay.material = material
	overlay.size = DESIGN_SIZE * SUPERSAMPLE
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
	var look: CardLook = LOOKS[kind]
	var panel := _panel(look.paper, look.border, 10 if kind == Kind.BOSS else 7)
	panel.add_child(_pattern(kind, look.lines, look.accent))
	var width := DESIGN_SIZE.x - 20.0
	if picture_only:
		_add_picture(panel, Rect2(16, 16, DESIGN_SIZE.x - 32, DESIGN_SIZE.y - 32), Color(0.25, 0.22, 0.2))
		if kind != Kind.CURSE:
			# Big enough to read once the card is scaled down, low on the picture.
			_count_label = _label("×%d" % count, 64, look.paper, Vector2(10, DESIGN_SIZE.y - 104), width)
			_count_label.add_theme_color_override(&"font_outline_color", look.border)
			_count_label.add_theme_constant_override(&"outline_size", 14 * SUPERSAMPLE)
			panel.add_child(_count_label)
		return panel
	if kind == Kind.CURSE:
		# Curse card: the modifier's icon, its name on a banner and what it does to the enemies. Its
		# wave shows on the deck, not on the card.
		_add_picture(panel, Rect2(DESIGN_SIZE.x * 0.5 - 48, 38, 96, 96), Color(0.1, 0.05, 0.14))
		_add_banner(panel, title, 18, 150, DESIGN_SIZE.x - 40, look)
		panel.add_child(_bold(_label(traits, 15, look.count_ink, Vector2(18, 196), DESIGN_SIZE.x - 36)))
		return panel
	_add_picture(panel, Rect2(22, 22, DESIGN_SIZE.x - 44, 136), Color(0.25, 0.22, 0.2))
	_add_banner(panel, title, 18, 166, DESIGN_SIZE.x - 40, look)
	# Enemy and boss cards show only their count under the name.
	_count_label = _label("×%d" % count, 28, look.count_ink, Vector2(10, 214), width)
	panel.add_child(_count_label)
	return panel


## A name plate: text in the paper colour on a strip of the border colour, centred at height top.
func _add_banner(panel: Panel, text: String, font_size: int, top: float, width: float,
		look: CardLook) -> void:
	var height := font_size + 12.0
	var plate := _panel(look.border, look.accent, 1)
	plate.position = Vector2((DESIGN_SIZE.x - width) * 0.5, top) * SUPERSAMPLE
	plate.size = Vector2(width, height) * SUPERSAMPLE
	(plate.get_theme_stylebox(&"panel") as StyleBoxFlat).set_corner_radius_all(int(height * 0.5) * SUPERSAMPLE)
	panel.add_child(plate)
	var text_color: Color = look.title_ink if kind == Kind.CURSE else look.paper
	# Long names shrink until they fit on one line of the plate.
	var fitted := font_size
	while fitted > 10 and CARD_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			fitted * SUPERSAMPLE).x > (width - 14.0) * SUPERSAMPLE:
		fitted -= 1
	var label := _bold(_label(text, fitted, text_color,
			Vector2((DESIGN_SIZE.x - width) * 0.5, top + 3.0 + (font_size - fitted) * 0.5), width))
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
	var panel := _panel(BACK_LOOK.paper, BACK_LOOK.border, 7)
	panel.add_child(_pattern(3, BACK_LOOK.lines, BACK_LOOK.accent))
	return panel
