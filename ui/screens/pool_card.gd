class_name PoolCard
extends PanelContainer
## One skill card on the pool screen, a piece of rough wood in a metal rim of its tier: the icon in the ring of its tier, the name, the tier letter and
## the "i" button for the detail panel. A DECK card is the small one in the grid of cards that go into
## the run; a SHELF card is the bigger one on the sliding shelf, with the meta level under the name.
## A card the account does not own is dark; one with the shards for its next level pings on its "i"
## (UpgradePing). Click moves the card, a right click or "i" opens its detail.

signal pressed(card_id: StringName)
signal info_pressed(card_id: StringName)

const NAME_FONT := preload("res://ui/theme/fonts/BeVietnamPro-SemiBold.ttf")

enum Look { DECK, SHELF }

@export var deck_size := Vector2(144, 124)
@export var shelf_size := Vector2(172, 206)
@export var deck_icon := 62.0
@export var shelf_icon := 88.0
@export var deck_name_size := 17
@export var shelf_name_size := 20
@export var rim_width := 4.0
## Colour over the wood of the card: dark, so that the icon and the name stand out.
@export var wood := Color(0.36, 0.33, 0.31)
@export var text_color := Color(0.98, 0.93, 0.8, 1.0)
@export var dim_color := Color(0.72, 0.68, 0.6, 1.0)
@export var locked_tint := Color(0.42, 0.4, 0.38, 1.0)
## The small round "i" button: fill, border and text.
@export var info_fill := Color(0.0, 0.0, 0.0, 0.55)
@export var info_border := Color("a1978d")
## Under the mouse a card grows by this share and its frame lights up by this factor, over hover_time seconds.
@export var hover_scale := 1.06
@export var hover_glow := 1.35
@export var hover_time := 0.12
## A card that cannot move turns on its middle by this many radians, back and forth.
@export var shake_angle := 0.07
## Colour a card flashes when it cannot move, and how long the flash takes.
@export var refuse_color := Color(1.0, 0.45, 0.4, 1.0)
@export var refuse_time := 0.4

var card_id: StringName
var look: Look
var info_button := Button.new()

var _icon := TextureRect.new()
var _name := Label.new()
var _level := Label.new()
var _tier := Label.new()
var _hover_tween: Tween
var _ping := UpgradePing.new()


func _init(new_look: Look = Look.SHELF) -> void:
	look = new_look
	var deck := look == Look.DECK
	custom_minimum_size = deck_size if deck else shelf_size
	mouse_filter = Control.MOUSE_FILTER_PASS
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 2 if deck else 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var icon_size := deck_icon if deck else shelf_icon
	_icon.custom_minimum_size = Vector2(icon_size, icon_size)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_icon)
	for label: Label in [_name, _level]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_color_override(&"font_color", text_color)
		label.add_theme_font_override(&"font", NAME_FONT)
		box.add_child(label)
	_name.add_theme_font_size_override(&"font_size", deck_name_size if deck else shelf_name_size)
	_name.custom_minimum_size = Vector2(0, 44 if deck else 54)
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_level.add_theme_font_size_override(&"font_size", 16)
	_level.add_theme_color_override(&"font_color", dim_color)
	_level.visible = not deck
	# The tier letter and the info button sit over the corners of the card.
	var corners := Control.new()
	corners.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(corners)
	_tier.add_theme_font_override(&"font", NAME_FONT)
	_tier.add_theme_font_size_override(&"font_size", 16 if deck else 22)
	_tier.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Inside the rim, clear of it.
	_tier.position = Vector2(5, -1) if deck else Vector2(4, -3)
	corners.add_child(_tier)
	info_button.text = "i"
	var button_size := 24.0 if deck else 34.0
	info_button.focus_mode = Control.FOCUS_NONE
	for state in [&"normal", &"hover", &"pressed", &"focus"]:
		var round_style := StyleBoxFlat.new()
		round_style.bg_color = info_fill.lightened(0.25) if state == &"hover" else info_fill
		round_style.set_border_width_all(2)
		round_style.border_color = info_border
		round_style.set_corner_radius_all(int(button_size * 0.5))
		round_style.set_content_margin_all(0)
		info_button.add_theme_stylebox_override(state, round_style)
	info_button.add_theme_color_override(&"font_color", text_color)
	info_button.add_theme_color_override(&"font_hover_color", text_color)
	info_button.add_theme_color_override(&"font_pressed_color", text_color)
	info_button.add_theme_font_size_override(&"font_size", 15 if deck else 20)
	info_button.custom_minimum_size = Vector2(button_size, button_size)
	info_button.anchor_left = 1.0
	info_button.anchor_right = 1.0
	info_button.offset_left = -button_size - 2.0
	info_button.offset_right = -2.0
	info_button.offset_top = 0.0
	info_button.offset_bottom = button_size
	info_button.pressed.connect(func() -> void: info_pressed.emit(card_id))
	corners.add_child(info_button)
	info_button.add_child(_ping)
	_ping.set_active(false)
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))


