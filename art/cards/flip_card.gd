class_name FlipCard
extends Control
## A card that flips with perspective (art/shaders/card_flip.gdshader). The front and the back are
## drawn into two SubViewports at twice the card size, so the text stays sharp while the shader
## turns them. Each face is a CardFrame in the colours of its kind.

enum Kind { ENEMY, BOSS, CURSE }

const FLIP_SHADER := preload("res://art/shaders/card_flip.gdshader")
## Colours of each kind, in art/cards/looks/ and listed in art/palette.md.
const LOOKS := {
	Kind.ENEMY: preload("res://art/cards/looks/enemy.tres"),
	Kind.BOSS: preload("res://art/cards/looks/boss.tres"),
	Kind.CURSE: preload("res://art/cards/looks/curse.tres"),
}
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
	_material.set_shader_parameter(&"edge_color", (LOOKS[kind] as CardLook).ribbon.darkened(0.45))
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
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.add_child(content)
	add_child(viewport)
	return viewport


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
	var face := _frame(false)
	face.art = look.art
	face.ribbon = look.ribbon
	face.paper = look.paper
	face.badge = CardFrame.Badge.SPIKE if kind == Kind.CURSE else CardFrame.Badge.SKULL
	if kind == Kind.CURSE:
		# Curse card: the modifier's icon, its name on the ribbon and what it does to the enemies.
		# Its wave shows on the deck, not on the card.
		_add_picture(face, _area(Rect2(100, 125, 320, 320)), look.art)
		_add_name(face, look)
		face.add_child(_bold(_label(traits, 11, look.count_ink, Vector2(16, card_size.y * 0.76), card_size.x - 32)))
		return face
	_add_picture(face, _area(Rect2(58, 100, 404, 350)), look.art)
	_add_name(face, look)
	# Enemy and boss cards show only their count under the name.
	var panel := _area(Rect2(48, 540, 424, 132))
	_count_label = _label("×%d" % count, 26, look.count_ink, Vector2(10, panel.position.y), card_size.x - 20)
	_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count_label.size.y = panel.size.y * SUPERSAMPLE
	face.add_child(_count_label)
	return face


func _frame(back: bool) -> CardFrame:
	var face := CardFrame.new()
	face.is_back = back
	face.size = card_size * SUPERSAMPLE
	return face


## A rect of the CardFrame design, in card_size units.
func _area(rect: Rect2) -> Rect2:
	return CardFrame.scaled(rect, card_size)


## The name on the ribbon; long names shrink until they fit on one line.
func _add_name(face: Control, look: CardLook) -> void:
	var ribbon := _area(Rect2(48, 468, 424, 48))
	var fitted := 15
	while fitted > 9 and CARD_FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1,
			fitted * SUPERSAMPLE).x > (ribbon.size.x - 10.0) * SUPERSAMPLE:
		fitted -= 1
	var label := _label(title, fitted, look.title_ink, ribbon.position, ribbon.size.x)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size.y = ribbon.size.y * SUPERSAMPLE
	face.add_child(label)


## Thickens a label's strokes with an outline in its own colour, so small text reads as bold.
func _bold(label: Label) -> Label:
	label.add_theme_color_override(&"font_outline_color", label.get_theme_color(&"font_color"))
	label.add_theme_constant_override(&"outline_size", SUPERSAMPLE)
	return label


## The window for the enemy's picture or the modifier's icon. The picture is zoomed in a little and
## clipped by the window, so the portrait fills it.
func _add_picture(panel: Control, area: Rect2, backing: Color) -> void:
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
	return _frame(true)