## Shows the card of the account in meta (the "meta" save section); data is the skill of the card.
func show_card(new_card_id: StringName, meta: Dictionary, data: SkillData) -> void:
	card_id = new_card_id
	var tier := SkillCard.tier_of(card_id)
	var owned := SkillCollection.is_owned(meta, card_id)
	var colour := TierRing.color(tier)
	TierRing.apply(_icon, data, tier)
	_name.text = tr(data.name_key) if data != null else String(card_id)
	_tier.text = String(RewardConfig.Tier.keys()[clampi(tier, 0, RewardConfig.Tier.size() - 1)])
	_name.uppercase = false
	_tier.add_theme_color_override(&"font_color", colour)
	modulate = Color.WHITE if owned else locked_tint
	_ping.set_active(SkillCollection.can_level_up(meta, card_id))
	if owned:
		_level.text = UiFormat.tr_fmt(&"collection.level",
				{"level": SkillCollection.get_level(meta, card_id), "max": SkillCollection.CONFIG.max_level()})
	else:
		_level.text = tr(&"collection.locked")
	var frame := ChestTile.new()
	frame.wood = wood
	frame.rim = colour if owned else colour.darkened(0.5)
	frame.rim_width = rim_width
	# The same card keeps its piece of wood wherever it is.
	frame.pick = absi(hash(card_id)) % 35
	frame.set_content_margin_all(5.0 if look == Look.DECK else 10.0)
	add_theme_stylebox_override(&"panel", frame)


## The card turns back and forth on its middle and flashes red: it could not move.
func refuse() -> void:
	pivot_offset = size * 0.5
	var rest := modulate
	var tween := create_tween()
	tween.tween_property(self, ^"modulate", refuse_color, refuse_time * 0.2)
	tween.parallel().tween_property(self, ^"rotation", shake_angle, refuse_time * 0.2)
	tween.tween_property(self, ^"rotation", -shake_angle, refuse_time * 0.2)
	tween.tween_property(self, ^"rotation", shake_angle * 0.6, refuse_time * 0.2)
	tween.tween_property(self, ^"rotation", -shake_angle * 0.6, refuse_time * 0.2)
	tween.tween_property(self, ^"rotation", 0.0, refuse_time * 0.2)
	tween.parallel().tween_property(self, ^"modulate", rest, refuse_time * 0.2)


func _set_hover(on: bool) -> void:
	pivot_offset = size * 0.5
	if _hover_tween != null:
		_hover_tween.kill()
	_hover_tween = create_tween().set_parallel()
	_hover_tween.tween_property(self, ^"scale", Vector2.ONE * (hover_scale if on else 1.0), hover_time)
	_hover_tween.tween_property(self, ^"self_modulate", Color.WHITE * (hover_glow if on else 1.0), hover_time)


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit(card_id)
	elif button.button_index == MOUSE_BUTTON_RIGHT:
		info_pressed.emit(card_id)
